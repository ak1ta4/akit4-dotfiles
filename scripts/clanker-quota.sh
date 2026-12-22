#!/usr/bin/env bash
# =============================================================================
# Clanker IA — Optional AI Quota / Activity Helper (JSON)
# =============================================================================
# Parameterized via ~/.config/cachyos-dotfiles/local.conf (AI_QUOTA_CMD or
# AI_QUOTA_URL). Gracefully returns "Not configured" when unset.
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd -P "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

ensure_runtime_dirs
load_local_conf

CACHE_FILE="$CACHY_CACHE_DIR/ai-quota.json"
TTL="${AI_QUOTA_CACHE_TTL:-120}"
FORCE=0
[[ "${1:-}" == "--force" ]] && FORCE=1

emit_json() {
    local configured="$1"
    local ok="$2"
    local provider="$3"
    local summary="$4"
    local pct="$5"

    if command -v jq >/dev/null 2>&1; then
        jq -nc \
            --argjson configured "$configured" \
            --argjson ok "$ok" \
            --arg provider "$provider" \
            --arg summary "$summary" \
            --argjson pct "$pct" \
            '{configured:$configured, ok:$ok, provider:$provider, summary:$summary, pct:$pct}'
    else
        printf '{"configured":%s,"ok":%s,"provider":"%s","summary":"%s","pct":%d}\n' \
            "$configured" "$ok" "$provider" "$summary" "$pct"
    fi
}

if [[ -z "${AI_QUOTA_CMD:-}" && -z "${AI_QUOTA_URL:-}" ]]; then
    # Live local Antigravity (agy) telemetry fallback
    agy_stats="$(ps -eo comm,%cpu,rss --no-headers 2>/dev/null | awk '
        $1 == "agy" || $1 ~ /^antigravity/ {
            n++; cpu += $2; rss_kb += $3
        }
        END {
            if (n > 0) printf "%d %.1f %d", n, cpu, int(rss_kb / 1024)
            else printf "0 0.0 0"
        }
    ')"
    read -r agy_procs agy_cpu agy_ram_mb <<< "$agy_stats"
    brain_dir="$HOME/.gemini/antigravity-cli/brain"
    conv_count=0
    if [[ -d "$brain_dir" ]]; then
        conv_count="$(find "$brain_dir" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | wc -l | tr -d ' ')"
    fi
    if (( agy_procs > 0 )); then
        # Bar percentage relative to 4096 MB visual scale
        ram_pct=$(( agy_ram_mb * 100 / 4096 ))
        (( ram_pct > 100 )) && ram_pct=100
        (( ram_pct < 4 )) && ram_pct=4
        emit_json true true "Antigravity (agy)" "CPU ${agy_cpu}% · RAM ${agy_ram_mb} MB · ${agy_procs} proc · ${conv_count} chats" "$ram_pct"
    else
        emit_json true true "Antigravity (agy)" "Inactivo · ${conv_count} chats en caché" 0
    fi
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

raw=""
if [[ -n "${AI_QUOTA_CMD:-}" ]]; then
    raw="$(bash -c "$AI_QUOTA_CMD" 2>/dev/null | head -n 1 || true)"
elif [[ -n "${AI_QUOTA_URL:-}" ]] && command -v curl >/dev/null 2>&1; then
    raw="$(curl -fsSL --max-time 4 "$AI_QUOTA_URL" 2>/dev/null | head -n 1 || true)"
fi

if [[ -z "$raw" ]]; then
    out="$(emit_json true false "AI Quota" "Unavailable" 0)"
elif command -v jq >/dev/null 2>&1 && echo "$raw" | jq -e . >/dev/null 2>&1; then
    provider="$(echo "$raw" | jq -r '.provider // "AI Quota"')"
    used="$(echo "$raw" | jq -r '.used // empty')"
    limit="$(echo "$raw" | jq -r '.limit // empty')"
    unit="$(echo "$raw" | jq -r '.unit // "%"')"
    note="$(echo "$raw" | jq -r '.note // empty')"
    pct=0
    summary="${note:-Ready}"
    if [[ -n "$used" && -n "$limit" && "$limit" != "0" ]]; then
        pct="$(awk -v u="$used" -v l="$limit" 'BEGIN { p=int((u/l)*100); if (p<0) p=0; if (p>100) p=100; print p }')"
        summary="${used}/${limit} ${unit}"
        [[ -n "$note" ]] && summary="$summary · $note"
    fi
    out="$(emit_json true true "$provider" "$summary" "$pct")"
else
    out="$(emit_json true true "AI Quota" "$(printf '%s' "$raw" | cut -c1-80)" 0)"
fi

printf '%s\n' "$out" | tee "$CACHE_FILE"
