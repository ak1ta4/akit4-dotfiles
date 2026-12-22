#!/usr/bin/env bash
# =============================================================================
# Clanker / Bar — Secondary Monitors (DP-2, DP-3) Brightness Control (JSON)
# =============================================================================
# Usage:
#   clanker-brightness.sh status
#   clanker-brightness.sh up
#   clanker-brightness.sh down
#   clanker-brightness.sh toggle   # toggles 35% <-> 100%
#   clanker-brightness.sh set <20..100>
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd -P "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

ensure_runtime_dirs
load_local_conf

STATE_FILE="$CACHY_CACHE_DIR/secondary-brightness"
ROLES_FILE="$CACHY_CACHE_DIR/monitor-roles.json"

get_pct() {
    if [[ -f "$STATE_FILE" ]]; then
        local v
        v="$(tr -d '[:space:]' < "$STATE_FILE")"
        if [[ "$v" =~ ^[0-9]+$ ]]; then
            echo "$v"
            return 0
        fi
    fi
    awk -v b="${SECONDARY_BRIGHTNESS:-0.45}" 'BEGIN { printf "%d\n", int(b * 100 + 0.5) }'
}

apply_pct() {
    local pct="$1"
    (( pct < 15 )) && pct=15
    (( pct > 100 )) && pct=100

    printf '%s\n' "$pct" > "$STATE_FILE"

    local frac
    frac="$(awk -v p="$pct" 'BEGIN { printf "%.2f", p / 100.0 }')"
    local right_y="${RIGHT_MONITOR_OFFSET_Y:--240}"
    local right_transform="${RIGHT_MONITOR_TRANSFORM:-3}"

    if command -v hyprctl >/dev/null 2>&1 && [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
        local mon_left="" mon_right=""
        if [[ -f "$ROLES_FILE" ]] && command -v jq >/dev/null 2>&1; then
            mon_left="$(jq -r '.left // empty' "$ROLES_FILE")"
            mon_right="$(jq -r '.right // empty' "$ROLES_FILE")"
        fi
        if [[ -n "$mon_left" ]]; then
            hyprctl eval "hl.monitor({ output = '$mon_left', mode = '2560x1440@144', position = '0x0', scale = 1, sdrbrightness = $frac })" >/dev/null 2>&1 || true
        fi
        if [[ -n "$mon_right" ]]; then
            local rx="5120"
            [[ -z "$mon_left" ]] && rx="2560"
            hyprctl eval "hl.monitor({ output = '$mon_right', mode = '1920x1080@144', position = '${rx}x${right_y}', scale = 1, transform = $right_transform, sdrbrightness = $frac })" >/dev/null 2>&1 || true
        fi
    fi

    printf '{"available":true,"pct":%d}\n' "$pct"
}

action="${1:-status}"
cur="$(get_pct)"

case "$action" in
    status)
        printf '{"available":true,"pct":%d}\n' "$cur"
        ;;
    up)
        apply_pct $(( cur + 5 ))
        ;;
    down)
        apply_pct $(( cur - 5 ))
        ;;
    toggle)
        if (( cur > 50 )); then
            apply_pct 30
        else
            apply_pct 100
        fi
        ;;
    set)
        apply_pct "${2:-45}"
        ;;
    *)
        printf '{"available":true,"pct":%d}\n' "$cur"
        ;;
esac
