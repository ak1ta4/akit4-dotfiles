#!/usr/bin/env bash
# =============================================================================
# Clanker IA — Optional Homelab Snapshot Reader (SSH + 60s Cache)
# =============================================================================
# Parameterized entirely via ~/.config/cachyos-dotfiles/local.conf.
# Returns clean JSON even when unconfigured or offline.
# Usage:
#   clanker-homelab.sh           Read snapshot (respects HOMELAB_CACHE_TTL)
#   clanker-homelab.sh --force   Bypass cache and refresh via SSH
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd -P "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

ensure_runtime_dirs
load_local_conf

CACHE_FILE="$CACHY_CACHE_DIR/homelab-snapshot.json"
TTL="${HOMELAB_CACHE_TTL:-60}"
TIMEOUT="${HOMELAB_SSH_TIMEOUT:-4}"
FORCE=0
[[ "${1:-}" == "--force" ]] && FORCE=1

emit_json() {
    local configured="$1"
    local online="$2"
    local status="$3"
    local summary="$4"
    local updated="$5"

    if command -v jq >/dev/null 2>&1; then
        jq -nc \
            --argjson configured "$configured" \
            --argjson online "$online" \
            --arg status "$status" \
            --arg summary "$summary" \
            --arg updated "$updated" \
            '{configured:$configured, online:$online, status:$status, summary:$summary, updated:$updated}'
    else
        printf '{"configured":%s,"online":%s,"status":"%s","summary":"%s","updated":"%s"}\n' \
            "$configured" "$online" "$status" "$summary" "$updated"
    fi
}

if [[ -z "${HOMELAB_SSH_TARGET:-}" || -z "${HOMELAB_SNAPSHOT_CMD:-}" ]]; then
    emit_json false false "Not configured" "Set HOMELAB_SSH_TARGET in local.conf" ""
    exit 0
fi

# Serve fresh cache if within TTL
if (( FORCE == 0 )) && [[ -f "$CACHE_FILE" ]]; then
    now="$(date +%s)"
    mtime="$(stat -c %Y "$CACHE_FILE" 2>/dev/null || echo 0)"
    if (( now - mtime < TTL )); then
        cat "$CACHE_FILE"
        exit 0
    fi
fi

if ! command -v ssh >/dev/null 2>&1; then
    out="$(emit_json true false "SSH missing" "Install openssh to query homelab" "$(date +%H:%M)")"
    printf '%s\n' "$out" | tee "$CACHE_FILE"
    exit 0
fi

# Non-interactive SSH call with strict timeout (never hangs panel)
raw="$(ssh -o BatchMode=yes -o ConnectTimeout="$TIMEOUT" -o StrictHostKeyChecking=accept-new \
    "$HOMELAB_SSH_TARGET" "$HOMELAB_SNAPSHOT_CMD" 2>/dev/null | head -n 1 || true)"

now_hm="$(date +%H:%M)"

if [[ -z "$raw" ]]; then
    out="$(emit_json true false "Offline" "No response from remote snapshot" "$now_hm")"
else
    # If remote returned valid JSON with a summary field, extract cleanly; else display trimmed text
    summary="$raw"
    if command -v jq >/dev/null 2>&1 && echo "$raw" | jq -e . >/dev/null 2>&1; then
        summary="$(echo "$raw" | jq -r '.summary // .status // (to_entries | map("\(.key): \(.value)") | join(" · "))' | cut -c1-110)"
    else
        summary="$(printf '%s' "$raw" | tr '\r\n' ' ' | cut -c1-110)"
    fi
    out="$(emit_json true true "Online" "$summary" "$now_hm")"
fi

printf '%s\n' "$out" | tee "$CACHE_FILE"
