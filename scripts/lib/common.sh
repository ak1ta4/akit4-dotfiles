#!/usr/bin/env bash
# Shared utilities for cachyos-dotfiles scripts and installers

set -euo pipefail

# Resolve repository root reliably (works from repo or via symlink in ~/.local/bin)
cachy_repo_root() {
    local src="${BASH_SOURCE[0]}"
    while [[ -L "$src" ]]; do
        local dir
        dir="$(cd -P "$(dirname "$src")" && pwd)"
        src="$(readlink "$src")"
        [[ "$src" != /* ]] && src="$dir/$src"
    done
    cd -P "$(dirname "$src")/../.." && pwd
}

CACHY_REPO_ROOT="${CACHY_REPO_ROOT:-$(cachy_repo_root)}"
CACHY_CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/cachyos-dotfiles"
CACHY_CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/cachyos-dotfiles"
CACHY_STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/cachyos-dotfiles-backups"
CACHY_LOCAL_CONF="$CACHY_CONFIG_DIR/local.conf"

# Logging helpers
_c_reset='\033[0m'
_c_bold='\033[1m'
_c_pink='\033[38;5;204m'
_c_cyan='\033[38;5;45m'
_c_amber='\033[38;5;215m'
_c_red='\033[38;5;203m'
_c_green='\033[38;5;114m'

log_info()  { printf '%b[INFO]%b  %s\n' "$_c_cyan" "$_c_reset" "$*"; }
log_ok()    { printf '%b[OK]%b    %s\n' "$_c_green" "$_c_reset" "$*"; }
log_warn()  { printf '%b[WARN]%b  %s\n' "$_c_amber" "$_c_reset" "$*" >&2; }
log_err()   { printf '%b[ERR]%b   %s\n' "$_c_red" "$_c_reset" "$*" >&2; }
log_stage() { printf '\n%b%b==> %s%b\n' "$_c_bold" "$_c_pink" "$*" "$_c_reset"; }

# Dry-run command executor (respects DRY_RUN=1)
DRY_RUN="${DRY_RUN:-0}"

run_cmd() {
    if [[ "$DRY_RUN" == "1" ]]; then
        printf '%b[DRY-RUN]%b %s\n' "$_c_amber" "$_c_reset" "$*"
        return 0
    fi
    "$@"
}

# Load user local.conf safely if present (defaults first)
load_local_conf() {
    DEFAULT_THEME="sakura"
    WALLPAPER_ROOT="$HOME/Pictures/Wallpapers"
    WORKSPACES_PER_MONITOR="true"
    RIGHT_MONITOR_OFFSET_Y="-240"
    MONITOR_PRIMARY_OVERRIDE=""
    MONITOR_LEFT_OVERRIDE=""
    MONITOR_RIGHT_OVERRIDE=""
    TINTERO_SERVICE="tintero.service"
    TINTERO_MODEL_PATH="$HOME/models/model.gguf"
    TINTERO_PORT="8085"
    AI_QUOTA_CMD=""
    AI_QUOTA_URL=""
    AI_QUOTA_CACHE_TTL="120"
    HOMELAB_SSH_TARGET=""
    HOMELAB_SNAPSHOT_CMD=""
    HOMELAB_SSH_TIMEOUT="4"
    HOMELAB_CACHE_TTL="60"
    SCREENSHOT_DIR="$HOME/Pictures/Screenshots"

    if [[ -f "$CACHY_LOCAL_CONF" ]]; then
        # shellcheck disable=SC1090
        source "$CACHY_LOCAL_CONF"
    fi
}

# Detect AUR helper (CachyOS ships paru by default; yay fallback)
detect_aur_helper() {
    if command -v paru >/dev/null 2>&1; then
        echo "paru"
    elif command -v yay >/dev/null 2>&1; then
        echo "yay"
    else
        echo ""
    fi
}

# Bootstrap paru-bin automatically if neither paru nor yay is installed (e.g. vanilla Arch)
ensure_aur_helper() {
    local existing
    existing="$(detect_aur_helper)"
    if [[ -n "$existing" ]]; then
        return 0
    fi

    if [[ "${EUID:-$(id -u)}" -eq 0 ]]; then
        log_err "No se puede instalar paru-bin como root (makepkg requiere usuario normal)."
        return 1
    fi

    if [[ "$DRY_RUN" == "1" ]]; then
        log_info "No se encontro paru ni yay; se instalaria paru-bin automaticamente:"
        run_cmd sudo pacman -S --needed --noconfirm base-devel git
        run_cmd git clone --depth 1 https://aur.archlinux.org/paru-bin.git /tmp/paru-bootstrap.XXXXXX/paru-bin
        run_cmd makepkg -si --noconfirm
        run_cmd rm -rf /tmp/paru-bootstrap.XXXXXX
        return 0
    fi

    if ! command -v pacman >/dev/null 2>&1; then
        log_warn "pacman no encontrado; no se puede instalar paru-bin automaticamente."
        return 1
    fi

    log_info "No se encontro paru ni yay; instalando paru-bin desde AUR..."
    sudo pacman -S --needed --noconfirm base-devel git

    local tmpdir rc=0
    tmpdir="$(mktemp -d -t paru-bootstrap.XXXXXX)"
    if git clone --depth 1 https://aur.archlinux.org/paru-bin.git "$tmpdir/paru-bin"; then
        (
            cd "$tmpdir/paru-bin"
            makepkg -si --noconfirm
        ) || rc=$?
    else
        rc=1
    fi
    rm -rf "$tmpdir"

    if (( rc != 0 )) || ! command -v paru >/dev/null 2>&1; then
        log_warn "No se pudo compilar/instalar paru-bin automaticamente (codigo: $rc)."
        return 1
    fi

    log_ok "paru instalado correctamente."
    return 0
}

# Install packages preferring official repos (pacman), falling back to AUR helper
install_pkgs() {
    if (( $# == 0 )); then
        return 0
    fi

    if ! command -v pacman >/dev/null 2>&1; then
        if [[ "$DRY_RUN" == "1" ]]; then
            log_info "Paquetes previstos (pacman/AUR): $*"
            run_cmd sudo pacman -S --needed --noconfirm "$@"
            return 0
        fi
        log_err "pacman no encontrado; no se pueden instalar paquetes: $*"
        return 1
    fi

    local official=()
    local aur=()
    local pkg

    for pkg in "$@"; do
        if pacman -Si "$pkg" >/dev/null 2>&1; then
            official+=("$pkg")
        else
            aur+=("$pkg")
        fi
    done

    if (( ${#official[@]} > 0 )); then
        log_info "Instalando desde repos oficiales (pacman): ${official[*]}"
        run_cmd sudo pacman -S --needed --noconfirm "${official[@]}"
    fi

    if (( ${#aur[@]} > 0 )); then
        local helper
        helper="$(detect_aur_helper)"
        if [[ -z "$helper" ]]; then
            ensure_aur_helper || true
            helper="$(detect_aur_helper)"
        fi
        if [[ -n "$helper" ]]; then
            log_info "Instalando desde AUR ($helper): ${aur[*]}"
            run_cmd "$helper" -S --needed --noconfirm "${aur[@]}"
        elif [[ "$DRY_RUN" == "1" ]]; then
            log_info "Instalando desde AUR (paru tras bootstrap): ${aur[*]}"
            run_cmd paru -S --needed --noconfirm "${aur[@]}"
        else
            log_warn "No se encontro paru ni yay; omitiendo paquetes AUR: ${aur[*]}"
        fi
    fi
}

# Best-effort single package install (never aborts entire stage on optional/renamed package)
install_pkg_optional() {
    local pkg="$1"

    if ! command -v pacman >/dev/null 2>&1; then
        if [[ "$DRY_RUN" == "1" ]]; then
            log_info "Paquete opcional previsto: $pkg"
            run_cmd sudo pacman -S --needed --noconfirm "$pkg"
            return 0
        fi
        log_warn "pacman no encontrado; omitiendo paquete opcional: $pkg"
        return 0
    fi

    if pacman -Si "$pkg" >/dev/null 2>&1; then
        run_cmd sudo pacman -S --needed --noconfirm "$pkg" || log_warn "No se pudo instalar $pkg"
        return 0
    fi

    local helper
    helper="$(detect_aur_helper)"
    if [[ -z "$helper" ]]; then
        ensure_aur_helper || true
        helper="$(detect_aur_helper)"
    fi
    if [[ -n "$helper" ]]; then
        run_cmd "$helper" -S --needed --noconfirm "$pkg" || log_warn "No se pudo instalar $pkg desde AUR"
    elif [[ "$DRY_RUN" == "1" ]]; then
        run_cmd paru -S --needed --noconfirm "$pkg"
    else
        log_warn "Sin helper AUR para paquete opcional: $pkg"
    fi
}

# Batch-install optional packages/fonts safely: fast pacman batch for available repos,
# per-package best-effort fallback so one renamed package never aborts the installer.
install_pkgs_resilient() {
    if (( $# == 0 )); then
        return 0
    fi

    if ! command -v pacman >/dev/null 2>&1; then
        if [[ "$DRY_RUN" == "1" ]]; then
            log_info "Paquetes opcionales/fuentes previstos: $*"
            run_cmd sudo pacman -S --needed --noconfirm "$@"
            return 0
        fi
        log_warn "pacman no encontrado; omitiendo paquetes opcionales: $*"
        return 0
    fi

    local official=()
    local fallback=()
    local pkg

    for pkg in "$@"; do
        if pacman -Si "$pkg" >/dev/null 2>&1; then
            official+=("$pkg")
        else
            fallback+=("$pkg")
        fi
    done

    if (( ${#official[@]} > 0 )); then
        log_info "Instalando utilidades/fuentes opcionales (pacman): ${official[*]}"
        if ! run_cmd sudo pacman -S --needed --noconfirm "${official[@]}"; then
            log_warn "Fallo en lote opcional de pacman; reintentando paquete a paquete..."
            for pkg in "${official[@]}"; do
                install_pkg_optional "$pkg"
            done
        fi
    fi

    if (( ${#fallback[@]} > 0 )); then
        for pkg in "${fallback[@]}"; do
            log_info "Intentando paquete opcional/AUR: $pkg"
            install_pkg_optional "$pkg"
        done
    fi
}

# Enable a systemd unit cleanly only if it exists on the system
enable_service_if_installed() {
    local svc="$1"

    if [[ "$DRY_RUN" == "1" ]]; then
        log_info "Habilitando servicio systemd (si esta instalado): $svc"
        run_cmd sudo systemctl enable "$svc"
        return 0
    fi

    if ! command -v systemctl >/dev/null 2>&1; then
        log_warn "systemctl no encontrado; omitiendo servicio $svc"
        return 0
    fi

    if systemctl list-unit-files "$svc" --no-legend 2>/dev/null | grep -q . \
        || [[ -f "/usr/lib/systemd/system/$svc" || -f "/etc/systemd/system/$svc" ]]; then
        log_info "Habilitando servicio systemd: $svc"
        sudo systemctl enable "$svc" || log_warn "No se pudo habilitar $svc"
    else
        log_info "Servicio $svc no esta instalado; omitiendo."
    fi
}

# Ensure standard directories exist
ensure_runtime_dirs() {
    mkdir -p "$CACHY_CONFIG_DIR" "$CACHY_CACHE_DIR"
}
