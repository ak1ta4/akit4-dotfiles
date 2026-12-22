#!/usr/bin/env bash
# =============================================================================
# Clanker IA — Local AI (Tintero) systemd --user Controller & Status (JSON)
# =============================================================================
# Usage:
#   clanker-tintero.sh status
#   clanker-tintero.sh start
#   clanker-tintero.sh stop
#   clanker-tintero.sh toggle
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd -P "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

load_local_conf

action="${1:-status}"
arg="${2:-}"
service="${TINTERO_SERVICE:-tintero.service}"
model_dir="/mnt/ai/Qwen4-35B-A3B-Cyber"
q4_path="$model_dir/Qwen4-35B-A3B-Cyber-Q4_K_M.gguf"
iq3_path="$model_dir/Qwen4-35B-A3B-Cyber-GSQ-RCO-IQ3_XXS-00001-of-00002.gguf"

# Allow switching active GGUF quantization profile (q4 | iq3)
if [[ "$action" == "model" ]]; then
    new_path=""
    case "$arg" in
        q4)  new_path="$q4_path" ;;
        iq3) new_path="$iq3_path" ;;
    esac
    if [[ -n "$new_path" && -f "$CACHY_LOCAL_CONF" ]]; then
        if grep -q '^TINTERO_MODEL_PATH=' "$CACHY_LOCAL_CONF"; then
            sed -i "s|^TINTERO_MODEL_PATH=.*|TINTERO_MODEL_PATH=\"$new_path\"|" "$CACHY_LOCAL_CONF"
        else
            printf '\nTINTERO_MODEL_PATH="%s"\n' "$new_path" >> "$CACHY_LOCAL_CONF"
        fi
        TINTERO_MODEL_PATH="$new_path"
        if command -v systemctl >/dev/null 2>&1 && systemctl --user is-active --quiet "$service" 2>/dev/null; then
            systemctl --user restart "$service" >/dev/null 2>&1 || true
        fi
    fi
    action="status"
fi

model_path="${TINTERO_MODEL_PATH:-}"
model_name="Not configured"
model_exists="false"
model_profile="q4"

if [[ -n "$model_path" ]]; then
    model_name="$(basename "$model_path")"
    [[ -e "$model_path" ]] && model_exists="true"
    [[ "$model_name" == *IQ3* ]] && model_profile="iq3"
fi

unit_exists="false"
state="uninstalled"
active="false"

if command -v systemctl >/dev/null 2>&1; then
    load_state="$(systemctl --user show -p LoadState --value "$service" 2>/dev/null || echo "not-found")"
    if [[ "$load_state" == "loaded" ]]; then
        unit_exists="true"
        state="$(systemctl --user is-active "$service" 2>/dev/null || true)"
        [[ -z "$state" ]] && state="inactive"
    fi
fi

if [[ "$unit_exists" == "true" ]]; then
    case "$action" in
        start)
            systemctl --user start "$service" >/dev/null 2>&1 || true
            state="$(systemctl --user is-active "$service" 2>/dev/null || echo "failed")"
            ;;
        stop)
            systemctl --user stop "$service" >/dev/null 2>&1 || true
            state="$(systemctl --user is-active "$service" 2>/dev/null || echo "inactive")"
            ;;
        toggle)
            if [[ "$state" == "active" ]]; then
                systemctl --user stop "$service" >/dev/null 2>&1 || true
            else
                systemctl --user start "$service" >/dev/null 2>&1 || true
            fi
            state="$(systemctl --user is-active "$service" 2>/dev/null || echo "inactive")"
            ;;
        status)
            ;;
    esac
fi

[[ "$state" == "active" ]] && active="true"

# Read live generation & prefill tok/s passively from llama-server /metrics (when active)
gen_tps="0.0"
prompt_tps="0.0"
busy="false"
port="${TINTERO_PORT:-8080}"

if [[ "$active" == "true" ]] && command -v curl >/dev/null 2>&1; then
    metrics="$(curl -fsS --max-time 0.6 "http://127.0.0.1:${port}/metrics" 2>/dev/null || true)"
    if [[ -n "$metrics" ]]; then
        gen_tps="$(awk '/^llamacpp:predicted_tokens_seconds / { printf "%.1f", $2; exit }' <<< "$metrics")"
        prompt_tps="$(awk '/^llamacpp:prompt_tokens_seconds / { printf "%.1f", $2; exit }' <<< "$metrics")"
        req_proc="$(awk '/^llamacpp:requests_processing / { printf "%d", $2; exit }' <<< "$metrics")"
        [[ -z "$gen_tps" ]] && gen_tps="0.0"
        [[ -z "$prompt_tps" ]] && prompt_tps="0.0"
        (( ${req_proc:-0} > 0 )) && busy="true"
    fi
fi

if command -v jq >/dev/null 2>&1; then
    jq -nc \
        --argjson installed "$unit_exists" \
        --argjson active "$active" \
        --arg state "$state" \
        --arg service "$service" \
        --arg model "$model_name" \
        --arg profile "$model_profile" \
        --argjson model_exists "$model_exists" \
        --arg port "$port" \
        --arg gen_tps "$gen_tps" \
        --arg prompt_tps "$prompt_tps" \
        --argjson busy "$busy" \
        '{installed:$installed, active:$active, state:$state, service:$service, model:$model, profile:$profile, model_exists:$model_exists, port:$port, gen_tps:$gen_tps, prompt_tps:$prompt_tps, busy:$busy}'
else
    printf '{"installed":%s,"active":%s,"state":"%s","service":"%s","model":"%s","profile":"%s","model_exists":%s,"port":"%s","gen_tps":"%s","prompt_tps":"%s","busy":%s}\n' \
        "$unit_exists" "$active" "$state" "$service" "$model_name" "$model_profile" "$model_exists" "$port" "$gen_tps" "$prompt_tps" "$busy"
fi
