#!/usr/bin/env bash
# =============================================================================
# Clanker IA — Safe NVIDIA GPU Telemetry Helper (JSON)
# =============================================================================
# Outputs compact single-line JSON for Quickshell. Never fails if nvidia-smi
# is missing or GPU is unavailable.
# =============================================================================

set -euo pipefail

emit_offline() {
    local reason="${1:-nvidia-smi unavailable}"
    printf '{"available":false,"name":"GPU N/A","vram_used_mb":0,"vram_total_mb":0,"vram_pct":0,"util_pct":0,"temp_c":0,"power_w":0,"reason":"%s"}\n' "$reason"
}

if ! command -v nvidia-smi >/dev/null 2>&1; then
    emit_offline "nvidia-smi not found"
    exit 0
fi

raw="$(nvidia-smi --query-gpu=name,memory.used,memory.total,utilization.gpu,temperature.gpu,power.draw --format=csv,noheader,nounits 2>/dev/null | head -n 1 || true)"

if [[ -z "$raw" ]]; then
    emit_offline "no gpu response"
    exit 0
fi

IFS=',' read -r gpu_name mem_used mem_total gpu_util gpu_temp gpu_power <<< "$raw"

trim() {
    local s="$1"
    s="${s#"${s%%[![:space:]]*}"}"
    s="${s%"${s##*[![:space:]]}"}"
    echo "$s"
}

gpu_name="$(trim "${gpu_name:-NVIDIA GPU}")"
gpu_name="${gpu_name#NVIDIA GeForce }"

to_int() {
    local v
    v="$(trim "${1:-0}")"
    v="${v%%.*}"
    [[ "$v" =~ ^[0-9]+$ ]] && echo "$v" || echo 0
}

mem_used="$(to_int "${mem_used:-0}")"
mem_total="$(to_int "${mem_total:-0}")"
gpu_util="$(to_int "${gpu_util:-0}")"
gpu_temp="$(to_int "${gpu_temp:-0}")"
gpu_power="$(to_int "${gpu_power:-0}")"

vram_pct=0
if (( mem_total > 0 )); then
    vram_pct=$(( (mem_used * 100) / mem_total ))
fi

if command -v jq >/dev/null 2>&1; then
    jq -nc \
        --arg name "$gpu_name" \
        --argjson used "$mem_used" \
        --argjson total "$mem_total" \
        --argjson vpct "$vram_pct" \
        --argjson util "$gpu_util" \
        --argjson temp "$gpu_temp" \
        --argjson power "$gpu_power" \
        '{available:true, name:$name, vram_used_mb:$used, vram_total_mb:$total, vram_pct:$vpct, util_pct:$util, temp_c:$temp, power_w:$power, reason:""}'
else
    printf '{"available":true,"name":"%s","vram_used_mb":%d,"vram_total_mb":%d,"vram_pct":%d,"util_pct":%d,"temp_c":%d,"power_w":%d,"reason":""}\n' \
        "$gpu_name" "$mem_used" "$mem_total" "$vram_pct" "$gpu_util" "$gpu_temp" "$gpu_power"
fi
