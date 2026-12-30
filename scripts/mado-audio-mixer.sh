#!/usr/bin/env bash
# =============================================================================
# Mado PipeWire Audio Mixer & Output Selector Helper (pactl JSON)
# =============================================================================
# Usage:
#   mado-audio-mixer.sh status
#   mado-audio-mixer.sh set-sink <sink_name>
#   mado-audio-mixer.sh set-master <0-100>
#   mado-audio-mixer.sh set-app <sink_input_id> <0-100>
#   mado-audio-mixer.sh mute-app <sink_input_id>
# =============================================================================

set -euo pipefail

action="${1:-status}"

case "$action" in
    set-sink)
        [[ -n "${2:-}" ]] && pactl set-default-sink "$2" >/dev/null 2>&1 || true
        ;;
    set-master)
        [[ -n "${2:-}" ]] && pactl set-sink-volume @DEFAULT_SINK@ "${2}%" >/dev/null 2>&1 || true
        ;;
    set-app)
        [[ -n "${2:-}" && -n "${3:-}" ]] && pactl set-sink-input-volume "$2" "${3}%" >/dev/null 2>&1 || true
        ;;
    mute-app)
        [[ -n "${2:-}" ]] && pactl set-sink-input-mute "$2" toggle >/dev/null 2>&1 || true
        ;;
    status) ;;
esac

python3 - <<'PY'
import json, subprocess

def run_json(cmd):
    try:
        out = subprocess.check_output(cmd, stderr=subprocess.DEVNULL, text=True, timeout=2)
        return json.loads(out)
    except Exception:
        return []

default_sink = ""
try:
    default_sink = subprocess.check_output(["pactl", "get-default-sink"], stderr=subprocess.DEVNULL, text=True, timeout=1.5).strip()
except Exception:
    pass

sinks_raw = run_json(["pactl", "-f", "json", "list", "sinks"])
sinks = []
master_vol = 0
master_muted = False
master_desc = "Audio"

for s in sinks_raw:
    name = s.get("name", "")
    desc = s.get("description") or (s.get("properties") or {}).get("node.description") or name
    is_def = (name == default_sink)
    vol_map = s.get("volume") or {}
    pct = 0
    for ch in vol_map.values():
        vp = str(ch.get("value_percent", "0%")).rstrip("%")
        try:
            pct = int(vp)
            break
        except Exception:
            pass
    muted = bool(s.get("mute", False))
    if is_def:
        master_vol = pct
        master_muted = muted
        master_desc = desc
    sinks.append({
        "name": name,
        "desc": desc[:32],
        "active": is_def,
        "volume": pct,
        "muted": muted,
    })

inputs_raw = run_json(["pactl", "-f", "json", "list", "sink-inputs"])
apps = []
for inp in inputs_raw:
    props = inp.get("properties") or {}
    app_name = props.get("application.name") or props.get("media.name") or "App"
    if app_name.lower() in ("speech-dispatcher-dummy",):
        continue
    vol_map = inp.get("volume") or {}
    pct = 100
    for ch in vol_map.values():
        vp = str(ch.get("value_percent", "100%")).rstrip("%")
        try:
            pct = min(150, int(vp))
            break
        except Exception:
            pass
    apps.append({
        "id": int(inp.get("index", 0)),
        "name": app_name[:28],
        "volume": pct,
        "muted": bool(inp.get("mute", False)),
    })

print(json.dumps({
    "default_sink": default_sink,
    "master_desc": master_desc[:36],
    "master_vol": master_vol,
    "master_muted": master_muted,
    "sinks": sinks,
    "apps": apps,
}, ensure_ascii=False))
PY
