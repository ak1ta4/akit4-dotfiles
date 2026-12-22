#!/usr/bin/env bash
# =============================================================================
# Per-Monitor Hardware Brightness (DDC/CI via ddcutil) + Warm Filter Persistence
# =============================================================================
# Usage:
#   clanker-brightness.sh status
#   clanker-brightness.sh save '<json>' [role]
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd -P "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

ensure_runtime_dirs

STORE="$CACHY_CACHE_DIR/display-settings.json"
ROLES_FILE="$CACHY_CACHE_DIR/monitor-roles.json"
DDC_CACHE="$CACHY_CACHE_DIR/ddc-map.txt"
DDC_LOCK="$CACHY_CACHE_DIR/ddc.lock"

if ! command -v jq >/dev/null 2>&1; then
    printf '{"hardware":false,"sec_pct":45,"monitors":[]}\n'
    exit 0
fi

has_ddc() {
    command -v ddcutil >/dev/null 2>&1 && ls /dev/i2c-* >/dev/null 2>&1
}

ensure_ddc_map() {
    has_ddc || return 1
    if [[ ! -s "$DDC_CACHE" ]]; then
        ddcutil detect --brief 2>/dev/null | awk '
            /^Display [0-9]+/ { disp=$2 }
            /DRM connector:/  {
                sub(/.*card[0-9]+-/, "", $0);
                gsub(/[[:space:]]/, "", $0);
                if (disp != "") print disp " " $0;
            }
        ' > "$DDC_CACHE" || true
    fi
    [[ -s "$DDC_CACHE" ]]
}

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

apply_ddc_hardware() {
    local payload="$1"
    local only_role="${2:-all}"
    ensure_ddc_map || return 0

    local mon_primary="DP-1" mon_left="DP-2" mon_right="DP-3"
    if [[ -f "$ROLES_FILE" ]]; then
        mon_primary="$(jq -r '.primary // "DP-1"' "$ROLES_FILE")"
        mon_left="$(jq -r '.left // "DP-2"' "$ROLES_FILE")"
        mon_right="$(jq -r '.right // "DP-3"' "$ROLES_FILE")"
    fi

    local bp bl br
    bp="$(echo "$payload" | jq -r '.primary.brightness // 100')"
    bl="$(echo "$payload" | jq -r '.left.brightness // 45')"
    br="$(echo "$payload" | jq -r '.right.brightness // 45')"

    # Serialize I2C DDC/CI writes with flock so concurrent drags never collide
    (
        flock -x 200
        while read -r dnum conn; do
            [[ -z "$dnum" || -z "$conn" ]] && continue
            if [[ "$conn" == "$mon_primary" && ( "$only_role" == "all" || "$only_role" == "primary" ) ]]; then
                ddcutil --display "$dnum" --noverify setvcp 10 "$bp" >/dev/null 2>&1 || true
            elif [[ "$conn" == "$mon_left" && ( "$only_role" == "all" || "$only_role" == "left" ) ]]; then
                ddcutil --display "$dnum" --noverify setvcp 10 "$bl" >/dev/null 2>&1 || true
            elif [[ "$conn" == "$mon_right" && ( "$only_role" == "all" || "$only_role" == "right" ) ]]; then
                ddcutil --display "$dnum" --noverify setvcp 10 "$br" >/dev/null 2>&1 || true
            fi
        done < "$DDC_CACHE"
    ) 200>"$DDC_LOCK" >/dev/null 2>&1 &
}

emit_status() {
    local mon_primary="DP-1" mon_left="DP-2" mon_right="DP-3"
    if [[ -f "$ROLES_FILE" ]]; then
        mon_primary="$(jq -r '.primary // "DP-1"' "$ROLES_FILE")"
        mon_left="$(jq -r '.left // "DP-2"' "$ROLES_FILE")"
        mon_right="$(jq -r '.right // "DP-3"' "$ROLES_FILE")"
    fi
    local hw="false"
    ensure_ddc_map && hw="true"

    jq -nc \
        --argjson hw "$hw" \
        --slurpfile s "$STORE" \
        --arg mp "$mon_primary" \
        --arg ml "$mon_left" \
        --arg mr "$mon_right" '
        ($s[0]) as $d |
        {
            hardware: $hw,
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
        only_role="${3:-all}"
        if [[ -n "$payload" ]] && echo "$payload" | jq -e '.primary and .left and .right' >/dev/null 2>&1; then
            tmp="$(mktemp)"
            echo "$payload" | jq '.' > "$tmp"
            mv "$tmp" "$STORE"
            apply_ddc_hardware "$payload" "$only_role"
        fi
        emit_status
        ;;
    *)
        emit_status
        ;;
esac
