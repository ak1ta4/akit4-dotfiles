#!/usr/bin/env bash
# =============================================================================
# One-Command Bootstrap for cachyos-dotfiles
# =============================================================================
# Safe for piped execution:
#   curl -fsSL https://raw.githubusercontent.com/ak1ta4/cachyos-dotfiles/main/bootstrap.sh | bash
#   curl -fsSL https://raw.githubusercontent.com/ak1ta4/cachyos-dotfiles/main/bootstrap.sh | bash -s -- --with-spicetify
# =============================================================================

set -euo pipefail

# Wrap entire script in main() so bash parses everything before running (curl | bash safety)
main() {
    local repo_url="${CACHY_REPO_URL:-https://github.com/ak1ta4/cachyos-dotfiles.git}"
    local target_dir="${CACHY_TARGET_DIR:-$HOME/cachyos-dotfiles}"
    local branch="${CACHY_BRANCH:-main}"

    local c_reset='\033[0m'
    local c_bold='\033[1m'
    local c_pink='\033[38;5;204m'
    local c_cyan='\033[38;5;45m'
    local c_amber='\033[38;5;215m'
    local c_red='\033[38;5;203m'
    local c_green='\033[38;5;114m'

    log_info()  { printf '%b[INFO]%b  %s\n' "$c_cyan" "$c_reset" "$*"; }
    log_ok()    { printf '%b[OK]%b    %s\n' "$c_green" "$c_reset" "$*"; }
    log_warn()  { printf '%b[WARN]%b  %s\n' "$c_amber" "$c_reset" "$*" >&2; }
    log_err()   { printf '%b[ERR]%b   %s\n' "$c_red" "$c_reset" "$*" >&2; }
    log_stage() { printf '\n%b%b==> %s%b\n' "$c_bold" "$c_pink" "$*" "$c_reset"; }

    usage() {
        cat <<'EOF'
Uso:
  curl -fsSL https://raw.githubusercontent.com/ak1ta4/cachyos-dotfiles/main/bootstrap.sh | bash
  curl -fsSL https://raw.githubusercontent.com/ak1ta4/cachyos-dotfiles/main/bootstrap.sh | bash -s -- [opciones de install.sh]

Bootstrap automatico de cachyos-dotfiles para Arch Linux (archinstall minimal) y CachyOS.
Instala git si falta, clona/actualiza ~/cachyos-dotfiles y lanza install.sh.

Variables opcionales:
  CACHY_REPO_URL    URL del repositorio (por defecto: https://github.com/ak1ta4/cachyos-dotfiles.git)
  CACHY_TARGET_DIR  Carpeta destino (por defecto: $HOME/cachyos-dotfiles)
  CACHY_BRANCH      Rama a clonar/actualizar (por defecto: main)

Opciones habituales reenviadas a install.sh:
  --dry-run             Muestra que comandos se ejecutarian sin realizar cambios
  --dm sddm|ly|none     Gestor de sesiones (por defecto: sddm)
  --only-dotfiles       Ejecuta unicamente la fase 05 (backups, symlinks y tema)
  --skip-apps           Omite la fase 03 (Firefox, Discord, Spotify, Orca)
  --skip-ctf            Omite la fase 04 (herramientas nativas de CTF)
  --with-seclists       Incluye seclists en la fase 04 (~1 GB)
  --with-spicetify      Instala Spicetify junto con Spotify en la fase 03
  -h, --help            Muestra esta ayuda
EOF
    }

    local dry_run=0
    local arg
    for arg in "$@"; do
        case "$arg" in
            --dry-run) dry_run=1 ;;
            -h|--help)
                usage
                exit 0
                ;;
        esac
    done

    if [[ "${EUID:-$(id -u)}" -eq 0 ]]; then
        log_err "No ejecutes bootstrap.sh como root. Usa tu usuario normal con permisos sudo."
        exit 1
    fi

    # Detect whether /dev/tty can actually be opened (needed when piped via curl | bash)
    local has_tty=0
    if [[ ! -t 0 ]] && (: < /dev/tty) 2>/dev/null; then
        has_tty=1
    fi

    run_step() {
        if [[ "$dry_run" == "1" ]]; then
            printf '%b[DRY-RUN]%b %s\n' "$c_amber" "$c_reset" "$*"
            return 0
        fi
        "$@"
    }

    run_interactive_step() {
        if [[ "$dry_run" == "1" ]]; then
            printf '%b[DRY-RUN]%b %s\n' "$c_amber" "$c_reset" "$*"
            return 0
        fi
        if [[ "$has_tty" == "1" ]]; then
            "$@" < /dev/tty
        else
            "$@"
        fi
    }

    log_stage "Bootstrap de cachyos-dotfiles"
    log_info "Repositorio: $repo_url ($branch)"
    log_info "Destino:     $target_dir"
    [[ "$dry_run" == "1" ]] && log_warn "Modo DRY-RUN activo: no se aplicaran cambios en el sistema."

    # 1. Ensure git is available
    if ! command -v git >/dev/null 2>&1; then
        if [[ "$dry_run" == "1" ]]; then
            log_info "git no encontrado; se instalaria con pacman."
            run_step sudo pacman -Sy --needed --noconfirm git
        else
            if ! command -v pacman >/dev/null 2>&1; then
                log_err "git y pacman no estan disponibles. Instala git manualmente en tu distribucion."
                exit 1
            fi
            log_info "git no encontrado; instalando git con pacman..."
            run_interactive_step sudo pacman -Sy --needed --noconfirm git
        fi
    else
        log_ok "git disponible."
    fi

    # 2. Clone or fast-forward pull without wiping local changes
    if [[ ! -e "$target_dir" ]]; then
        log_info "Clonando $repo_url en $target_dir..."
        run_step git clone --branch "$branch" "$repo_url" "$target_dir"
    elif [[ -d "$target_dir/.git" ]]; then
        local status_out=""
        if command -v git >/dev/null 2>&1; then
            status_out="$(git -C "$target_dir" status --porcelain 2>/dev/null || true)"
        fi
        if [[ -z "$status_out" ]]; then
            log_info "Repositorio ya presente y limpio en $target_dir; actualizando (fast-forward)..."
            if [[ "$dry_run" == "1" ]]; then
                run_step git -C "$target_dir" pull --ff-only origin "$branch"
            else
                if ! git -C "$target_dir" pull --ff-only origin "$branch"; then
                    log_warn "No se pudo hacer fast-forward pull (rama divergente o sin red). Continuando con la copia local actual."
                fi
            fi
        else
            log_warn "El repositorio en $target_dir tiene cambios locales sin confirmar."
            log_warn "Omitiendo 'git pull' para no sobrescribir tus ediciones locales."
        fi
    else
        log_err "La ruta $target_dir ya existe y no es un repositorio Git."
        log_err "Muevela o indica otra carpeta con CACHY_TARGET_DIR=/otra/ruta."
        exit 1
    fi

    # 3. Hand off to install.sh with interactive stdin restored when piped
    local installer="$target_dir/install.sh"
    if [[ "$dry_run" == "1" && ! -f "$installer" ]]; then
        log_info "[DRY-RUN] Ejecutaria: $installer $*"
        log_ok "Dry-run de bootstrap completado."
        exit 0
    fi

    if [[ ! -f "$installer" ]]; then
        log_err "No se encontro el instalador en: $installer"
        exit 1
    fi

    [[ "$dry_run" != "1" ]] && chmod +x "$installer"
    log_info "Lanzando instalador: $installer $*"

    if [[ "$has_tty" == "1" ]]; then
        exec "$installer" "$@" < /dev/tty
    else
        exec "$installer" "$@"
    fi
}

main "$@"
