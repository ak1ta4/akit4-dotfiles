#!/usr/bin/env bash
# =============================================================================
# Local-Only Window Move / Swap (stays strictly inside the current monitor)
# Usage: window-move-local.sh left|right|up|down
# =============================================================================

set -euo pipefail

dir="${1:-}"
case "$dir" in
    left|right|up|down) ;;
    *) exit 1 ;;
esac

command -v hyprctl >/dev/null 2>&1 || exit 0
command -v jq >/dev/null 2>&1 || exit 0

active_json="$(hyprctl activewindow -j 2>/dev/null || true)"
[[ -z "$active_json" || "$active_json" == "{}" || "$active_json" == "null" ]] && exit 0

clients_json="$(hyprctl clients -j 2>/dev/null || true)"
[[ -z "$clients_json" ]] && exit 0

action="$(
    jq -rn --arg dir "$dir" --argjson active "$active_json" --argjson clients "$clients_json" '
        ($active.address // "") as $addr |
        ($active.workspace.name // "") as $ws |
        ($active.floating // false) as $flt |
        if ($flt or $ws == "") then
            "move"
        else
            ($active.at[0] + ($active.size[0] / 2)) as $cx |
            ($active.at[1] + ($active.size[1] / 2)) as $cy |
            [
                $clients[]
                | select(.address != $addr and (.workspace.name // "") == $ws and (.floating | not) and (.mapped // true))
            ] as $peers |
            if ($peers | length) == 0 then
                "move"
            else
                ($peers | any(
                    (.at[0] + (.size[0] / 2)) as $px |
                    (.at[1] + (.size[1] / 2)) as $py |
                    if $dir == "left" then ($px < $cx - 10)
                    elif $dir == "right" then ($px > $cx + 10)
                    elif $dir == "up" then ($py < $cy - 10)
                    else ($py > $cy + 10)
                    end
                )) as $has_dir |
                if $has_dir then
                    "swap"
                else
                    # No neighbor in requested direction: if peers exist on the perpendicular axis
                    # (e.g. stacked top/bottom when pressing left/right), flip the split FIRST
                    # before allowing the window to cross to the adjacent monitor.
                    ($peers | any(
                        (.at[0] + (.size[0] / 2)) as $px |
                        (.at[1] + (.size[1] / 2)) as $py |
                        if ($dir == "left" or $dir == "right") then (($py - $cy | fabs) > 10)
                        else (($px - $cx | fabs) > 10)
                        end
                    )) as $has_ortho |
                    if $has_ortho then "togglesplit" else "move" end
                end
            end
        end
    '
)"

case "$action" in
    swap)
        hyprctl eval "hl.dispatch(hl.dsp.window.swap({ direction = \"$dir\" }))" >/dev/null 2>&1 || true
        ;;
    togglesplit)
        hyprctl eval 'hl.dispatch(hl.dsp.layout("togglesplit"))' >/dev/null 2>&1 || true
        ;;
    move)
        hyprctl eval "hl.dispatch(hl.dsp.window.move({ direction = \"$dir\" }))" >/dev/null 2>&1 || true
        ;;
    *)
        ;;
esac
