#!/usr/bin/env bash
# =============================================================================
# Per-Monitor Brightness & Contrast Controller (Hyprland 0.57 Lua sdrbrightness/sdrsaturation)
# =============================================================================
# Usage:
#   clanker-brightness.sh status
#   clanker-brightness.sh set <primary|left|right> <brightness_20..100> <contrast_50..130>
#   clanker-brightness.sh up | down | toggle    (scroll/quick action on secondary monitors)
#   clanker-brightness.sh reset
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd -P "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

ensure_runtime_dirs
load_local_conf

STORE="$CACHY_CACHE_DIR/display-settings.json"
ROLES_FILE="$CACHY_CACHE_DIR/monitor-roles.json"

if ! command -v jq >/dev/null 2>&1; then
    printf '{"monitors":[],"sec_pct":45}\n'
    exit 0
fi

# Initialize default state if missing
init_store() {
    if [[ ! -f "$STORE" ]] || ! jq -e '.primary and .left and .right' "$STORE" >/dev/null 2>&1; then
        cat > "$STORE" <<'EOF'
{
  "primary": { "brightness": 100, "contrast": 100 },
  "left":    { "brightness": 45,  "contrast": 100 },
  "right":   { "brightness": 45,  "contrast": 100 }
}
EOF
    fi
}

clamp() {
    local v="$1" min="$2" max="$3"
    (( v < min )) && v="$min"
    (( v > max )) && v="$max"
    echo "$v"
}

apply_role() {
    local role="$1"
    local b c b_frac c_frac
    b="$(jq -r --arg r "$role" '.[$r].brightness // 100' "$STORE")"
    c="$(jq -r --arg r "$role" '.[$r].contrast // 100' "$STORE")"
    b_frac="$(awk -v p="$b" 'BEGIN { printf "%.2f", p / 100.0 }')"
    c_frac="$(awk -v p="$c" 'BEGIN { printf "%.2f", p / 100.0 }')"

    if ! command -v hyprctl >/dev/null 2>&1 || [[ -z "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
        return 0
    fi

    local mon_primary="" mon_left="" mon_right=""
    if [[ -f "$ROLES_FILE" ]]; then
        mon_primary="$(jq -r '.primary // empty' "$ROLES_FILE")"
        mon_left="$(jq -r '.left // empty' "$ROLES_FILE")"
        mon_right="$(jq -r '.right // empty' "$ROLES_FILE")"
    fi

    local right_y="${RIGHT_MONITOR_OFFSET_Y:--240}"
    local right_transform="${RIGHT_MONITOR_TRANSFORM:-3}"

    case "$role" in
        primary)
            [[ -z "$mon_primary" ]] && return 0
            local px="2560"
            [[ -z "$mon_left" ]] && px="0"
            hyprctl eval "hl.monitor({ output = '$mon_primary', mode = '3840x2160@120', position = '${px}x0', scale = 1.5, sdrbrightness = $b_frac, sdrsaturation = $c_frac })" >/dev/null 2>&1 || true
            ;;
        left)
            [[ -z "$mon_left" ]] && return 0
            hyprctl eval "hl.monitor({ output = '$mon_left', mode = '2560x1440@144', position = '0x0', scale = 1, sdrbrightness = $b_frac, sdrsaturation = $c_frac })" >/dev/null 2>&1 || true
            ;;
        right)
            [[ -z "$mon_right" ]] && return 0
            local rx="5120"
            [[ -z "$mon_left" ]] && rx="2560"
            hyprctl eval "hl.monitor({ output = '$mon_right', mode = '1920x1080@144', position = '${rx}x${right_y}', scale = 1, transform = $right_transform, sdrbrightness = $b_frac, sdrsaturation = $c_frac })" >/dev/null 2>&1 || true
            ;;
    esac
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
                { role: "left",    name: $ml, label: "LG Izquierda",      brightness: $d.left.brightness,    contrast: $d.left.contrast },
                { role: "primary", name: $mp, label: "ASUS ROG 4K (Centro)", brightness: $d.primary.brightness, contrast: $d.primary.contrast },
                { role: "right",   name: $mr, label: "AOC Derecha",       brightness: $d.right.brightness,   contrast: $d.right.contrast }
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
    set)
        role="${2:-primary}"
        b="$(clamp "${3:-100}" 20 100)"
        c="$(clamp "${4:-100}" 50 130)"
        if [[ "$role" == "primary" || "$role" == "left" || "$role" == "right" ]]; then
            tmp="$(mktemp)"
            jq --arg r "$role" --argjson b "$b" --argjson c "$c" \
                '.[$r] = {brightness: $b, contrast: $c}' "$STORE" > "$tmp"
            mv "$tmp" "$STORE"
            apply_role "$role"
        fi
        emit_status
        ;;
    up|down)
        delta=5
        [[ "$action" == "down" ]] && delta=-5
        lb="$(clamp $(( $(jq -r '.left.brightness' "$STORE") + delta )) 20 100)"
        rb="$(clamp $(( $(jq -r '.right.brightness' "$STORE") + delta )) 20 100)"
        tmp="$(mktemp)"
        jq --argjson lb "$lb" --argjson rb "$rb" \
            '.left.brightness = $lb | .right.brightness = $rb' "$STORE" > "$tmp"
        mv "$tmp" "$STORE"
        apply_role left
        apply_role right
        emit_status
        ;;
    reset)
        cat > "$STORE" <<'EOF'
{
  "primary": { "brightness": 100, "contrast": 100 },
  "left":    { "brightness": 100, "contrast": 100 },
  "right":   { "brightness": 100, "contrast": 100 }
}
EOF
        apply_role primary
        apply_role left
        apply_role right
        emit_status
        ;;
    apply-all)
        apply_role primary
        apply_role left
        apply_role right
        emit_status
        ;;
    *)
        emit_status
        ;;
esac
