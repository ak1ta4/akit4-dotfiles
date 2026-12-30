#!/usr/bin/env bash
# =============================================================================
# Kairos 24/7 Reminders & Feed Client for Quickshell (with Offline Cache + ETag)
# =============================================================================
# Private config (chmod 600, NEVER commit to Git):
#   ~/.config/kairos/env
#     KAIROS_URL="https://homelab.tail856851.ts.net:3443"
#     KAIROS_TOKEN="your_api_token_here"
#
# Usage:
#   clanker-reminders.sh list
#   clanker-reminders.sh add "<text>"
#   clanker-reminders.sh toggle <id>
#   clanker-reminders.sh delete <id>   (alias: remove)
#   clanker-reminders.sh feed
# =============================================================================

set -euo pipefail

KAIROS_ENV="$HOME/.config/kairos/env"
CACHE_DIR="$HOME/.cache/kairos"
CACHE_FILE="$CACHE_DIR/reminders-cache.json"
ETAG_FILE="$CACHE_DIR/reminders.etag"
FEED_CACHE="$CACHE_DIR/feed-cache.txt"
FEED_ETAG="$CACHE_DIR/feed.etag"

mkdir -p "$CACHE_DIR"
[[ -f "$CACHE_FILE" ]] || printf '[]\n' > "$CACHE_FILE"

KAIROS_URL=""
KAIROS_TOKEN=""
if [[ -r "$KAIROS_ENV" ]]; then
    # shellcheck disable=SC1090
    source "$KAIROS_ENV" >/dev/null 2>&1 || true
fi
KAIROS_URL="${KAIROS_URL%/}"

action="${1:-list}"
arg="${2:-}"

python3 - "$KAIROS_URL" "$KAIROS_TOKEN" "$CACHE_FILE" "$ETAG_FILE" "$FEED_CACHE" "$FEED_ETAG" "$action" "$arg" <<'PY'
import json, os, sys, time, urllib.error, urllib.request

base_url, token, cache_file, etag_file, feed_cache, feed_etag, action, arg = sys.argv[1:9]

def load_cache():
    try:
        with open(cache_file) as f:
            data = json.load(f)
        if isinstance(data, list):
            return data
    except Exception:
        pass
    return []

def save_cache(items):
    tmp = cache_file + ".tmp"
    with open(tmp, "w") as f:
        json.dump(items, f, ensure_ascii=False)
    os.replace(tmp, cache_file)

def normalize(items):
    out = []
    for r in items:
        if not isinstance(r, dict):
            continue
        out.append({
            "id": r.get("id"),
            "text": str(r.get("text", "")),
            "done": bool(r.get("done", False)),
            "due_at": r.get("due_at"),
            "priority": int(r.get("priority", 1) or 1),
            "position": int(r.get("position", 0) or 0),
        })
    return out

def api_req(method, path, body=None, etag_path=None):
    url = base_url + path
    headers = {
        "Authorization": f"Bearer {token}",
        "Accept": "application/json",
        "User-Agent": "akit4-quickshell/1.0",
    }
    if etag_path and os.path.isfile(etag_path):
        try:
            et = open(etag_path).read().strip()
            if et:
                headers["If-None-Match"] = et
        except Exception:
            pass
    data = None
    if body is not None:
        headers["Content-Type"] = "application/json"
        data = json.dumps(body).encode("utf-8")
    req = urllib.request.Request(url, data=data, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=4) as resp:
            if etag_path:
                new_et = resp.headers.get("ETag")
                if new_et:
                    with open(etag_path, "w") as f:
                        f.write(new_et.strip())
            raw = resp.read().decode("utf-8")
            return resp.status, raw
    except urllib.error.HTTPError as e:
        if e.code == 304:
            return 304, ""
        return e.code, ""
    except Exception:
        return 0, ""

use_remote = bool(base_url and token)

if action == "feed":
    if use_remote:
        code, raw = api_req("GET", "/api/feed/text?format=text&maxChars=140", etag_path=feed_etag)
        if code == 200:
            with open(feed_cache, "w") as f:
                f.write(raw.strip())
            print(raw.strip())
            sys.exit(0)
    if os.path.isfile(feed_cache):
        print(open(feed_cache).read().strip())
    sys.exit(0)

if use_remote:
    if action == "add":
        txt = arg.strip()
        if txt:
            api_req("POST", "/api/reminders", {"text": txt[:300]})
            if os.path.isfile(etag_file):
                os.remove(etag_file)
    elif action == "toggle" and arg:
        cur = load_cache()
        cur_done = False
        for r in cur:
            if str(r.get("id")) == str(arg):
                cur_done = bool(r.get("done", False))
                break
        api_req("PATCH", f"/api/reminders/{arg}", {"done": not cur_done})
        if os.path.isfile(etag_file):
            os.remove(etag_file)
    elif action in ("delete", "remove") and arg:
        api_req("DELETE", f"/api/reminders/{arg}")
        if os.path.isfile(etag_file):
            os.remove(etag_file)

    code, raw = api_req("GET", "/api/reminders", etag_path=etag_file if action == "list" else None)
    if code == 200 and raw:
        try:
            obj = json.loads(raw)
            rems = obj.get("reminders", obj) if isinstance(obj, dict) else obj
            if isinstance(rems, list):
                norm = normalize(rems)
                save_cache(norm)
                print(json.dumps(norm, ensure_ascii=False))
                sys.exit(0)
        except Exception:
            pass
    # 304 Not Modified or transient network issue -> serve offline cache
    print(json.dumps(load_cache(), ensure_ascii=False))
    sys.exit(0)

# Offline / local-only fallback when ~/.config/kairos/env is not configured yet
items = load_cache()
if action == "add":
    txt = arg.strip()
    if txt:
        items.insert(0, {"id": str(int(time.time() * 1000)), "text": txt[:300], "done": False, "due_at": None, "priority": 1, "position": 0})
        save_cache(items)
elif action == "toggle" and arg:
    for r in items:
        if str(r.get("id")) == str(arg):
            r["done"] = not bool(r.get("done", False))
    save_cache(items)
elif action in ("delete", "remove") and arg:
    items = [r for r in items if str(r.get("id")) != str(arg)]
    save_cache(items)

print(json.dumps(items, ensure_ascii=False))
PY
