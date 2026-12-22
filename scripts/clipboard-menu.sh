#!/usr/bin/env bash
# =============================================================================
# Windows Win+V Style Clipboard History Menu (cliphist + rofi + wl-copy)
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd -P "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

# Toggle off if rofi is already open
if pkill -x rofi 2>/dev/null; then
    exit 0
fi

if ! command -v cliphist >/dev/null 2>&1 || ! command -v rofi >/dev/null 2>&1; then
    command -v notify-send >/dev/null 2>&1 && notify-send "Portapapeles" "Falta cliphist o rofi" || true
    exit 1
fi

primary_mon="DP-1"
if [[ -f "$CACHY_CACHE_DIR/primary-monitor" ]]; then
    m="$(tr -d '[:space:]' < "$CACHY_CACHE_DIR/primary-monitor")"
    [[ -n "$m" ]] && primary_mon="$m"
fi

entries="$(cliphist list 2>/dev/null || true)"
if [[ -z "$entries" ]]; then
    command -v notify-send >/dev/null 2>&1 && notify-send -t 1800 "Portapapeles" "Historial vacío" || true
    exit 0
fi

selected="$(printf '%s\n' "$entries" | rofi -m "$primary_mon" -dmenu -i -p "󰅌 Portapapeles" -display-columns 2 2>/dev/null || true)"
[[ -z "$selected" ]] && exit 0

printf '%s\n' "$selected" | cliphist decode | wl-copy
