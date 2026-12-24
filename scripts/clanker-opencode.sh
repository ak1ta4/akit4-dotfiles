#!/usr/bin/env bash
# =============================================================================
# AI Panel — OpenCode Go Usage Collector (5h / 7d / 30d or OpenCode v2 CLI stats)
# =============================================================================
# Priority:
#   1. OPENCODE_GO_API_KEY in local.conf (or legacy auth.json) -> opencode.ai/zen/go/v1/usage
#   2. Installed OpenCode v2 CLI (`opencode auth list` + `opencode stats --days 7 --json`)
# Never logs or prints API keys or email addresses.
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd -P "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

ensure_runtime_dirs
load_local_conf

CACHE_FILE="$CACHY_CACHE_DIR/opencode-go.json"
TTL="${OPENCODE_CACHE_TTL:-120}"
FORCE=0
[[ "${1:-}" == "--force" ]] && FORCE=1

emit_json() {
    local configured="$1" ok="$2" summary="$3" p5="${4:--1}" p7="${5:--1}" p30="${6:--1}"
    jq -nc \
        --argjson configured "$configured" \
        --argjson ok "$ok" \
        --arg summary "$summary" \
        --argjson pct_5h "$p5" \
        --argjson pct_7d "$p7" \
        --argjson pct_30d "$p30" \
        '{configured:$configured, ok:$ok, summary:$summary, pct_5h:$pct_5h, pct_7d:$pct_7d, pct_30d:$pct_30d}'
}

if ! command -v jq >/dev/null 2>&1; then
    printf '{"configured":false,"ok":false,"summary":"jq missing","pct_5h":-1,"pct_7d":-1,"pct_30d":-1}\n'
    exit 0
fi

if (( FORCE == 0 )) && [[ -f "$CACHE_FILE" ]]; then
    now="$(date +%s)"
    mtime="$(stat -c %Y "$CACHE_FILE" 2>/dev/null || echo 0)"
    if (( now - mtime < TTL )); then
        cat "$CACHE_FILE"
        exit 0
    fi
fi

find_api_key() {
    if [[ -n "${OPENCODE_GO_API_KEY:-}" && "${#OPENCODE_GO_API_KEY}" -ge 8 ]]; then
        printf '%s' "$OPENCODE_GO_API_KEY"
        return 0
    fi
    local f
    for f in "$HOME/.local/share/opencode/auth.json" "$HOME/.config/opencode/auth.json"; do
        if [[ -r "$f" ]]; then
            local k
            k="$(jq -r '
                first(
                    ["opencode-go","opencode","opencode-zen","go"][] as $s
                    | .[$s] // empty
                    | if type == "string" then .
                      elif type == "object" then (.key // .apiKey // .api_key // .token // .access // empty)
                      else empty end
                    | select(type == "string" and length >= 8)
                ) // empty
            ' "$f" 2>/dev/null || true)"
            if [[ -n "$k" ]]; then
                printf '%s' "$k"
                return 0
            fi
        fi
    done
    # OpenCode v2 SQLite store (~/.local/share/opencode/opencode.db)
    local db="$HOME/.local/share/opencode/opencode.db"
    if [[ -r "$db" ]] && command -v python3 >/dev/null 2>&1; then
        local k
        k="$(python3 - "$db" <<'PY' 2>/dev/null || true
import json, sqlite3, sys
con = sqlite3.connect(f"file:{sys.argv[1]}?mode=ro", uri=True)
for (val,) in con.execute(
    "SELECT value FROM credential WHERE active = 1 AND integration_id IN ('opencode','opencode-go','opencode-zen','go') ORDER BY time_updated DESC"
):
    if not isinstance(val, str) or len(val) < 8:
        continue
    try:
        obj = json.loads(val)
        for key in ("access", "key", "apiKey", "api_key", "token", "access_token"):
            v = obj.get(key)
            if isinstance(v, str) and len(v) >= 8:
                print(v, end="")
                raise SystemExit(0)
    except SystemExit:
        raise
    except Exception:
        print(val, end="")
        raise SystemExit(0)
PY
        )"
        if [[ -n "$k" ]]; then
            printf '%s' "$k"
            return 0
        fi
    fi
    return 1
}

