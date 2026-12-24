#!/usr/bin/env bash
# =============================================================================
# Stage 03: Desktop Apps (Firefox, Discord, Spotify, Optional Spicetify, Orca)
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd -P "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
# shellcheck source=../lib/common.sh
source "$SCRIPT_DIR/../lib/common.sh"

log_stage "Fase 03: Aplicaciones de escritorio"

# Ensure AUR helper is ready before optional AUR apps (Spotify / Spicetify)
ensure_aur_helper || log_warn "Continuando sin helper AUR; Spotify/Spicetify pueden omitirse si solo estan en AUR."

install_pkgs firefox discord
if command -v pacman >/dev/null 2>&1 && pacman -Si spotify-launcher >/dev/null 2>&1; then
    install_pkgs spotify-launcher
else
    install_pkg_optional spotify
fi
install_pkgs_resilient obsidian

# Optional Spicetify installation (via --with-spicetify or interactive prompt)
want_spicetify="${WITH_SPICETIFY:-0}"
if [[ "$want_spicetify" == "0" && "$DRY_RUN" == "0" && -t 0 ]]; then
    read -r -p "¿Instalar Spicetify para Spotify? [s/N]: " ans || ans=""
    [[ "$ans" =~ ^[sSyY]$ ]] && want_spicetify=1
fi

if [[ "$want_spicetify" == "1" ]]; then
    log_info "Instalando unzip y spicetify-cli..."
    install_pkgs unzip
    install_pkg_optional spicetify-cli
    log_info "Nota Spicetify: ejecuta 'sudo chmod a+wr /opt/spotify /opt/spotify/Apps -R' y 'spicetify backup apply' tras abrir Spotify por primera vez."
fi

# Orca wrapper inheriting SSH_AUTH_SOCK + .desktop launcher
orca_bin="$HOME/.local/bin/orca"
orca_desktop="$HOME/.local/share/applications/orca.desktop"
orca_appimage_dir="$HOME/.local/share/orca"

log_info "Creando wrapper de Orca en $orca_bin (heredando SSH_AUTH_SOCK) y entrada .desktop"
if [[ "$DRY_RUN" == "1" ]]; then
    log_info "[DRY-RUN] Crearia $orca_bin y $orca_desktop apuntando a $orca_appimage_dir/orca.AppImage"
else
    mkdir -p "$HOME/.local/bin" "$HOME/.local/share/applications" "$orca_appimage_dir"

    cat > "$orca_bin" <<'EOF'
#!/usr/bin/env bash
# Wrapper for Orca AppImage preserving SSH_AUTH_SOCK and Wayland Ozone flags
set -euo pipefail

if [[ -z "${SSH_AUTH_SOCK:-}" && -S "${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/ssh-agent.socket" ]]; then
    export SSH_AUTH_SOCK="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/ssh-agent.socket"
fi

APPIMAGE="${ORCA_APPIMAGE:-$HOME/.local/share/orca/orca.AppImage}"
if [[ ! -x "$APPIMAGE" ]]; then
    echo "Orca AppImage no encontrado en: $APPIMAGE" >&2
    echo "Descarga el AppImage oficial de Orca, muevelo ahi y ejecuta: chmod +x \"$APPIMAGE\"" >&2
    exit 1
fi

exec "$APPIMAGE" --enable-features=UseOzonePlatform --ozone-platform-hint=auto --disable-gpu --disable-gpu-compositing "$@"
EOF
    chmod +x "$orca_bin"

    # Download latest x86_64 Orca AppImage automatically if not present
    if [[ ! -x "$orca_appimage_dir/orca.AppImage" ]] && command -v curl >/dev/null 2>&1 && command -v jq >/dev/null 2>&1; then
        log_info "Descargando ultima release x86_64 de Orca AppImage..."
        orca_url="$(curl -fsSL https://api.github.com/repos/stablyai/orca/releases/latest 2>/dev/null | jq -r '.assets[] | select(.name == "orca-linux.AppImage") | .browser_download_url' | head -n 1 || true)"
        if [[ -n "$orca_url" ]]; then
            curl -fL "$orca_url" -o "$orca_appimage_dir/orca.AppImage" && chmod +x "$orca_appimage_dir/orca.AppImage" || log_warn "No se pudo descargar Orca AppImage automaticamente."
        fi
    fi

    cat > "$orca_desktop" <<EOF
[Desktop Entry]
Name=Orca
Comment=Multi-agent IDE
Exec=$orca_bin %U
Terminal=false
Type=Application
Categories=Development;IDE;
StartupNotify=true
EOF
fi

# Optional Obsidian availability check
if command -v obsidian >/dev/null 2>&1; then
    log_ok "Obsidian ya esta instalado."
else
    log_info "Obsidian (opcional) no esta instalado. Si lo quieres: sudo pacman -S obsidian"
fi

log_ok "Fase 03 completada."
