#!/usr/bin/env bash
# =============================================================================
# Cycle PipeWire Default Audio Output Sink via wpctl
# =============================================================================

set -euo pipefail

if ! command -v wpctl >/dev/null 2>&1; then
    exit 1
fi

# Parse Sink IDs and Names from `wpctl status` under Audio -> Sinks
mapfile -t sink_lines < <(
    wpctl status | awk '
        /^Audio$/ { in_audio=1; next }
        /^Video$|^Settings$/ { in_audio=0; in_sinks=0 }
        in_audio && /Sinks:/ { in_sinks=1; next }
        in_sinks && /Sources:|Filters:|Streams:|^[[:space:]]*$/ {
            if ($0 ~ /Sources:|Filters:|Streams:/) in_sinks=0
            next
        }
        in_sinks && /[0-9]+\./ {
            print
        }
    '
)

if (( ${#sink_lines[@]} < 2 )); then
    exit 0
fi

ids=()
names=()
current_idx=0

for i in "${!sink_lines[@]}"; do
    line="${sink_lines[$i]}"
    is_default=0
    [[ "$line" == *"*"* ]] && is_default=1

    # Extract numeric sink ID and clean human label
    clean="${line#*│}"
    clean="${clean#\*}"
    clean="${clean#"${clean%%[![:space:]]*}"}"
    id="${clean%%.*}"
    name="${clean#*. }"
    name="${name%% \[vol:*}"

    ids+=("$id")
    names+=("$name")
    if (( is_default == 1 )); then
        current_idx="$i"
    fi
done

next_idx=$(( (current_idx + 1) % ${#ids[@]} ))
next_id="${ids[$next_idx]}"
next_name="${names[$next_idx]}"

wpctl set-default "$next_id"

if command -v notify-send >/dev/null 2>&1 && [[ -n "${WAYLAND_DISPLAY:-}" ]]; then
    notify-send -a "Audio" -t 2200 "Salida de audio" "$next_name" || true
fi
