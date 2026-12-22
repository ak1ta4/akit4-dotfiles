#!/usr/bin/env bash
# =============================================================================
# GlazeWM-Style Per-Monitor Workspaces (1-4 per monitor + 5-9 global)
# =============================================================================
# Usage:
#   workspace-smart.sh switch <1..9>
#   workspace-smart.sh move <1..9>
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd -P "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

load_local_conf

mode="${1:-switch}"
slot="${2:-1}"

if ! [[ "$slot" =~ ^[1-9]$ ]]; then
    exit 1
fi

target_ws="$slot"

if [[ "${WORKSPACES_PER_MONITOR:-true}" == "true" ]] && (( slot >= 1 && slot <= 4 )); then
    roles_file="$CACHY_CACHE_DIR/monitor-roles.json"
    if [[ -f "$roles_file" ]] && command -v jq >/dev/null 2>&1; then
        focused_mon="$(hyprctl monitors -j 2>/dev/null | jq -r '.[] | select(.focused == true) | .name' | head -n 1 || true)"
        mon_left="$(jq -r '.left // empty' "$roles_file")"
        mon_right="$(jq -r '.right // empty' "$roles_file")"

        if [[ -n "$focused_mon" && "$focused_mon" == "$mon_left" ]]; then
            target_ws=$(( 10 + slot ))
        elif [[ -n "$focused_mon" && "$focused_mon" == "$mon_right" ]]; then
            target_ws=$(( 20 + slot ))
        fi
    fi
fi

case "$mode" in
    switch)
        hyprctl dispatch "hl.dsp.focus({ workspace = \"$target_ws\" })" >/dev/null 2>&1 \
            || hyprctl dispatch workspace "$target_ws" >/dev/null
        ;;
    move)
        hyprctl dispatch "hl.dsp.window.move({ workspace = \"$target_ws\" })" >/dev/null 2>&1 \
            || hyprctl dispatch movetoworkspace "$target_ws" >/dev/null
        ;;
    *)
        exit 1
        ;;
esac
