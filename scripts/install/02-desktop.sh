#!/usr/bin/env bash
# =============================================================================
# Stage 02: Hyprland, Quickshell, Wayland Stack, Fonts & Core CLI Utils
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd -P "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
# shellcheck source=../lib/common.sh
source "$SCRIPT_DIR/../lib/common.sh"

log_stage "Fase 02: Hyprland, Quickshell, Portals, Fuentes y Utilidades"

# Check whether distro provides rofi-wayland or unified Wayland-capable rofi
rofi_pkg="rofi-wayland"
if command -v pacman >/dev/null 2>&1; then
    if ! pacman -Si rofi-wayland >/dev/null 2>&1 && pacman -Si rofi >/dev/null 2>&1; then
        rofi_pkg="rofi"
    fi
fi

pkgs=(
    hyprland
    quickshell
    xdg-desktop-portal-hyprland
    xdg-desktop-portal-gtk
    qt6-wayland
    qt5-wayland
    swww
    "$rofi_pkg"
    mako
    libnotify
    hyprlock
    hypridle
    kitty
    grim
    slurp
    swappy
    wl-clipboard
    cliphist
    polkit-kde-agent
    playerctl
    pamixer
    btop
    yazi
    ripgrep
    fd
    fzf
    jq
    starship
    fastfetch
    python
    ttf-jetbrains-mono-nerd
    noto-fonts-cjk
    inter-font
)

install_pkgs "${pkgs[@]}"

log_ok "Fase 02 completada."
