#!/usr/bin/env bash
# =============================================================================
# Clanker IA — AI Quota Helper (JSON)
# =============================================================================
# Priority:
#   1. Custom AI_QUOTA_CMD / AI_QUOTA_URL from ~/.config/cachyos-dotfiles/local.conf
#   2. Automatic `agy usage --json` (5h & weekly usage %) if `agy` is installed
#   3. Graceful fallback ("Not configured")
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd -P "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

ensure_runtime_dirs
load_local_conf

CACHE_FILE="$CACHY_CACHE_DIR/ai-quota.json"
TTL="${AI_QUOTA_CACHE_TTL:-60}"
FORCE=0
[[ "${1:-}" == "--force" ]] && FORCE=1

emit_json() {
    local configured="$1"
    local ok="$2"
    local provider="$3"
    local summary="$4"
    local pct="$5"
    local pct_5h="${6:--1}"
    local pct_weekly="${7:--1}"

    if command -v jq >/dev/null 2>&1; then
        jq -nc \
            --argjson configured "$configured" \
            --argjson ok "$ok" \
            --arg provider "$provider" \
            --arg summary "$summary" \
            --argjson pct "$pct" \
            --argjson pct_5h "$pct_5h" \
            --argjson pct_weekly "$pct_weekly" \
            '{configured:$configured, ok:$ok, provider:$provider, summary:$summary, pct:$pct, pct_5h:$pct_5h, pct_weekly:$pct_weekly}'
    else
        printf '{"configured":%s,"ok":%s,"provider":"%s","summary":"%s","pct":%d,"pct_5h":%d,"pct_weekly":%d}\n' \
            "$configured" "$ok" "$provider" "$summary" "$pct" "$pct_5h" "$pct_weekly"
    fi
}

if (( FORCE == 0 )) && [[ -f "$CACHE_FILE" ]]; then
    now="$(date +%s)"
    mtime="$(stat -c %Y "$CACHE_FILE" 2>/dev/null || echo 0)"
    if (( now - mtime < TTL )); then
        cat "$CACHE_FILE"
        exit 0
    fi
fi

# 1. Explicit user override (local.conf)
if [[ -n "${AI_QUOTA_CMD:-}" || -n "${AI_QUOTA_URL:-}" ]]; then
    raw=""
    if [[ -n "${AI_QUOTA_CMD:-}" ]]; then
        raw="$(bash -c "$AI_QUOTA_CMD" 2>/dev/null | head -n 1 || true)"
    elif [[ -n "${AI_QUOTA_URL:-}" ]] && command -v curl >/dev/null 2>&1; then
        raw="$(curl -fsSL --max-time 4 "$AI_QUOTA_URL" 2>/dev/null | head -n 1 || true)"
    fi

    if [[ -z "$raw" ]]; then
        out="$(emit_json true false "AI Quota" "Unavailable" 0 -1 -1)"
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
        out="$(emit_json true true "$provider" "$summary" "$pct" -1 -1)"
    else
        out="$(emit_json true true "AI Quota" "$(printf '%s' "$raw" | cut -c1-80)" 0 -1 -1)"
    fi

    printf '%s\n' "$out" | tee "$CACHE_FILE"
    exit 0
fi

# 2. Automatic Antigravity CLI (`agy usage --json`) 5h & weekly usage
agy_bin="$(command -v agy 2>/dev/null || true)"
[[ -z "$agy_bin" && -x "$HOME/.local/bin/agy" ]] && agy_bin="$HOME/.local/bin/agy"

if [[ -n "$agy_bin" ]] && command -v jq >/dev/null 2>&1; then
    raw="$("$agy_bin" usage --json 2>/dev/null | tail -n 1 || true)"
    if [[ -n "$raw" ]] && echo "$raw" | jq -e '.command.data.groups' >/dev/null 2>&1; then
        read -r used_5h used_wk < <(
            echo "$raw" | jq -r '
                (.command.data.groups[0].buckets // []) as $b
                | ([$b[] | select(.window == "5h") | .remaining_fraction][0] // 1) as $r5
                | ([$b[] | select(.window == "weekly") | .remaining_fraction][0] // 1) as $rw
                | [((1 - $r5) * 100 | round), ((1 - $rw) * 100 | round)]
                | map(if . < 0 then 0 elif . > 100 then 100 else . end)
                | "\(.[0]) \(.[1])"
            '
        )
        max_pct=$(( used_5h > used_wk ? used_5h : used_wk ))
        summary="5h: ${used_5h}% usado · Semanal: ${used_wk}% usado"
        out="$(emit_json true true "Antigravity (agy)" "$summary" "$max_pct" "$used_5h" "$used_wk")"
        printf '%s\n' "$out" | tee "$CACHE_FILE"
        exit 0
    fi
fi

# 3. Fallback when neither custom endpoint nor agy usage is available
if [[ -f "$CACHE_FILE" ]]; then
    cat "$CACHE_FILE"
else
    emit_json false false "AI Quota" "Not configured" 0 -1 -1
fi
