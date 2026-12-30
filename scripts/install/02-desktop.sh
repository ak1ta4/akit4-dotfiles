#!/usr/bin/env bash
# =============================================================================
# Stage 02: Hyprland, Quickshell, Wayland Stack, Display Manager, Fonts & CLI
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd -P "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
# shellcheck source=../lib/common.sh
source "$SCRIPT_DIR/../lib/common.sh"

DISPLAY_MANAGER="${DISPLAY_MANAGER:-sddm}"

log_stage "Fase 02: Hyprland, Quickshell, Portals, Display Manager, Fuentes y Utilidades"

# Ensure an AUR helper exists before installing packages that may live in AUR on vanilla Arch
ensure_aur_helper || log_warn "Continuando sin helper AUR; algunos paquetes AUR pueden omitirse."

# Check whether distro provides rofi-wayland or unified Wayland-capable rofi
rofi_pkg="rofi-wayland"
if command -v pacman >/dev/null 2>&1; then
    if ! pacman -Si rofi-wayland >/dev/null 2>&1 && pacman -Si rofi >/dev/null 2>&1; then
        rofi_pkg="rofi"
    fi
fi

# Core Hyprland + Wayland essentials
core_pkgs=(
    hyprland
    xdg-desktop-portal-hyprland
    xdg-desktop-portal-gtk
    xdg-desktop-portal-gnome
    qt6-wayland
    "$rofi_pkg"
    mako
    libnotify
    hyprlock
    hypridle
    kitty
    grim
    slurp
    wf-recorder
    wl-clipboard
    polkit-kde-agent
    jq
    python
    unzip
    xorg-xrdb
    xsettingsd
)

install_pkgs "${core_pkgs[@]}"

# Quickshell: official repo on Arch Linux, AUR (quickshell or quickshell-git) on vanilla Arch
if command -v pacman >/dev/null 2>&1 && pacman -Si quickshell >/dev/null 2>&1; then
    install_pkgs quickshell
else
    log_info "Instalando quickshell (AUR/best-effort)..."
    install_pkg_optional quickshell
    if [[ "$DRY_RUN" != "1" ]] && ! command -v quickshell >/dev/null 2>&1 && ! command -v qs >/dev/null 2>&1; then
        log_warn "quickshell no disponible; probando fallback quickshell-git..."
        install_pkg_optional quickshell-git
    fi
fi

# Wallpaper daemon (awww is the Arch successor to swww)
if command -v pacman >/dev/null 2>&1 && pacman -Si awww >/dev/null 2>&1; then
    install_pkgs awww
else
    install_pkg_optional awww
    if [[ "$DRY_RUN" != "1" ]] && ! command -v awww >/dev/null 2>&1 && ! command -v swww >/dev/null 2>&1; then
        install_pkg_optional swww
    fi
fi

# Optional utilities & fonts: installed resiliently so one renamed package on vanilla Arch
# never crashes the desktop stage.
optional_pkgs=(
    qt5-wayland
    swappy
    cliphist
    playerctl
    pamixer
    btop
    yazi
    ripgrep
    fd
    fzf
    starship
    fastfetch
    ttf-jetbrains-mono-nerd
    ttf-nerd-fonts-symbols
    ttf-dejavu
    noto-fonts
    noto-fonts-cjk
    noto-fonts-emoji
    inter-font
    papirus-icon-theme
    thunar
    thunar-archive-plugin
    gvfs
    github-cli
)

install_pkgs_resilient "${optional_pkgs[@]}"

# =============================================================================
# Display Manager setup (sddm | ly | none)
# =============================================================================

detect_active_dm() {
    local dm_link target svc

    # 1. Check systemd display-manager.service alias symlink
    dm_link="/etc/systemd/system/display-manager.service"
    if [[ -L "$dm_link" ]]; then
        target="$(readlink -f "$dm_link" 2>/dev/null || true)"
        if [[ -n "$target" ]]; then
            basename "$target"
            return 0
        fi
    fi

    # 2. Fallback: query systemctl for common display managers
    if command -v systemctl >/dev/null 2>&1; then
        for svc in gdm.service lightdm.service sddm.service lxdm.service ly.service ly@tty2.service greetd.service emptty.service; do
            if systemctl is-enabled "$svc" >/dev/null 2>&1; then
                echo "$svc"
                return 0
            fi
        done
    fi

    echo ""
}

