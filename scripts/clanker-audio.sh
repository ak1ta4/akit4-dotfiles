#!/usr/bin/env bash
# =============================================================================
# PipeWire Audio Helper for Quickshell Top Bar (wpctl)
# =============================================================================
# Usage:
#   clanker-audio.sh status    Output JSON {volume, muted, sink}
#   clanker-audio.sh up        Increase volume by 5%
#   clanker-audio.sh down      Decrease volume by 5%
#   clanker-audio.sh mute      Toggle mute
#   clanker-audio.sh cycle     Cycle default output sink
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd -P "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"

action="${1:-status}"

if ! command -v wpctl >/dev/null 2>&1; then
    printf '{"available":false,"volume":0,"muted":false,"sink":"Audio N/A"}\n'
    exit 0
fi

case "$action" in
    up)    wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+ >/dev/null 2>&1 || true ;;
    down)  wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%- >/dev/null 2>&1 || true ;;
    mute)  wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle >/dev/null 2>&1 || true ;;
    cycle) "$SCRIPT_DIR/audio-cycle.sh" >/dev/null 2>&1 || true ;;
    status) ;;
esac

vol_raw="$(wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null || echo "Volume: 0.00")"
muted="false"
[[ "$vol_raw" == *"[MUTED]"* ]] && muted="true"

vol_num="$(echo "$vol_raw" | awk '{print int($2 * 100 + 0.5)}')"
[[ "$vol_num" =~ ^[0-9]+$ ]] || vol_num=0

sink_name="$(wpctl inspect @DEFAULT_AUDIO_SINK@ 2>/dev/null | awk -F'"' '/node\.description/ {print $2; exit}' || true)"
[[ -z "$sink_name" ]] && sink_name="Default Output"
sink_short="$(printf '%s' "$sink_name" | cut -c1-24)"

if command -v jq >/dev/null 2>&1; then
    jq -nc --argjson vol "$vol_num" --argjson muted "$muted" --arg sink "$sink_short" \
        '{available:true, volume:$vol, muted:$muted, sink:$sink}'
else
    printf '{"available":true,"volume":%d,"muted":%s,"sink":"%s"}\n' "$vol_num" "$muted" "$sink_short"
fi
