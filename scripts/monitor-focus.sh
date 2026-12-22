#!/usr/bin/env bash
# =============================================================================
# Focus or Move Active Window to Monitor 1 (Left), 2 (Center), 3 (Right)
# Uses Hyprland 0.57 Lua eval API directly (hyprctl dispatch legacy removed).
# =============================================================================
# Usage:
#   monitor-focus.sh focus <1|2|3>
#   monitor-focus.sh move  <1|2|3>
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd -P "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

action="${1:-focus}"
slot="${2:-2}"

roles_file="$CACHY_CACHE_DIR/monitor-roles.json"
target_mon=""

if [[ -f "$roles_file" ]] && command -v jq >/dev/null 2>&1; then
    case "$slot" in
        1) target_mon="$(jq -r '.left // empty' "$roles_file")" ;;
        2) target_mon="$(jq -r '.primary // empty' "$roles_file")" ;;
        3) target_mon="$(jq -r '.right // empty' "$roles_file")" ;;
        *) exit 1 ;;
    esac
fi

# Fallback: order monitors left-to-right by X coordinate
if [[ -z "$target_mon" ]] && command -v hyprctl >/dev/null 2>&1 && command -v jq >/dev/null 2>&1; then
    idx=$(( slot - 1 ))
    target_mon="$(hyprctl monitors -j 2>/dev/null | jq -r --argjson i "$idx" 'sort_by(.x) | .[$i].name // empty')"
fi

[[ -z "$target_mon" ]] && exit 0

case "$action" in
    focus)
        hyprctl eval "hl.dispatch(hl.dsp.focus({ monitor = '$target_mon' }))" >/dev/null 2>&1 || true
        ;;
    move)
        hyprctl eval "hl.dispatch(hl.dsp.window.move({ monitor = '$target_mon' }))" >/dev/null 2>&1 || true
        hyprctl eval "hl.dispatch(hl.dsp.focus({ monitor = '$target_mon' }))" >/dev/null 2>&1 || true
        ;;
    *)
        exit 1
        ;;
esac
