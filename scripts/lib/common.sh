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

# Install packages preferring official repos (pacman), falling back to AUR helper
install_pkgs() {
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
        if [[ -n "$helper" ]]; then
            log_info "Instalando desde AUR ($helper): ${aur[*]}"
            run_cmd "$helper" -S --needed --noconfirm "${aur[@]}"
        else
            log_warn "No se encontro paru ni yay; omitiendo paquetes AUR: ${aur[*]}"
        fi
    fi
}

# Best-effort single package install (never aborts entire stage on optional AUR package)
install_pkg_optional() {
    local pkg="$1"
    if pacman -Si "$pkg" >/dev/null 2>&1; then
        run_cmd sudo pacman -S --needed --noconfirm "$pkg" || log_warn "No se pudo instalar $pkg"
        return 0
    fi
    local helper
    helper="$(detect_aur_helper)"
    if [[ -n "$helper" ]]; then
        run_cmd "$helper" -S --needed --noconfirm "$pkg" || log_warn "No se pudo instalar $pkg desde AUR"
    else
        log_warn "Sin helper AUR para paquete opcional: $pkg"
    fi
}

# Ensure standard directories exist
ensure_runtime_dirs() {
    mkdir -p "$CACHY_CONFIG_DIR" "$CACHY_CACHE_DIR"
}
