#!/usr/bin/env bash
# =============================================================================
# Screenshot Helper (grim + slurp + swappy + wl-copy)
# =============================================================================
# Usage:
#   screenshot.sh area   Interactive region capture -> clipboard + file + swappy
#   screenshot.sh full   Active monitor / full screen -> clipboard + file + swappy
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd -P "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

load_local_conf

mode="${1:-area}"
mkdir -p "$SCREENSHOT_DIR"
# Auto-prune screenshots older than 7 days to keep disk usage clean
find "$SCREENSHOT_DIR" -maxdepth 1 -type f \( -name '*.png' -o -name '*.jpg' -o -name '*.jpeg' -o -name '*.webp' \) -mtime +7 -delete 2>/dev/null || true
ts="$(date +%Y-%m-%d_%H-%M-%S)"
out_file="$SCREENSHOT_DIR/screenshot_${ts}.png"

if ! command -v grim >/dev/null 2>&1; then
    command -v notify-send >/dev/null 2>&1 && notify-send "Screenshot" "grim no esta instalado" || true
    exit 1
fi

case "$mode" in
    area)
        if ! command -v slurp >/dev/null 2>&1; then
            exit 1
        fi
        geom="$(slurp -b '#00000088' -c '#f03a65ff' -w 1 2>/dev/null || true)"
        [[ -z "$geom" ]] && exit 0
        grim -g "$geom" "$out_file"
        ;;
    full)
        focused_mon=""
        if command -v hyprctl >/dev/null 2>&1 && command -v jq >/dev/null 2>&1; then
            focused_mon="$(hyprctl monitors -j 2>/dev/null | jq -r '.[] | select(.focused == true) | .name' | head -n 1 || true)"
        fi
        if [[ -n "$focused_mon" ]]; then
            grim -o "$focused_mon" "$out_file"
        else
            grim "$out_file"
        fi
        ;;
    *)
        exit 1
        ;;
esac

if [[ -f "$out_file" ]]; then
    if command -v wl-copy >/dev/null 2>&1; then
        wl-copy --type image/png < "$out_file"
    fi
    if command -v notify-send >/dev/null 2>&1; then
        notify-send -a "Screenshot" -t 2200 "Captura copiada" "$(basename "$out_file")" || true
    fi
fi
