#!/usr/bin/env bash
# =============================================================================
# Clanker IA — OpenCode Go Usage Collector (5h / 7d / 30d JSON)
# =============================================================================
# Reads key from OPENCODE_GO_API_KEY in local.conf or OpenCode auth.json
# (~/.local/share/opencode/auth.json, ~/.config/opencode/auth.json).
# Never logs or outputs the API key.
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd -P "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

ensure_runtime_dirs
load_local_conf

CACHE_FILE="$CACHY_CACHE_DIR/opencode-go.json"
TTL="${OPENCODE_CACHE_TTL:-180}"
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
    return 1
}

api_key="$(find_api_key || true)"
if [[ -z "$api_key" ]]; then
    emit_json false false "Añade OPENCODE_GO_API_KEY en local.conf o inicia sesión en OpenCode" -1 -1 -1
    exit 0
fi

raw=""
if command -v curl >/dev/null 2>&1; then
    raw="$(curl -fsSL --max-time 5 \
        -H "Authorization: Bearer $api_key" \
        -H "Accept: application/json" \
        "https://opencode.ai/zen/go/v1/usage" 2>/dev/null || true)"
fi

if [[ -z "$raw" ]] || ! echo "$raw" | jq -e . >/dev/null 2>&1; then
    if [[ -f "$CACHE_FILE" ]]; then
        cat "$CACHE_FILE"
    else
        emit_json true false "Sin respuesta de opencode.ai" -1 -1 -1
    fi
    exit 0
fi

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
