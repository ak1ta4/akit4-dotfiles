#!/usr/bin/env bash
# =============================================================================
# Mado Game Mode Toggle for Hyprland (disables animations/blur/gaps for max FPS)
# =============================================================================

set -euo pipefail

STATE_FILE="$HOME/.cache/akit4-dotfiles/gamemode"
mkdir -p "$(dirname "$STATE_FILE")"

action="${1:-status}"
current="0"
[[ -f "$STATE_FILE" ]] && current="$(cat "$STATE_FILE" 2>/dev/null || echo 0)"

if [[ "$action" == "toggle" ]]; then
    if [[ "$current" == "1" ]]; then
        hyprctl reload >/dev/null 2>&1 || true
        echo "0" > "$STATE_FILE"
        current="0"
    else
        hyprctl --batch "keyword animations:enabled 0; keyword decoration:blur:enabled 0; keyword decoration:shadow:enabled 0; keyword general:gaps_in 0; keyword general:gaps_out 0; keyword decoration:rounding 0" >/dev/null 2>&1 || true
        echo "1" > "$STATE_FILE"
        current="1"
    fi
fi

if [[ "$current" == "1" ]]; then
    printf '{"enabled":true}\n'
else
    printf '{"enabled":false}\n'
fi
