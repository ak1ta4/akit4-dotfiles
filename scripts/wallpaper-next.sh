#!/usr/bin/env bash
# =============================================================================
# Wallpaper Switcher via swww (Theme-Aware)
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd -P "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

ensure_runtime_dirs
load_local_conf

# Detect wallpaper daemon (awww is the Arch successor to swww)
wp_bin=""
wp_daemon=""
if command -v awww >/dev/null 2>&1; then
    wp_bin="awww"
    wp_daemon="awww-daemon"
elif command -v swww >/dev/null 2>&1; then
    wp_bin="swww"
    wp_daemon="swww-daemon"
else
    log_warn "Neither awww nor swww is installed."
    exit 0
fi

# Start daemon lazily if not running
if ! pgrep -x "$wp_daemon" >/dev/null 2>&1; then
    "$wp_daemon" >/dev/null 2>&1 &
    sleep 0.3
fi

theme_name="sakura"
state_file="${XDG_CACHE_HOME:-$HOME/.cache}/cachyos-theme"
[[ -f "$state_file" ]] && theme_name="$(tr -d '[:space:]' < "$state_file")"

wp_dir="$WALLPAPER_ROOT/$theme_name"
[[ ! -d "$wp_dir" ]] && wp_dir="$WALLPAPER_ROOT"

if [[ ! -d "$wp_dir" ]]; then
    command -v notify-send >/dev/null 2>&1 && notify-send -t 2500 "Wallpaper" "Crea la carpeta $WALLPAPER_ROOT/$theme_name y añade fondos." || true
    exit 0
fi

mapfile -t wallpapers < <(find "$wp_dir" -maxdepth 1 -type f \( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' \) | sort)

if (( ${#wallpapers[@]} == 0 )); then
    command -v notify-send >/dev/null 2>&1 && notify-send -t 2500 "Wallpaper" "Sin imagenes en $wp_dir" || true
    exit 0
fi

idx_file="$CACHY_CACHE_DIR/wallpaper-idx-${theme_name}"
last_wp=""
[[ -f "$idx_file" ]] && last_wp="$(cat "$idx_file")"

next_wp="${wallpapers[0]}"
for i in "${!wallpapers[@]}"; do
    if [[ "${wallpapers[$i]}" == "$last_wp" ]]; then
        next_idx=$(( (i + 1) % ${#wallpapers[@]} ))
        next_wp="${wallpapers[$next_idx]}"
        break
    fi
done

printf '%s\n' "$next_wp" > "$idx_file"
"$wp_bin" img "$next_wp" \
    --transition-type grow \
    --transition-pos 0.5,0.5 \
    --transition-fps 120 \
    --transition-duration 0.6
