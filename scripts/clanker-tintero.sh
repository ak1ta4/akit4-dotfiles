#!/usr/bin/env bash
# =============================================================================
# Local AI (llama.cpp / Tintero) systemd --user Controller & Live Telemetry (JSON)
# Parses cumulative Prometheus counters from llama.cpp b13633+ (/metrics)
# to compute instantaneous & average Gen tok/s, Prefill tok/s, MTP accept %,
# and a rolling 24-sample history for the live QML sparkline graph.
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd -P "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

ensure_runtime_dirs
load_local_conf

action="${1:-status}"
arg="${2:-}"
service="${TINTERO_SERVICE:-tintero.service}"
model_dir="/mnt/ai/Qwen4-35B-A3B-Cyber"
q4_path="$model_dir/Qwen4-35B-A3B-Cyber-Q4_K_M.gguf"
iq3_path="$model_dir/Qwen4-35B-A3B-Cyber-GSQ-RCO-IQ3_XXS-00001-of-00002.gguf"
METRICS_STATE="$CACHY_CACHE_DIR/tintero-metrics.json"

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
        rm -f "$METRICS_STATE"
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
            rm -f "$METRICS_STATE"
            systemctl --user start "$service" >/dev/null 2>&1 || true
            state="$(systemctl --user is-active "$service" 2>/dev/null || echo "failed")"
            ;;
        stop)
            rm -f "$METRICS_STATE"
            systemctl --user stop "$service" >/dev/null 2>&1 || true
            state="$(systemctl --user is-active "$service" 2>/dev/null || echo "inactive")"
            ;;
        toggle)
            rm -f "$METRICS_STATE"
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

port="${TINTERO_PORT:-8085}"
gen_tps="0.0"
prompt_tps="0.0"
mtp_pct=0
busy="false"
gen_hist="[]"
prefill_hist="[]"

