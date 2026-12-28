#!/usr/bin/env bash
# =============================================================================
# Windows Snipping Tool Style Clip Recorder (wf-recorder + slurp + NVENC)
# Usage:
#   screen-record.sh area   Toggle region MP4 clip recording (slurp)
#   screen-record.sh full   Toggle active-monitor MP4 clip recording
#   screen-record.sh stop   Stop active recording if running
#   screen-record.sh status Emit JSON status for Quickshell bar REC pill
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd -P "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

ensure_runtime_dirs
load_local_conf

STATE_FILE="$AKIT4_CACHE_DIR/recording.json"
mode="${1:-area}"

is_running() {
    pgrep -x wf-recorder >/dev/null 2>&1
}

if [[ "$mode" == "status" ]]; then
    if is_running && [[ -f "$STATE_FILE" ]]; then
        cat "$STATE_FILE"
    else
        rm -f "$STATE_FILE"
        printf '{"recording":false,"started":0,"file":""}\n'
    fi
    exit 0
fi

stop_recording() {
    local out_file=""
    if [[ -f "$STATE_FILE" ]] && command -v jq >/dev/null 2>&1; then
        out_file="$(jq -r '.file // empty' "$STATE_FILE" 2>/dev/null || true)"
    fi

    pkill -INT -x wf-recorder 2>/dev/null || true
    # Wait up to 3s for MP4 moov atom finalization
    local i=0
    while is_running && (( i < 30 )); do
        sleep 0.1
        i=$((i + 1))
    done
    is_running && pkill -TERM -x wf-recorder 2>/dev/null || true
    rm -f "$STATE_FILE"

    if [[ -n "$out_file" && -f "$out_file" ]]; then
        if command -v wl-copy >/dev/null 2>&1; then
            printf 'file://%s\n' "$out_file" | wl-copy --type text/uri-list 2>/dev/null || true
        fi
        if command -v notify-send >/dev/null 2>&1; then
            notify-send -a "Clip" -t 2800 "Clip guardado y copiado" "$(basename "$out_file")" || true
        fi
    else
        command -v notify-send >/dev/null 2>&1 && notify-send -a "Clip" -t 2000 "Grabación detenida" || true
    fi
}

# Toggle stop if already recording (or explicit stop)
if [[ "$mode" == "stop" ]] || is_running; then
    stop_recording
    exit 0
fi

if ! command -v wf-recorder >/dev/null 2>&1; then
    command -v notify-send >/dev/null 2>&1 && notify-send -a "Clip" "Falta wf-recorder" "Instala: sudo pacman -S wf-recorder" || true
    exit 1
fi

mkdir -p "$SCREENSHOT_DIR"
# Auto-prune clips older than 7 days
find "$SCREENSHOT_DIR" -maxdepth 1 -type f -name 'clip_*.mp4' -mtime +7 -delete 2>/dev/null || true

ts="$(date +%Y-%m-%d_%H-%M-%S)"
out_file="$SCREENSHOT_DIR/clip_${ts}.mp4"

rec_args=(-f "$out_file" -r 60)

# Pick region or focused monitor
case "$mode" in
    area)
        command -v slurp >/dev/null 2>&1 || exit 1
        geom="$(slurp -b '#00000088' -c '#f03a65ff' -w 1 2>/dev/null || true)"
        [[ -z "$geom" ]] && exit 0
        rec_args+=(-g "$geom")
        ;;
    full)
        focused_mon=""
        if command -v hyprctl >/dev/null 2>&1 && command -v jq >/dev/null 2>&1; then
            focused_mon="$(hyprctl monitors -j 2>/dev/null | jq -r '.[] | select(.focused == true) | .name' | head -n 1 || true)"
        fi
        [[ -n "$focused_mon" ]] && rec_args+=(-o "$focused_mon")
        ;;
    *)
        exit 1
        ;;
esac

# Prefer NVIDIA NVENC hardware encoder (0 CPU load) if available, else fast x264
if command -v ffmpeg >/dev/null 2>&1 && ffmpeg -hide_banner -encoders 2>/dev/null | grep -q 'h264_nvenc'; then
    rec_args+=(-c h264_nvenc -p preset=p4 -p cq=23)
else
    rec_args+=(-c libx264 -p preset=ultrafast -p crf=23)
fi

# Capture desktop audio from default PipeWire sink monitor if available
if command -v pactl >/dev/null 2>&1; then
    def_sink="$(pactl get-default-sink 2>/dev/null || true)"
    if [[ -n "$def_sink" ]]; then
        rec_args+=(--audio="${def_sink}.monitor")
    fi
fi

now_s="$(date +%s)"
printf '{"recording":true,"started":%s,"file":"%s"}\n' "$now_s" "$out_file" > "$STATE_FILE"

nohup wf-recorder "${rec_args[@]}" >/dev/null 2>&1 &
disown || true

if command -v notify-send >/dev/null 2>&1; then
    notify-send -a "Clip" -t 2000 "Grabando clip" "Pulsa Super+Shift+R o clica REC en la barra para parar" || true
fi
