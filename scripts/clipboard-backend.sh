#!/usr/bin/env bash
# =============================================================================
# Fast Backend for Quickshell 240 Hz Clipboard Popup (cliphist + ffmpeg thumbs)
# Usage:
#   clipboard-backend.sh list
#   clipboard-backend.sh paste <id> <is_image:0|1> [mime]
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd -P "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

ensure_runtime_dirs
THUMB_DIR="$AKIT4_CACHE_DIR/cliphist-thumbs"
mkdir -p "$THUMB_DIR"

cmd="${1:-list}"

case "$cmd" in
    list)
        python3 - "$THUMB_DIR" <<'PY'
import json, pathlib, re, subprocess, sys

thumb_dir = pathlib.Path(sys.argv[1])
res = subprocess.run(["cliphist", "list"], capture_output=True, text=True, check=False)
lines = [ln for ln in res.stdout.splitlines() if "\t" in ln][:50]

img_re = re.compile(r"^\[\[\s*binary data\s+(.+?)\s+(png|jpe?g|webp|bmp|gif)\s+([0-9]+x[0-9]+)\s*\]\]$", re.I)
has_ffmpeg = subprocess.run(["sh", "-c", "command -v ffmpeg >/dev/null 2>&1"]).returncode == 0

active_ids = set()
items = []

for ln in lines:
    cid, preview = ln.split("\t", 1)
    cid = cid.strip()
    active_ids.add(cid)

    m = img_re.match(preview.strip())
    if m:
        size_str, ext, dims = m.group(1), m.group(2).lower(), m.group(3)
        mime = "image/jpeg" if ext in ("jpg", "jpeg") else f"image/{ext}"
        thumb = thumb_dir / f"{cid}.jpg"
        if not thumb.exists():
            dec = subprocess.run(["cliphist", "decode"], input=(ln + "\n").encode(), capture_output=True, check=False)
            if dec.returncode == 0 and dec.stdout:
                if has_ffmpeg:
                    conv = subprocess.run(
                        ["ffmpeg", "-y", "-v", "error", "-i", "pipe:0", "-vf", "scale=96:96:force_original_aspect_ratio=decrease", "-q:v", "4", "-frames:v", "1", str(thumb)],
                        input=dec.stdout, capture_output=True, check=False,
                    )
                    if conv.returncode != 0 or not thumb.exists():
                        thumb.write_bytes(dec.stdout)
                else:
                    thumb.write_bytes(dec.stdout)
        items.append({
            "id": cid,
            "isImage": True,
            "mime": mime,
            "label": f"Imagen  {dims}  ({size_str})",
            "thumb": ("file://" + str(thumb)) if thumb.exists() else "",
        })
    else:
        items.append({
            "id": cid,
            "isImage": False,
            "mime": "text/plain",
            "label": preview.replace("\x00", " ").strip(),
            "thumb": "",
        })

for f in thumb_dir.iterdir():
    if f.is_file() and f.stem not in active_ids:
        try:
            f.unlink()
        except OSError:
            pass

print(json.dumps(items, ensure_ascii=False))
PY
        ;;
    paste)
        cid="${2:-}"
        is_img="${3:-0}"
        mime="${4:-image/png}"
        [[ -z "$cid" ]] && exit 0

        tmp="$(mktemp)"
        trap 'rm -f "$tmp"' EXIT

        # 1. Decode from cliphist FIRST (before touching Wayland clipboard)
        cliphist decode "$cid" > "$tmp" 2>/dev/null || exit 1
        [[ ! -s "$tmp" ]] && exit 1

        # Convert non-PNG images (jpg/webp/bmp) to PNG so every Wayland/Electron app accepts Ctrl+V
        if [[ "$is_img" == "1" && "$mime" != "image/png" ]] && command -v ffmpeg >/dev/null 2>&1; then
            tmp_png="$(mktemp --suffix=.png)"
            if ffmpeg -y -v error -i "$tmp" -frames:v 1 "$tmp_png" 2>/dev/null && [[ -s "$tmp_png" ]]; then
                mv -f "$tmp_png" "$tmp"
                mime="image/png"
            else
                rm -f "$tmp_png"
            fi
        fi

        # 2. Let ClipboardPopup fully unmap and release HyprlandFocusGrab before wl-copy acquires the Wayland seat
        sleep 0.10
        if command -v hyprctl >/dev/null 2>&1; then
            addr="$(hyprctl activewindow -j 2>/dev/null | jq -r '.address // empty' || true)"
            if [[ -n "$addr" ]]; then
                hyprctl eval "hl.dispatch(hl.dsp.focus({ window = 'address:${addr}' }))" >/dev/null 2>&1 || true
                sleep 0.03
            fi
        fi

        # 3. Publish decoded content cleanly to Wayland clipboard (detached stdio so wl-copy never stalls)
        if [[ "$is_img" == "1" ]]; then
            wl-copy --type "$mime" < "$tmp" >/dev/null 2>&1
        else
            wl-copy < "$tmp" >/dev/null 2>&1
        fi

        # 4. Brief settle time for clipboard offer negotiation, then auto-paste (Ctrl+V)
        sleep 0.08
        if command -v hyprctl >/dev/null 2>&1; then
            hyprctl eval 'hl.dispatch(hl.dsp.send_shortcut({ mods = "CTRL", key = "v" }))' >/dev/null 2>&1 || true
        fi
        ;;
    *)
        exit 1
        ;;
esac
