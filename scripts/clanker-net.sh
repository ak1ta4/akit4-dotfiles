#!/usr/bin/env bash
# =============================================================================
# Lightweight Network Status Helper for Quickshell Top Bar (JSON)
# =============================================================================

set -euo pipefail

state="offline"
kind="none"
label="Offline"

if command -v nmcli >/dev/null 2>&1; then
    active="$(nmcli -t -f TYPE,STATE,CONNECTION dev status 2>/dev/null | awk -F: '$2=="connected" && $1!="loopback" {print $1 "|" $3; exit}' || true)"
    if [[ -n "$active" ]]; then
        state="online"
        dev_type="${active%%|*}"
        conn="${active#*|}"
        if [[ "$dev_type" == "ethernet" ]]; then
            kind="eth"
            label="ETH"
        elif [[ "$dev_type" == "wifi" ]]; then
            kind="wifi"
            label="$(printf '%s' "$conn" | cut -c1-14)"
        else
            kind="net"
            label="$(printf '%s' "$conn" | cut -c1-14)"
        fi
    fi
elif command -v ip >/dev/null 2>&1; then
    iface="$(ip route show default 2>/dev/null | awk '{print $5; exit}' || true)"
    if [[ -n "$iface" ]]; then
        state="online"
        kind="eth"
        label="$iface"
    fi
fi

if command -v jq >/dev/null 2>&1; then
    jq -nc --arg state "$state" --arg kind "$kind" --arg label "$label" \
        '{online:($state=="online"), kind:$kind, label:$label}'
else
    online="false"
    [[ "$state" == "online" ]] && online="true"
    printf '{"online":%s,"kind":"%s","label":"%s"}\n' "$online" "$kind" "$label"
fi