# 1. Direct OpenCode Go API key (5h / 7d / 30d quotas)
api_key="$(find_api_key || true)"
if [[ -n "$api_key" ]] && command -v curl >/dev/null 2>&1; then
    raw="$(curl -fsSL --max-time 5 \
        -H "Authorization: Bearer $api_key" \
        -H "Accept: application/json" \
        "https://opencode.ai/zen/go/v1/usage" 2>/dev/null || true)"

    if [[ -n "$raw" ]] && echo "$raw" | jq -e . >/dev/null 2>&1; then
        read -r p5 p7 p30 < <(
            echo "$raw" | jq -r '
                (.usage // .) as $root
                | def get_pct($keys):
                    (first($keys[] as $k | $root[$k] | select(type == "object")) // null) as $n
                    | if $n == null then -1
                      else
                        (
                            $n.usagePercent // $n.usage_percent // $n.usedPercent // $n.used_percent // $n.utilization // $n.percent
                            // (
                                (($n.usageDollars // $n.usage_dollars // $n.usedDollars // $n.used) as $u
                                 | ($n.limitDollars // $n.limit_dollars // $n.maxDollars // $n.limit) as $l
                                 | if ($u != null and $l != null and $l > 0) then (($u / $l) * 100) else null end)
                            )
                        ) as $v
                        | if $v == null then -1 else ($v | round | if . < 0 then 0 elif . > 100 then 100 else . end) end
                      end;
                [
                    get_pct(["rolling","rolling5h","rolling_5h","fiveHour","five_hour","5h"]),
                    get_pct(["weekly","week","sevenDay","seven_day","7d"]),
                    get_pct(["monthly","month","thirtyDay","thirty_day","30d"])
                ] | "\(.[0]) \(.[1]) \(.[2])"
            '
        )
        parts=()
        (( p5 >= 0 ))  && parts+=("5h: ${p5}%")
        (( p7 >= 0 ))  && parts+=("7d: ${p7}%")
        (( p30 >= 0 )) && parts+=("30d: ${p30}%")
        if (( ${#parts[@]} > 0 )); then
            summary="$(IFS=' · '; echo "${parts[*]}")"
            out="$(emit_json true true "$summary" "$p5" "$p7" "$p30")"
        else
            out="$(emit_json true true "Conectado (sin ventanas activas)" -1 -1 -1)"
        fi
        printf '%s\n' "$out" | tee "$CACHE_FILE"
        exit 0
    fi
fi

# 2. OpenCode v2 CLI OAuth session + local 7d stats
oc_bin="$(command -v opencode 2>/dev/null || true)"
[[ -z "$oc_bin" && -x "$HOME/.local/bin/opencode" ]] && oc_bin="$HOME/.local/bin/opencode"
[[ -z "$oc_bin" && -x "$HOME/.opencode/bin/opencode" ]] && oc_bin="$HOME/.opencode/bin/opencode"

if [[ -n "$oc_bin" ]]; then
    auth_out="$("$oc_bin" auth list 2>/dev/null || true)"
    if grep -qi 'stored' <<< "$auth_out"; then
        stats_json="$("$oc_bin" stats --days 7 --json 2>/dev/null || true)"
        summary="Conectado (OAuth) · Sin actividad en 7d"
        if [[ -n "$stats_json" ]] && echo "$stats_json" | jq -e . >/dev/null 2>&1; then
            sessions="$(echo "$stats_json" | jq -r '.sessions // .totalSessions // 0' 2>/dev/null || echo 0)"
            tokens="$(echo "$stats_json" | jq -r '.tokens.total // .totalTokens // 0' 2>/dev/null || echo 0)"
            if [[ "$sessions" =~ ^[0-9]+$ ]] && (( sessions > 0 )); then
                summary="Conectado · 7d: ${sessions} sesiones · ${tokens} tok"
            fi
        fi
        out="$(emit_json true true "$summary" -1 -1 -1)"
        printf '%s\n' "$out" | tee "$CACHE_FILE"
        exit 0
    fi
fi

emit_json false false "Ejecuta 'opencode auth login' o añade OPENCODE_GO_API_KEY" -1 -1 -1
