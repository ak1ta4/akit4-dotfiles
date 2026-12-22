#!/usr/bin/env bash
# =============================================================================
# Rollback Script — Restores pre-install backups from ~/.local/state
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd -P "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
# shellcheck source=scripts/lib/common.sh
source "$SCRIPT_DIR/scripts/lib/common.sh"

DRY_RUN=0
TARGET_TS=""
LIST_ONLY=0

usage() {
    cat <<'EOF'
Uso: ./rollback.sh [opciones] [timestamp]

Restaura los dotfiles previos guardados durante la fase 05 en:
  ~/.local/state/cachyos-dotfiles-backups/<timestamp>/

Opciones:
  --list       Lista los backups disponibles
  --dry-run    Muestra que restauraria sin modificar archivos
  -h, --help   Muestra esta ayuda
EOF
}

while (( $# > 0 )); do
    case "$1" in
        --list)    LIST_ONLY=1 ;;
        --dry-run) DRY_RUN=1 ;;
        -h|--help) usage; exit 0 ;;
        *)         TARGET_TS="$1" ;;
    esac
    shift
done

export DRY_RUN

if [[ ! -d "$CACHY_STATE_DIR" ]]; then
    log_warn "No existe ningun backup en $CACHY_STATE_DIR"
    exit 0
fi

mapfile -t backups < <(find "$CACHY_STATE_DIR" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' 2>/dev/null | sort -r || ls -1 "$CACHY_STATE_DIR" | sort -r)

if (( ${#backups[@]} == 0 )); then
    log_warn "No se encontraron snapshots de backup en $CACHY_STATE_DIR"
    exit 0
fi

if [[ "$LIST_ONLY" == "1" ]]; then
    log_info "Backups disponibles en $CACHY_STATE_DIR:"
    printf '  - %s\n' "${backups[@]}"
    exit 0
fi

if [[ -z "$TARGET_TS" ]]; then
    TARGET_TS="${backups[0]}"
fi

BACKUP_DIR="$CACHY_STATE_DIR/$TARGET_TS"
MANIFEST_FILE="$BACKUP_DIR/manifest.tsv"

if [[ ! -f "$MANIFEST_FILE" ]]; then
    log_err "No se encontro manifest.tsv en $BACKUP_DIR"
    exit 1
fi

log_stage "Restaurando backup: $TARGET_TS"

while IFS=$'\t' read -r action dst backup_rel; do
    [[ -z "$action" || "$action" == \#* ]] && continue

    case "$action" in
        remove)
            if [[ -L "$dst" ]]; then
                log_info "Eliminando symlink creado: $dst"
                run_cmd rm -f "$dst"
            fi
            ;;
        restore)
            src_bak="$BACKUP_DIR/files/$backup_rel"
            if [[ -e "$src_bak" || -L "$src_bak" ]]; then
                if [[ -L "$dst" || -e "$dst" ]]; then
                    run_cmd rm -rf "$dst"
                fi
                log_info "Restaurando: $dst"
                run_cmd mv "$src_bak" "$dst"
            else
                log_warn "Falta archivo en backup: $src_bak"
            fi
            ;;
    esac
done < "$MANIFEST_FILE"

log_ok "Rollback completado desde $BACKUP_DIR."
