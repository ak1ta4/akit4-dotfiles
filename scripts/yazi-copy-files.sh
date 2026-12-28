#!/usr/bin/env bash
# =============================================================================
# Copy file(s) from Yazi to Wayland clipboard (image/png for single image,
# text/uri-list for videos/documents/multiple files) for Ctrl+V into Orca/Discord
# =============================================================================

set -euo pipefail

(( $# == 0 )) && exit 0

if (( $# == 1 )) && [[ -f "$1" ]]; then
    lower="${1,,}"
    case "$lower" in
        *.png)
            wl-copy --type image/png < "$1" >/dev/null 2>&1
            command -v notify-send >/dev/null 2>&1 && notify-send -a "Yazi" -t 1500 "Imagen copiada" "$(basename "$1")" || true
            exit 0
            ;;
        *.jpg|*.jpeg|*.webp|*.bmp)
            if command -v ffmpeg >/dev/null 2>&1; then
                tmp="$(mktemp --suffix=.png)"
                if ffmpeg -y -v error -i "$1" -frames:v 1 "$tmp" 2>/dev/null && [[ -s "$tmp" ]]; then
                    wl-copy --type image/png < "$tmp" >/dev/null 2>&1
                    rm -f "$tmp"
                    command -v notify-send >/dev/null 2>&1 && notify-send -a "Yazi" -t 1500 "Imagen copiada" "$(basename "$1")" || true
                    exit 0
                fi
                rm -f "$tmp"
            fi
            ;;
    esac
fi

# Videos, PDFs, or multiple files -> text/uri-list (standard file paste)
{
    for p in "$@"; do
        abs="$(readlink -f "$p" 2>/dev/null || printf '%s' "$p")"
        printf 'file://%s\n' "$abs"
    done
} | wl-copy --type text/uri-list >/dev/null 2>&1

if command -v notify-send >/dev/null 2>&1; then
    if (( $# == 1 )); then
        notify-send -a "Yazi" -t 1500 "Archivo copiado" "$(basename "$1")" || true
    else
        notify-send -a "Yazi" -t 1500 "Archivos copiados" "$# elementos" || true
    fi
fi
