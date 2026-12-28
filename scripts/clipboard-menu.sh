#!/usr/bin/env bash
# =============================================================================
# Windows Win+V Style Clipboard History Menu (cliphist + rofi + thumbnails + auto-paste)
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd -P "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

# Toggle off if rofi is already open
if pkill -x rofi 2>/dev/null; then
    exit 0
fi

if ! command -v cliphist >/dev/null 2>&1 || ! command -v rofi >/dev/null 2>&1; then
    command -v notify-send >/dev/null 2>&1 && notify-send "Portapapeles" "Falta cliphist o rofi" || true
    exit 1
fi

ensure_runtime_dirs

primary_mon="DP-1"
if [[ -f "$AKIT4_CACHE_DIR/primary-monitor" ]]; then
    m="$(tr -d '[:space:]' < "$AKIT4_CACHE_DIR/primary-monitor")"
    [[ -n "$m" ]] && primary_mon="$m"
fi

thumb_dir="$AKIT4_CACHE_DIR/cliphist-thumbs"
mkdir -p "$thumb_dir"

# Build Rofi menu with real image thumbnails (cached by cliphist ID) and parallel ID map
map_file="$(mktemp)"
menu_file="$(mktemp)"
trap 'rm -f "$map_file" "$menu_file"' EXIT

python3 - "$thumb_dir" "$map_file" "$menu_file" <<'PY'
import os, pathlib, re, subprocess, sys

thumb_dir = pathlib.Path(sys.argv[1])
map_path = pathlib.Path(sys.argv[2])
menu_path = pathlib.Path(sys.argv[3])

res = subprocess.run(["cliphist", "list"], capture_output=True, text=True, check=False)
lines = [ln for ln in res.stdout.splitlines() if "\t" in ln]
if not lines:
    raise SystemExit(0)

# Limit to latest 40 items for ultra-snappy 240 Hz scrolling
lines = lines[:40]
img_re = re.compile(r"^\[\[\s*binary data\s+(.+?)\s+(png|jpe?g|webp|bmp|gif)\s+([0-9]+x[0-9]+)\s*\]\]$", re.I)
has_ffmpeg = subprocess.run(["sh", "-c", "command -v ffmpeg >/dev/null 2>&1"]).returncode == 0

active_ids = set()
map_entries = []
menu_chunks = []

for ln in lines:
    cid, preview = ln.split("\t", 1)
    cid = cid.strip()
    active_ids.add(cid)
    map_entries.append(ln)

    m = img_re.match(preview.strip())
    if m:
        size_str, ext, dims = m.group(1), m.group(2).lower(), m.group(3)
        thumb = thumb_dir / f"{cid}.jpg"
        if not thumb.exists():
            dec = subprocess.run(["cliphist", "decode"], input=(ln + "\n").encode(), capture_output=True, check=False)
            if dec.returncode == 0 and dec.stdout:
                if has_ffmpeg:
                    conv = subprocess.run(
                        ["ffmpeg", "-y", "-v", "error", "-i", "pipe:0", "-vf", "scale=96:96:force_original_aspect_ratio=decrease", "-q:v", "4", "-frames:v", "1", str(thumb)],
                        input=dec.stdout,
                        capture_output=True,
                        check=False,
                    )
                    if conv.returncode != 0 or not thumb.exists():
                        thumb.write_bytes(dec.stdout)
                else:
                    thumb.write_bytes(dec.stdout)
        label = f"Imagen  {dims}  ({size_str})"
        if thumb.exists():
            menu_chunks.append(f"{label}\0icon\x1f{thumb}\n")
        else:
            menu_chunks.append(f"{label}\n")
    else:
        clean = preview.replace("\x00", " ").strip()
        menu_chunks.append(f"{clean}\n")

# Prune stale thumbnails no longer in recent cliphist entries
for f in thumb_dir.iterdir():
    if f.is_file() and f.stem not in active_ids:
        try:
            f.unlink()
        except OSError:
            pass

map_path.write_text("\n".join(map_entries) + "\n", encoding="utf-8")
menu_path.write_text("".join(menu_chunks), encoding="utf-8")
PY

if [[ ! -s "$menu_file" ]]; then
    command -v notify-send >/dev/null 2>&1 && notify-send -t 1800 "Portapapeles" "Historial vacío" || true
    exit 0
fi

idx="$(
    rofi -m "$primary_mon" \
        -dmenu -i -show-icons \
        -format i \
        -p "󰅌 Portapapeles" \
        -me-select-entry '' \
        -me-accept-entry MousePrimary \
        -theme-str '
            window { width: 620px; }
            listview { lines: 8; scrollbar: true; spacing: 4px; }
            scrollbar { width: 5px; border: 0; border-radius: 4px; handle-width: 5px; handle-color: @accent; background-color: @surface-alt; margin: 0 0 0 8px; }
            element { padding: 7px 10px; spacing: 10px; }
            element-icon { size: 48px; }
        ' \
        < "$menu_file" 2>/dev/null || true
)"

[[ -z "$idx" || ! "$idx" =~ ^[0-9]+$ ]] && exit 0

selected="$(sed -n "$((idx + 1))p" "$map_file")"
[[ -z "$selected" ]] && exit 0

# Copy decoded item (text or binary image) to Wayland clipboard
if [[ "$selected" == *$'\t'"[[ binary data "* ]]; then
    mime="image/png"
    [[ "$selected" == *" jpg "* || "$selected" == *" jpeg "* ]] && mime="image/jpeg"
    [[ "$selected" == *" webp "* ]] && mime="image/webp"
    [[ "$selected" == *" gif "* ]] && mime="image/gif"
    printf '%s\n' "$selected" | cliphist decode | wl-copy --type "$mime"
else
    printf '%s\n' "$selected" | cliphist decode | wl-copy
fi

# Give Hyprland a moment to restore focus to the previous window, then auto-paste (Ctrl+V)
sleep 0.08
if command -v hyprctl >/dev/null 2>&1; then
    hyprctl eval 'hl.dispatch(hl.dsp.send_shortcut({ mods = "CTRL", key = "v" }))' >/dev/null 2>&1 || true
fi
