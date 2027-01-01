#!/usr/bin/env bash
# =============================================================================
# AI Panel — Codex (ChatGPT Plan) Usage Collector (5h / 7d + reset timestamps)
# =============================================================================
# Reads local OAuth credentials written by `codex login`:
#   $CODEX_HOME/auth.json -> ~/.codex/auth.json -> ~/.config/codex/auth.json
# Calls GET https://chatgpt.com/backend-api/wham/usage passing headers via
# `curl -K -` stdin so tokens never appear in process arguments or logs.
# Never modifies or refreshes Codex CLI auth.json (no token rotation race).
# Falls back to disk cache (and legacy usage.json) when offline.
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd -P "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

ensure_runtime_dirs

CACHE_FILE="$AKIT4_CACHE_DIR/codex-quota.json"
TTL="${CODEX_CACHE_TTL:-180}"
FORCE=0
[[ "${1:-}" == "--force" ]] && FORCE=1

if (( FORCE == 0 )) && [[ -f "$CACHE_FILE" ]]; then
    now="$(date +%s)"
    mtime="$(stat -c %Y "$CACHE_FILE" 2>/dev/null || echo 0)"
    if (( now - mtime < TTL )); then
        cat "$CACHE_FILE"
        exit 0
    fi
fi

python3 - "$CACHE_FILE" <<'PY'
import datetime, json, os, subprocess, sys, time

cache_file = sys.argv[1]
usage_url = "https://chatgpt.com/backend-api/wham/usage"

def emit(obj, save=False):
    text = json.dumps(obj, ensure_ascii=False)
    if save:
        tmp = cache_file + ".tmp"
        with open(tmp, "w", encoding="utf-8") as f:
            f.write(text + "\n")
        os.replace(tmp, cache_file)
    print(text)

def load_cache():
    try:
        with open(cache_file, "r", encoding="utf-8") as f:
            d = json.load(f)
        if isinstance(d, dict):
            return d
    except Exception:
        pass
    return None

def valid_token(val):
    return isinstance(val, str) and len(val.strip()) >= 8 and not any(ord(c) < 32 for c in val)

def read_codex_auth():
    candidates = []
    codex_home = os.environ.get("CODEX_HOME", "").strip()
    if codex_home:
        candidates.append(os.path.join(codex_home, "auth.json"))
    home = os.path.expanduser("~")
    candidates.append(os.path.join(home, ".codex", "auth.json"))
    xdg = os.environ.get("XDG_CONFIG_HOME", os.path.join(home, ".config"))
    candidates.append(os.path.join(xdg, "codex", "auth.json"))

    for path in candidates:
        if not os.path.isfile(path):
            continue
        try:
            with open(path, "r", encoding="utf-8") as f:
                raw = json.load(f)
            tokens = raw.get("tokens") if isinstance(raw.get("tokens"), dict) else {}
            access = tokens.get("access_token") or raw.get("access_token")
            if not valid_token(access):
                continue
            account_id = tokens.get("account_id") or raw.get("account_id")
            if isinstance(account_id, str):
                account_id = account_id.strip()
                if not account_id or any(ord(c) < 32 for c in account_id):
                    account_id = None
            else:
                account_id = None
            return access.strip(), account_id
        except Exception:
            continue
    return None

def label_from_seconds(node, fallback):
    secs = node.get("limit_window_seconds") or node.get("window_seconds")
    if isinstance(secs, (int, float)) and secs > 0:
        secs = int(secs)
        if secs >= 86400 and secs % 86400 == 0:
            return f"{secs // 86400}d"
        if secs >= 3600 and secs % 3600 == 0:
            return f"{secs // 3600}h"
    return fallback

