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
service="${TINTERO_SERVICE:-tintero.service}"
model_path="${TINTERO_MODEL_PATH:-}"
model_name="Not configured"
model_exists="false"

if [[ -n "$model_path" ]]; then
    model_name="$(basename "$model_path")"
    [[ -e "$model_path" ]] && model_exists="true"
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
        --argjson model_exists "$model_exists" \
        --arg port "$port" \
        --arg gen_tps "$gen_tps" \
        --arg prompt_tps "$prompt_tps" \
        --argjson busy "$busy" \
        '{installed:$installed, active:$active, state:$state, service:$service, model:$model, model_exists:$model_exists, port:$port, gen_tps:$gen_tps, prompt_tps:$prompt_tps, busy:$busy}'
else
    printf '{"installed":%s,"active":%s,"state":"%s","service":"%s","model":"%s","model_exists":%s,"port":"%s","gen_tps":"%s","prompt_tps":"%s","busy":%s}\n' \
        "$unit_exists" "$active" "$state" "$service" "$model_name" "$model_exists" "$port" "$gen_tps" "$prompt_tps" "$busy"
fi
