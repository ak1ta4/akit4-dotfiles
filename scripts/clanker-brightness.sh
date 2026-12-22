#!/usr/bin/env bash
# =============================================================================
# Per-Monitor Software Brightness & Warm Filter Persistence (JSON only)
# Never modifies physical monitor OSD settings.
# =============================================================================
# Usage:
#   clanker-brightness.sh status
#   clanker-brightness.sh save '<json>'
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd -P "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

ensure_runtime_dirs

STORE="$CACHY_CACHE_DIR/display-settings.json"
ROLES_FILE="$CACHY_CACHE_DIR/monitor-roles.json"

if ! command -v jq >/dev/null 2>&1; then
    printf '{"sec_pct":45,"monitors":[]}\n'
    exit 0
fi

init_store() {
    if [[ ! -f "$STORE" ]] || ! jq -e '.primary and .left and .right and (.primary.warmth != null)' "$STORE" >/dev/null 2>&1; then
        cat > "$STORE" <<'EOF'
{
  "primary": { "brightness": 100, "warmth": 0 },
  "left":    { "brightness": 45,  "warmth": 0 },
  "right":   { "brightness": 45,  "warmth": 0 }
}
EOF
    fi
}

emit_status() {
    local mon_primary="DP-1" mon_left="DP-2" mon_right="DP-3"
    if [[ -f "$ROLES_FILE" ]]; then
        mon_primary="$(jq -r '.primary // "DP-1"' "$ROLES_FILE")"
        mon_left="$(jq -r '.left // "DP-2"' "$ROLES_FILE")"
        mon_right="$(jq -r '.right // "DP-3"' "$ROLES_FILE")"
    fi

    jq -nc \
        --slurpfile s "$STORE" \
        --arg mp "$mon_primary" \
        --arg ml "$mon_left" \
        --arg mr "$mon_right" '
        ($s[0]) as $d |
        {
            sec_pct: ((($d.left.brightness + $d.right.brightness) / 2) | round),
            monitors: [
                { role: "left",    name: $ml, label: "LG Izquierda",         brightness: $d.left.brightness,    warmth: ($d.left.warmth // 0) },
                { role: "primary", name: $mp, label: "ASUS ROG 4K (Centro)", brightness: $d.primary.brightness, warmth: ($d.primary.warmth // 0) },
                { role: "right",   name: $mr, label: "AOC Derecha",          brightness: $d.right.brightness,   warmth: ($d.right.warmth // 0) }
            ]
        }
    '
}

init_store
action="${1:-status}"

case "$action" in
    status)
        emit_status
        ;;
    save)
        payload="${2:-}"
        if [[ -n "$payload" ]] && echo "$payload" | jq -e '.primary and .left and .right' >/dev/null 2>&1; then
            tmp="$(mktemp)"
            echo "$payload" | jq '.' > "$tmp"
            mv "$tmp" "$STORE"
        fi
        emit_status
        ;;
    *)
        emit_status
        ;;
esac