def to_iso(val, node=None):
    if isinstance(val, (int, float)):
        ts = float(val)
        if ts >= 1_000_000_000_000:
            ts /= 1000.0
        if ts > 0:
            return datetime.datetime.fromtimestamp(ts, tz=datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    elif isinstance(val, str):
        s = val.strip()
        if s.isdigit():
            return to_iso(int(s))
        if s:
            return s
    if isinstance(node, dict):
        after = node.get("reset_after_seconds")
        if isinstance(after, (int, float)) and after >= 0:
            ts = time.time() + float(after)
            return datetime.datetime.fromtimestamp(ts, tz=datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    return ""

def extract_pct(node):
    for k in ("used_percent", "usedPercent", "utilization", "percent_used"):
        v = node.get(k)
        if isinstance(v, (int, float)):
            return max(0, min(100, int(round(v))))
    for k in ("remaining_percent", "remainingPercent"):
        v = node.get(k)
        if isinstance(v, (int, float)):
            return max(0, min(100, int(round(100.0 - v))))
    for k in ("remaining_fraction", "remainingFraction"):
        v = node.get(k)
        if isinstance(v, (int, float)):
            return max(0, min(100, int(round((1.0 - v) * 100.0))))
    for k in ("used_fraction", "usedFraction"):
        v = node.get(k)
        if isinstance(v, (int, float)):
            return max(0, min(100, int(round(v * 100.0))))
    return None

def parse_payload(data):
    if not isinstance(data, dict):
        return None
    windows = []
    seen = set()

    rl = data.get("rate_limit")
    if isinstance(rl, dict):
        for key, fallback in (("primary_window", "5h"), ("secondary_window", "7d")):
            node = rl.get(key)
            if not isinstance(node, dict):
                continue
            pct = extract_pct(node)
            if pct is None:
                continue
            label = label_from_seconds(node, fallback)
            if label in seen:
                continue
            seen.add(label)
            reset_iso = to_iso(
                node.get("reset_at") or node.get("resets_at") or node.get("resetsAt") or node.get("resetAt"),
                node,
            )
            windows.append({"label": label, "used": pct, "reset": reset_iso})

    if not windows:
        seq = data.get("windows") or data.get("quotas")
        if isinstance(seq, list):
            for idx, node in enumerate(seq):
                if not isinstance(node, dict):
                    continue
                pct = extract_pct(node)
                if pct is None:
                    continue
                label = str(node.get("label") or node.get("window") or node.get("name") or f"window-{idx+1}")
                if label in seen:
                    continue
                seen.add(label)
                reset_iso = to_iso(
                    node.get("reset_at") or node.get("resets_at") or node.get("resetsAt") or node.get("resetAt"),
                    node,
                )
                windows.append({"label": label, "used": pct, "reset": reset_iso})

    if not windows:
        return None

    p5, r5 = -1, ""
    p7, r7 = -1, ""
    for w in windows:
        lbl = w["label"].lower()
        if p5 < 0 and ("5h" in lbl or "five" in lbl):
            p5, r5 = w["used"], w["reset"]
        elif p7 < 0 and ("7d" in lbl or "week" in lbl or "seman" in lbl):
            p7, r7 = w["used"], w["reset"]

    parts = []
    if p5 >= 0:
        parts.append(f"5h: {p5}%")
    if p7 >= 0:
        parts.append(f"7d: {p7}%")
    plan = str(data.get("plan_type") or "").strip()

    return {
        "configured": True,
        "ok": True,
        "cached": False,
        "plan": plan,
        "summary": " · ".join(parts) if parts else "Conectado",
        "pct_5h": p5,
        "pct_7d": p7,
        "reset_5h": r5,
        "reset_7d": r7,
        "windows": windows,
    }

auth = read_codex_auth()
if auth is not None:
    access_token, account_id = auth
    esc_tok = access_token.replace("\\", "\\\\").replace('"', '\\"')
    cfg_lines = [
        f'header = "Authorization: Bearer {esc_tok}"',
        'header = "Accept: application/json"',
    ]
    if account_id:
        esc_acc = account_id.replace("\\", "\\\\").replace('"', '\\"')
        cfg_lines.append(f'header = "ChatGPT-Account-Id: {esc_acc}"')
    cfg = "\n".join(cfg_lines) + "\n"
    try:
        out = subprocess.check_output(
            ["curl", "-fsSL", "--max-time", "8", "-K", "-", usage_url],
            input=cfg,
            text=True,
            stderr=subprocess.DEVNULL,
            timeout=10,
        )
        parsed = parse_payload(json.loads(out))
        if parsed is not None:
            emit(parsed, save=True)
            sys.exit(0)
    except Exception:
        pass

# Fallback to last valid cached quota
cached = load_cache()
if cached and cached.get("ok") and (cached.get("pct_5h", -1) >= 0 or cached.get("pct_7d", -1) >= 0):
    cached["cached"] = True
    emit(cached, save=False)
    sys.exit(0)

# Legacy local usage.json fallback
home = os.path.expanduser("~")
legacy_paths = []
codex_home = os.environ.get("CODEX_HOME", "").strip()
if codex_home:
    legacy_paths.append(os.path.join(codex_home, "usage.json"))
legacy_paths.extend([
    os.path.join(home, ".codex", "usage.json"),
    os.path.join(home, ".local", "share", "opencode", "usage.json"),
])
for lp in legacy_paths:
    if os.path.isfile(lp):
        try:
            with open(lp, "r", encoding="utf-8") as f:
                parsed = parse_payload(json.load(f))
            if parsed is not None:
                parsed["cached"] = True
                emit(parsed, save=True)
                sys.exit(0)
        except Exception:
            continue

emit({
    "configured": False,
    "ok": False,
    "cached": False,
    "plan": "",
    "summary": "Ejecuta 'codex login' para activar",
    "pct_5h": -1,
    "pct_7d": -1,
    "reset_5h": "",
    "reset_7d": "",
    "windows": [],
}, save=True)
PY