configure_sddm() {
    log_info "Configurando SDDM (greeter X11 seguro para NVIDIA multi-monitor + tema OLED oscuro)..."

    # xorg-server ensures SDDM's X11 greeter works even after a minimal archinstall
    install_pkgs sddm
    install_pkgs_resilient xorg-server qt6-svg qt6-virtualkeyboard qt6-multimedia-ffmpeg

    local theme_src="$AKIT4_REPO_ROOT/config/sddm/akit4-oled"
    local theme_dst="/usr/share/sddm/themes/akit4-oled"
    local conf_dir="/etc/sddm.conf.d"
    local conf_file="$conf_dir/10-akit4-oled.conf"
    local state_file="/var/lib/sddm/state.conf"

    if [[ -d "$theme_src" ]]; then
        log_info "Instalando tema SDDM OLED integrado en $theme_dst"
        if [[ "$DRY_RUN" == "1" ]]; then
            run_cmd sudo mkdir -p "$theme_dst"
            run_cmd sudo cp -a "$theme_src/." "$theme_dst/"
        else
            sudo mkdir -p "$theme_dst"
            sudo cp -a "$theme_src/." "$theme_dst/"
            sudo chmod 644 "$theme_dst"/*
        fi
    else
        log_warn "No se encontro el tema SDDM en $theme_src; se usara el tema por defecto de SDDM."
    fi

    if [[ -f "$conf_file" ]]; then
        local ts
        ts="$(date +%Y%m%d-%H%M%S)"
        log_info "Copia de seguridad de $conf_file -> ${conf_file}.bak.${ts}"
        run_cmd sudo cp -a "$conf_file" "${conf_file}.bak.${ts}"
    fi

    log_info "Escribiendo configuracion SDDM en $conf_file (DisplayServer=x11 para estabilidad NVIDIA 3x4K)"
    if [[ "$DRY_RUN" == "1" ]]; then
        log_info "[DRY-RUN] Escribiria $conf_file (DisplayServer=x11, Current=akit4-oled, Wayland SessionDir)"
    else
        sudo mkdir -p "$conf_dir"
        cat <<'EOF' | sudo tee "$conf_file" >/dev/null
# Managed by akit4-dotfiles (stage 02-desktop)
# X11 greeter launching the Hyprland Wayland session is the safest default on
# NVIDIA multi-monitor 4K setups (avoids Wayland greeter black-screens).
[General]
DisplayServer=x11
InputMethod=

[Theme]
Current=akit4-oled
CursorTheme=Adwaita
Font=Inter,11,-1,5,400,0,0,0,0,0

[Users]
RememberLastUser=true
RememberLastSession=true

[Wayland]
SessionDir=/usr/share/wayland-sessions
EOF
    fi

    # Pre-select Hyprland session cleanly on first boot (only if state.conf does not exist yet)
    if [[ ! -f "$state_file" ]]; then
        log_info "Preseleccionando sesion Hyprland en $state_file"
        if [[ "$DRY_RUN" == "1" ]]; then
            log_info "[DRY-RUN] Crearia $state_file con Session=/usr/share/wayland-sessions/hyprland.desktop"
        else
            sudo mkdir -p /var/lib/sddm
            printf '[Last]\nSession=/usr/share/wayland-sessions/hyprland.desktop\n' | sudo tee "$state_file" >/dev/null
            if id sddm >/dev/null 2>&1; then
                sudo chown sddm:sddm /var/lib/sddm "$state_file"
            fi
        fi
    fi

    local active_dm
    active_dm="$(detect_active_dm)"
    if [[ -n "$active_dm" && "$active_dm" != "sddm.service" ]]; then
        log_warn "Ya hay otro gestor de sesiones habilitado: $active_dm. No se sobrescribira automaticamente."
        log_warn "Si quieres cambiar a SDDM manualmente, ejecuta:"
        log_warn "  sudo systemctl disable $active_dm && sudo systemctl enable sddm.service"
    elif [[ "$active_dm" == "sddm.service" ]]; then
        log_ok "sddm.service ya esta habilitado."
    else
        enable_service_if_installed sddm.service
    fi
}

configure_ly() {
    log_info "Configurando Ly (display manager TUI ligero)..."
    install_pkgs ly

    local active_dm
    active_dm="$(detect_active_dm)"
    if [[ -n "$active_dm" && "$active_dm" != "ly.service" && "$active_dm" != ly@*.service ]]; then
        log_warn "Ya hay otro gestor de sesiones habilitado: $active_dm. No se sobrescribira automaticamente."
        log_warn "Si quieres cambiar a Ly manualmente, ejecuta:"
        log_warn "  sudo systemctl disable $active_dm && sudo systemctl enable ly.service"
        return 0
    elif [[ "$active_dm" == "ly.service" || "$active_dm" == ly@*.service ]]; then
        log_ok "$active_dm ya esta habilitado."
        return 0
    fi

    if [[ "$DRY_RUN" == "1" ]]; then
        enable_service_if_installed ly.service
        return 0
    fi

    if command -v systemctl >/dev/null 2>&1; then
        if systemctl list-unit-files ly.service --no-legend 2>/dev/null | grep -q . \
            || [[ -f /usr/lib/systemd/system/ly.service ]]; then
            log_info "Habilitando servicio systemd: ly.service"
            sudo systemctl enable ly.service
        elif systemctl list-unit-files 'ly@.service' --no-legend 2>/dev/null | grep -q . \
            || [[ -f '/usr/lib/systemd/system/ly@.service' ]]; then
            log_info "Habilitando servicio systemd: ly@tty2.service (unidad template de Arch)"
            sudo systemctl enable ly@tty2.service
        else
            log_warn "No se encontro ly.service ni ly@.service tras instalar ly."
        fi
    fi
}

case "$DISPLAY_MANAGER" in
    sddm)
        configure_sddm
        ;;
    ly)
        configure_ly
        ;;
    none)
        log_info "Gestor de sesiones omitido por --dm none (podras iniciar Hyprland desde TTY ejecutando 'Hyprland')."
        ;;
    *)
        log_err "DISPLAY_MANAGER invalido: $DISPLAY_MANAGER (usa sddm, ly o none)"
        exit 1
        ;;
esac

# Ensure NetworkManager & Bluetooth services are enabled cleanly if installed
enable_service_if_installed NetworkManager.service
enable_service_if_installed bluetooth.service

log_ok "Fase 02 completada."
