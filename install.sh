#!/usr/bin/env bash
# =============================================================================
# CachyOS + Hyprland + Quickshell Modular Installer
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd -P "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
export CACHY_REPO_ROOT="$SCRIPT_DIR"

# shellcheck source=scripts/lib/common.sh
source "$SCRIPT_DIR/scripts/lib/common.sh"

DRY_RUN=0
ONLY_DOTFILES=0
SKIP_CTF=0
SKIP_APPS=0
WITH_SECLISTS=0
WITH_SPICETIFY=0

usage() {
    cat <<'EOF'
Uso: ./install.sh [opciones]

Instalador modular para CachyOS + Hyprland + Quickshell (OLED + subtle anime).
No modifica particiones, arranque de Windows ni discos con BitLocker.

Opciones:
  --dry-run         Muestra que comandos se ejecutarian sin realizar cambios
  --only-dotfiles   Ejecuta unicamente la fase 05 (backups, symlinks y tema)
  --skip-apps       Omite la fase 03 (Firefox, Discord, Spotify, Orca)
  --skip-ctf        Omite la fase 04 (herramientas nativas de CTF)
  --with-seclists   Incluye el paquete seclists en la fase 04 (ocupa ~1 GB)
  --with-spicetify  Instala Spicetify junto con Spotify en la fase 03
  -h, --help        Muestra esta ayuda
EOF
}

while (( $# > 0 )); do
    case "$1" in
        --dry-run)        DRY_RUN=1 ;;
        --only-dotfiles)  ONLY_DOTFILES=1 ;;
        --skip-ctf)       SKIP_CTF=1 ;;
        --skip-apps)      SKIP_APPS=1 ;;
        --with-seclists)  WITH_SECLISTS=1 ;;
        --with-spicetify) WITH_SPICETIFY=1 ;;
        -h|--help)        usage; exit 0 ;;
        *)
            log_err "Opcion desconocida: $1"
            usage
            exit 1
            ;;
    esac
    shift
done

export DRY_RUN ONLY_DOTFILES SKIP_CTF SKIP_APPS WITH_SECLISTS WITH_SPICETIFY

if [[ "$EUID" -eq 0 ]]; then
    log_err "No ejecutes install.sh como root. El script pedira sudo solo cuando haga falta."
    exit 1
fi

log_stage "Iniciando instalador cachyos-dotfiles"
log_info "Repositorio: $CACHY_REPO_ROOT"
[[ "$DRY_RUN" == "1" ]] && log_warn "Modo DRY-RUN activo: no se aplicaran cambios en el sistema."

if [[ "$ONLY_DOTFILES" == "1" ]]; then
    log_info "Modo --only-dotfiles: ejecutando unicamente fase 05."
    bash "$SCRIPT_DIR/scripts/install/05-dotfiles.sh"
    exit 0
fi

# Verify Arch/CachyOS environment when running full installation
if [[ "$DRY_RUN" != "1" ]] && ! command -v pacman >/dev/null 2>&1; then
    log_err "pacman no encontrado. Usa --only-dotfiles o ejecuta esto en CachyOS/Arch Linux."
    exit 1
fi

bash "$SCRIPT_DIR/scripts/install/01-drivers.sh"
bash "$SCRIPT_DIR/scripts/install/02-desktop.sh"

if [[ "$SKIP_APPS" == "0" ]]; then
    bash "$SCRIPT_DIR/scripts/install/03-apps.sh"
else
    log_info "Fase 03 (apps) omitida por --skip-apps."
fi

if [[ "$SKIP_CTF" == "0" ]]; then
    bash "$SCRIPT_DIR/scripts/install/04-ctf-tools.sh"
else
    log_info "Fase 04 (CTF tools) omitida por --skip-ctf."
fi

bash "$SCRIPT_DIR/scripts/install/05-dotfiles.sh"

log_ok "Instalacion completada. Reinicia para activar NVIDIA DRM + Wayland + grupos de usuario."