if [[ "$active" == "true" ]] && command -v curl >/dev/null 2>&1 && command -v jq >/dev/null 2>&1; then
    metrics="$(curl -fsS --max-time 0.7 "http://127.0.0.1:${port}/metrics" 2>/dev/null || true)"
    if [[ -n "$metrics" ]] && echo "$metrics" | jq -e '.live and .requests' >/dev/null 2>&1; then
        # Native GodGMN/tintero JSON /metrics (live streaming + per-request history)
        read -r gen_tps prompt_tps mtp_pct busy < <(
            echo "$metrics" | jq -r '
                (.requests // []) as $reqs
                | (if ($reqs | length) > 0 then $reqs[-1] else {} end) as $last
                | (.live.tok_s // .live.tok_s_mean // $last.decode_tok_s // 0) as $g
                | (.live.prefill_tok_s_mean // $last.prefill_tok_s // 0) as $p
                | ([$reqs[] | .drafts_offered // 0] | add // 0) as $doff
                | ([$reqs[] | .drafts_accepted // 0] | add // 0) as $dacc
                | (if $doff > 0 then (($dacc / $doff) * 100 | round) else 0 end) as $mtp
                | (if ((.live.active // 0) > 0 or (.live.state // "idle") != "idle") then "true" else "false" end) as $b
                | "\(($g * 10 | round) / 10) \(($p * 10 | round) / 10) \($mtp) \($b)"
            '
        )
        gen_hist="$(echo "$metrics" | jq -c '
            ([(.requests // [])[-24:][] | (.decode_tok_s // 0)] + (if (.live.tok_s // 0) > 0 then [.live.tok_s] else [] end))
            | if length > 24 then .[-24:] else . end
        ')"
        prefill_hist="$(echo "$metrics" | jq -c '
            ([(.requests // [])[-24:][] | (.prefill_tok_s // 0)] + (if (.live.prefill_tok_s_mean // 0) > 0 then [.live.prefill_tok_s_mean] else [] end))
            | if length > 24 then .[-24:] else . end
        ')"
    elif [[ -n "$metrics" ]]; then
        read -r pr_tok pr_sec gen_tok gen_sec draft_tok acc_tok req_proc < <(
            awk '
                /^llamacpp:prompt_tokens_total /            { pr_t=$2 }
                /^llamacpp:prompt_seconds_total /           { pr_s=$2 }
                /^llamacpp:tokens_predicted_total /         { ge_t=$2 }
                /^llamacpp:tokens_predicted_seconds_total / { ge_s=$2 }
                /^llamacpp:spec_decode_num_draft_tokens_total /    { dr_t=$2 }
                /^llamacpp:spec_decode_num_accepted_tokens_total / { ac_t=$2 }
                /^llamacpp:requests_processing /            { rq=$2 }
                END {
                    printf "%.0f %.6f %.0f %.6f %.0f %.0f %.0f\n",
                        pr_t+0, pr_s+0, ge_t+0, ge_s+0, dr_t+0, ac_t+0, rq+0
                }
            ' <<< "$metrics"
        )

        # Fallback: also check /slots for active processing
        if (( req_proc == 0 )); then
            slots_busy="$(curl -fsS --max-time 0.4 "http://127.0.0.1:${port}/slots" 2>/dev/null | jq -r '[.[] | select(.is_processing == true)] | length' 2>/dev/null || echo 0)"
            (( ${slots_busy:-0} > 0 )) && req_proc=1
        fi
        (( req_proc > 0 )) && busy="true"

        if (( draft_tok > 0 )); then
            mtp_pct="$(awk -v a="$acc_tok" -v d="$draft_tok" 'BEGIN { printf "%d", (a / d) * 100 + 0.5 }')"
        fi

        # Read previous counter snapshot to compute instantaneous delta tok/s
        prev_pr_t=0 prev_pr_s=0 prev_ge_t=0 prev_ge_s=0
        last_gen="0.0" last_pr="0.0"
        if [[ -f "$METRICS_STATE" ]] && jq -e '.gen_hist' "$METRICS_STATE" >/dev/null 2>&1; then
            read -r prev_pr_t prev_pr_s prev_ge_t prev_ge_s last_gen last_pr < <(
                jq -r '"\(.pr_t // 0) \(.pr_s // 0) \(.ge_t // 0) \(.ge_s // 0) \(.last_gen // 0) \(.last_pr // 0)"' "$METRICS_STATE"
            )
            gen_hist="$(jq -c '.gen_hist // []' "$METRICS_STATE")"
            prefill_hist="$(jq -c '.prefill_hist // []' "$METRICS_STATE")"
        fi

        # Handle server restart (counters reset to smaller values)
        if awk -v a="$gen_tok" -v b="$prev_ge_t" 'BEGIN { exit !(a < b) }'; then
            prev_pr_t=0; prev_pr_s=0; prev_ge_t=0; prev_ge_s=0
            gen_hist="[]"; prefill_hist="[]"
        fi

        # Compute instantaneous delta or fallback to last burst / cumulative session average
        gen_delta_tps="$(awk -v t1="$gen_tok" -v t0="$prev_ge_t" -v s1="$gen_sec" -v s0="$prev_ge_s" '
            BEGIN {
                dt = t1 - t0; ds = s1 - s0;
                if (dt > 0 && ds > 0.005) printf "%.1f", dt / ds;
                else print "-1";
            }
        ')"
        pr_delta_tps="$(awk -v t1="$pr_tok" -v t0="$prev_pr_t" -v s1="$pr_sec" -v s0="$prev_pr_s" '
            BEGIN {
                dt = t1 - t0; ds = s1 - s0;
                if (dt > 0 && ds > 0.005) printf "%.1f", dt / ds;
                else print "-1";
            }
        ')"

        if [[ "$gen_delta_tps" != "-1" ]]; then
            gen_tps="$gen_delta_tps"
        elif awk -v lg="$last_gen" 'BEGIN { exit !(lg > 0) }'; then
            gen_tps="$(awk -v lg="$last_gen" 'BEGIN { printf "%.1f", lg }')"
        elif awk -v t="$gen_tok" -v s="$gen_sec" 'BEGIN { exit !(t > 0 && s > 0) }'; then
            gen_tps="$(awk -v t="$gen_tok" -v s="$gen_sec" 'BEGIN { printf "%.1f", t / s }')"
        fi

        if [[ "$pr_delta_tps" != "-1" ]]; then
            prompt_tps="$pr_delta_tps"
        elif awk -v lp="$last_pr" 'BEGIN { exit !(lp > 0) }'; then
            prompt_tps="$(awk -v lp="$last_pr" 'BEGIN { printf "%.1f", lp }')"
        elif awk -v t="$pr_tok" -v s="$pr_sec" 'BEGIN { exit !(t > 0 && s > 0) }'; then
            prompt_tps="$(awk -v t="$pr_tok" -v s="$pr_sec" 'BEGIN { printf "%.1f", t / s }')"
        fi

        # Append to 24-point sparkline history (when active sample > 0 or initial seed)
        if [[ "$gen_delta_tps" != "-1" ]] || [[ "$gen_hist" == "[]" && "$gen_tps" != "0.0" ]]; then
            gen_hist="$(jq -c --argjson v "$gen_tps" '(. + [$v]) | if length > 24 then .[-24:] else . end' <<< "$gen_hist")"
        fi
        if [[ "$pr_delta_tps" != "-1" ]] || [[ "$prefill_hist" == "[]" && "$prompt_tps" != "0.0" ]]; then
            prefill_hist="$(jq -c --argjson v "$prompt_tps" '(. + [$v]) | if length > 24 then .[-24:] else . end' <<< "$prefill_hist")"
        fi

        tmp="$(mktemp)"
        jq -nc \
            --argjson pr_t "$pr_tok" \
            --argjson pr_s "$pr_sec" \
            --argjson ge_t "$gen_tok" \
            --argjson ge_s "$gen_sec" \
            --argjson last_gen "$gen_tps" \
            --argjson last_pr "$prompt_tps" \
            --argjson gen_hist "$gen_hist" \
            --argjson prefill_hist "$prefill_hist" \
            '{pr_t:$pr_t, pr_s:$pr_s, ge_t:$ge_t, ge_s:$ge_s, last_gen:$last_gen, last_pr:$last_pr, gen_hist:$gen_hist, prefill_hist:$prefill_hist}' > "$tmp"
        mv "$tmp" "$METRICS_STATE"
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
        --argjson mtp_pct "$mtp_pct" \
        --argjson busy "$busy" \
        --argjson gen_hist "$gen_hist" \
        --argjson prefill_hist "$prefill_hist" \
        '{installed:$installed, active:$active, state:$state, service:$service, model:$model, profile:$profile, model_exists:$model_exists, port:$port, gen_tps:$gen_tps, prompt_tps:$prompt_tps, mtp_pct:$mtp_pct, busy:$busy, gen_hist:$gen_hist, prefill_hist:$prefill_hist}'
else
    printf '{"installed":%s,"active":%s,"state":"%s","service":"%s","model":"%s","profile":"%s","model_exists":%s,"port":"%s","gen_tps":"%s","prompt_tps":"%s","mtp_pct":%d,"busy":%s,"gen_hist":[],"prefill_hist":[]}\n' \
        "$unit_exists" "$active" "$state" "$service" "$model_name" "$model_profile" "$model_exists" "$port" "$gen_tps" "$prompt_tps" "$mtp_pct" "$busy"
fi
