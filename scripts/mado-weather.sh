#!/usr/bin/env bash
# =============================================================================
# Mado Weather Helper for Quickshell (Open-Meteo + 20-min cache, zero API key)
# =============================================================================
# Optional overrides in ~/.config/akit4-dotfiles/local.conf:
#   WEATHER_CITY="Valdemoro"
#   WEATHER_LAT="40.1908"
#   WEATHER_LON="-3.6789"
# =============================================================================

set -euo pipefail

LOCAL_CONF="$HOME/.config/akit4-dotfiles/local.conf"
CACHE_DIR="$HOME/.cache/akit4-dotfiles"
CACHE_FILE="$CACHE_DIR/weather.json"
mkdir -p "$CACHE_DIR"

WEATHER_CITY="${WEATHER_CITY:-Madrid}"
WEATHER_LAT="${WEATHER_LAT:-40.4168}"
WEATHER_LON="${WEATHER_LON:--3.7038}"

if [[ -f "$LOCAL_CONF" ]]; then
    # shellcheck disable=SC1090
    source "$LOCAL_CONF" >/dev/null 2>&1 || true
fi

# Return cached weather if fresher than 20 minutes (unless --force)
if [[ "${1:-}" != "--force" && -f "$CACHE_FILE" ]]; then
    now="$(date +%s)"
    mtime="$(stat -c %Y "$CACHE_FILE" 2>/dev/null || echo 0)"
    if (( now - mtime < 1200 )); then
        cat "$CACHE_FILE"
        exit 0
    fi
fi

python3 - "$WEATHER_CITY" "$WEATHER_LAT" "$WEATHER_LON" "$CACHE_FILE" <<'PY'
import json, sys, urllib.request

city, lat, lon, cache_file = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4]

url = (
    f"https://api.open-meteo.com/v1/forecast?latitude={lat}&longitude={lon}"
    "&current=temperature_2m,relative_humidity_2m,apparent_temperature,weather_code,is_day"
    "&daily=temperature_2m_max,temperature_2m_min&timezone=auto&forecast_days=1"
)

wmo = {
    0:  ("Despejado", "󰖙", "󰖔"),
    1:  ("Mayormente despejado", "󰖕", "󰼱"),
    2:  ("Poco nublado", "󰖕", "󰼱"),
    3:  ("Nublado", "󰖐", "󰖐"),
    45: ("Niebla", "󰖑", "󰖑"),
    48: ("Niebla helada", "󰖑", "󰖑"),
    51: ("Llovizna ligera", "󰖗", "󰖗"),
    53: ("Llovizna", "󰖗", "󰖗"),
    55: ("Llovizna intensa", "󰖗", "󰖗"),
    61: ("Lluvia ligera", "󰖗", "󰖗"),
    63: ("Lluvia", "󰖖", "󰖖"),
    65: ("Lluvia fuerte", "󰖖", "󰖖"),
    71: ("Nieve ligera", "󰖘", "󰖘"),
    73: ("Nieve", "󰖘", "󰖘"),
    75: ("Nieve intensa", "󰖘", "󰖘"),
    80: ("Chubascos", "󰖗", "󰖗"),
    81: ("Chubascos fuertes", "󰖖", "󰖖"),
    95: ("Tormenta", "󰙾", "󰙾"),
}

try:
    req = urllib.request.Request(url, headers={"User-Agent": "akit4-dotfiles/1.0"})
    with urllib.request.urlopen(req, timeout=4) as resp:
        data = json.loads(resp.read().decode("utf-8"))
    cur = data.get("current", {})
    daily = data.get("daily", {})
    code = int(cur.get("weather_code", 0))
    is_day = int(cur.get("is_day", 1))
    desc, icon_d, icon_n = wmo.get(code, ("Nublado", "󰖐", "󰖐"))
    out = {
        "ok": True,
        "city": city,
        "temp": int(round(float(cur.get("temperature_2m", 0)))),
        "feels": int(round(float(cur.get("apparent_temperature", 0)))),
        "humidity": int(round(float(cur.get("relative_humidity_2m", 0)))),
        "min": int(round(float((daily.get("temperature_2m_min") or [0])[0]))),
        "max": int(round(float((daily.get("temperature_2m_max") or [0])[0]))),
        "desc": desc,
        "icon": icon_d if is_day else icon_n,
    }
    text = json.dumps(out, ensure_ascii=False)
    with open(cache_file, "w") as f:
        f.write(text)
    print(text)
except Exception:
    try:
        with open(cache_file) as f:
            print(f.read().strip())
    except Exception:
        print(json.dumps({
            "ok": False, "city": city, "temp": 0, "feels": 0,
            "humidity": 0, "min": 0, "max": 0, "desc": "Sin conexión", "icon": "󰖐"
        }, ensure_ascii=False))
PY
