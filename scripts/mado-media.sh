#!/usr/bin/env bash
# =============================================================================
# Mado Media Helper for Quickshell (playerctl MPRIS + Album Art)
# =============================================================================

set -euo pipefail

if ! command -v playerctl >/dev/null 2>&1; then
    printf '{"available":false,"playing":false,"title":"","artist":"","art":"","player":""}\n'
    exit 0
fi

action="${1:-status}"
case "$action" in
    play-pause) playerctl play-pause >/dev/null 2>&1 || true ;;
    next)       playerctl next >/dev/null 2>&1 || true ;;
    previous)   playerctl previous >/dev/null 2>&1 || true ;;
    status)     ;;
esac

status="$(playerctl status 2>/dev/null || true)"
if [[ -z "$status" || "$status" == "Stopped" ]]; then
    printf '{"available":false,"playing":false,"title":"","artist":"","art":"","player":""}\n'
    exit 0
fi

title="$(playerctl metadata --format '{{title}}' 2>/dev/null || true)"
artist="$(playerctl metadata --format '{{artist}}' 2>/dev/null || true)"
art="$(playerctl metadata --format '{{mpris:artUrl}}' 2>/dev/null || true)"
player="$(playerctl metadata --format '{{playerName}}' 2>/dev/null || true)"

playing="false"
[[ "$status" == "Playing" ]] && playing="true"

jq -nc \
    --argjson available true \
    --argjson playing "$playing" \
    --arg title "$title" \
    --arg artist "$artist" \
    --arg art "$art" \
    --arg player "$player" \
    '{available:$available, playing:$playing, title:$title, artist:$artist, art:$art, player:$player}'
