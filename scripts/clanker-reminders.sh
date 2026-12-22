#!/usr/bin/env bash
# =============================================================================
# Mado-Style Persistent Reminders & Tasks Manager (JSON)
# =============================================================================
# Usage:
#   clanker-reminders.sh list
#   clanker-reminders.sh add "<text>"
#   clanker-reminders.sh toggle <id>
#   clanker-reminders.sh remove <id>
#   clanker-reminders.sh clear-done
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd -P "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

ensure_runtime_dirs

STORE="$CACHY_CACHE_DIR/reminders.json"
[[ -f "$STORE" ]] || printf '[]\n' > "$STORE"

if ! command -v jq >/dev/null 2>&1; then
    printf '[]\n'
    exit 0
fi

# Validate JSON store
if ! jq -e 'type == "array"' "$STORE" >/dev/null 2>&1; then
    printf '[]\n' > "$STORE"
fi

action="${1:-list}"
arg="${2:-}"

case "$action" in
    list)
        jq -c '.' "$STORE"
        ;;
    add)
        text="$(printf '%s' "$arg" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//')"
        if [[ -n "$text" ]]; then
            id="$(date +%s%3N)"
            tmp="$(mktemp)"
            jq -c --arg id "$id" --arg text "$text" \
                '[{id: $id, text: $text, done: false}] + .' "$STORE" > "$tmp"
            mv "$tmp" "$STORE"
        fi
        jq -c '.' "$STORE"
        ;;
    toggle)
        if [[ -n "$arg" ]]; then
            tmp="$(mktemp)"
            jq -c --arg id "$arg" \
                'map(if .id == $id then .done = (.done | not) else . end)' "$STORE" > "$tmp"
            mv "$tmp" "$STORE"
        fi
        jq -c '.' "$STORE"
        ;;
    remove)
        if [[ -n "$arg" ]]; then
            tmp="$(mktemp)"
            jq -c --arg id "$arg" \
                'map(select(.id != $id))' "$STORE" > "$tmp"
            mv "$tmp" "$STORE"
        fi
        jq -c '.' "$STORE"
        ;;
    clear-done)
        tmp="$(mktemp)"
        jq -c 'map(select(.done | not))' "$STORE" > "$tmp"
        mv "$tmp" "$STORE"
        jq -c '.' "$STORE"
        ;;
    *)
        jq -c '.' "$STORE"
        ;;
esac
