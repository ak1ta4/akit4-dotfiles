#!/usr/bin/env bash
# =============================================================================
# Mado Media Helper for Quickshell (playerctl MPRIS + Album Art)
# =============================================================================

set -euo pipefail

if ! command -v playerctl >/dev/null 2>&1; then
    printf '{"available":false,"playing":false,"title":"","artist":"","art":"","player":""}\n'
    exit 0
fi

is_dedicated_player() {
    local base="${1%%.*}"
    base="${base,,}"
    case "$base" in
        spotify|spotifyd|ncspot|mpv|vlc) return 0 ;;
        *) return 1 ;;
    esac
}

pick_player() {
    local -a players=()
    mapfile -t players < <(playerctl -l 2>/dev/null || true)
    (( ${#players[@]} == 0 )) && return 0

    local p st
    local playing_dedicated="" playing_any="" paused_dedicated="" paused_any=""
    for p in "${players[@]}"; do
        [[ -z "$p" ]] && continue
        st="$(playerctl -p "$p" status 2>/dev/null || true)"
        if [[ "$st" == "Playing" ]]; then
            if is_dedicated_player "$p"; then
                [[ -z "$playing_dedicated" ]] && playing_dedicated="$p"
            else
                [[ -z "$playing_any" ]] && playing_any="$p"
            fi
        elif [[ "$st" == "Paused" ]]; then
            if is_dedicated_player "$p"; then
                [[ -z "$paused_dedicated" ]] && paused_dedicated="$p"
            else
                [[ -z "$paused_any" ]] && paused_any="$p"
            fi
        fi
    done

    if [[ -n "$playing_dedicated" ]]; then
        printf '%s\n' "$playing_dedicated"
    elif [[ -n "$playing_any" ]]; then
        printf '%s\n' "$playing_any"
    elif [[ -n "$paused_dedicated" ]]; then
        printf '%s\n' "$paused_dedicated"
    elif [[ -n "$paused_any" ]]; then
        printf '%s\n' "$paused_any"
    else
        printf '%s\n' "${players[0]}"
    fi
}

target="$(pick_player)"
if [[ -z "$target" ]]; then
    printf '{"available":false,"playing":false,"title":"","artist":"","art":"","player":""}\n'
    exit 0
fi

action="${1:-status}"
case "$action" in
    play-pause) playerctl -p "$target" play-pause >/dev/null 2>&1 || true ;;
    next)       playerctl -p "$target" next >/dev/null 2>&1 || true ;;
    previous)   playerctl -p "$target" previous >/dev/null 2>&1 || true ;;
    status)     ;;
esac

status="$(playerctl -p "$target" status 2>/dev/null || true)"
if [[ -z "$status" || "$status" == "Stopped" ]]; then
    printf '{"available":false,"playing":false,"title":"","artist":"","art":"","player":""}\n'
    exit 0
fi

title="$(playerctl -p "$target" metadata --format '{{title}}' 2>/dev/null || true)"
artist="$(playerctl -p "$target" metadata --format '{{artist}}' 2>/dev/null || true)"
art="$(playerctl -p "$target" metadata --format '{{mpris:artUrl}}' 2>/dev/null || true)"
player="$(playerctl -p "$target" metadata --format '{{playerName}}' 2>/dev/null || true)"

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
