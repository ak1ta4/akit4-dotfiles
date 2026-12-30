#!/usr/bin/env bash
# =============================================================================
# Mado Network Telemetry & Quick Controls Helper (JSON)
# =============================================================================

set -euo pipefail

action="${1:-status}"
if [[ "$action" == "tailscale-toggle" ]] && command -v tailscale >/dev/null 2>&1; then
    if tailscale status >/dev/null 2>&1; then
        tailscale down >/dev/null 2>&1 || true
    else
        tailscale up >/dev/null 2>&1 || true
    fi
fi

python3 - <<'PY'
import json, os, subprocess, time

cache_file = "/tmp/mado-net-prev.json"

iface = ""
ip_addr = ""
kind = "none"
speed_str = ""
online = False

try:
    rt = subprocess.check_output(["ip", "-4", "route", "show", "default"], stderr=subprocess.DEVNULL, text=True, timeout=1.5)
    for line in rt.splitlines():
        parts = line.split()
        if "dev" in parts:
            iface = parts[parts.index("dev") + 1]
            online = True
            break
except Exception:
    pass

if iface:
    kind = "wifi" if iface.startswith("wl") else "ethernet"
    try:
        out = subprocess.check_output(["ip", "-4", "-o", "addr", "show", "dev", iface], stderr=subprocess.DEVNULL, text=True, timeout=1.5)
        for line in out.splitlines():
            parts = line.split()
            if "inet" in parts:
                ip_addr = parts[parts.index("inet") + 1].split("/")[0]
                break
    except Exception:
        pass
    try:
        with open(f"/sys/class/net/{iface}/speed") as f:
            sp = int(f.read().strip())
        if sp >= 1000:
            speed_str = f"{sp/1000.0:.1f} Gb/s" if sp % 1000 else f"{sp//1000} Gb/s"
        elif sp > 0:
            speed_str = f"{sp} Mb/s"
    except Exception:
        pass

rx_kbs = 0.0
tx_kbs = 0.0
if iface:
    try:
        with open(f"/sys/class/net/{iface}/statistics/rx_bytes") as f:
            rx = int(f.read().strip())
        with open(f"/sys/class/net/{iface}/statistics/tx_bytes") as f:
            tx = int(f.read().strip())
        now = time.time()
        if os.path.exists(cache_file):
            with open(cache_file) as f:
                prev = json.load(f)
            dt = now - float(prev.get("t", now))
            if prev.get("iface") == iface and dt > 0.2:
                rx_kbs = max(0.0, (rx - int(prev.get("rx", rx))) / 1024.0 / dt)
                tx_kbs = max(0.0, (tx - int(prev.get("tx", tx))) / 1024.0 / dt)
        with open(cache_file, "w") as f:
            json.dump({"iface": iface, "rx": rx, "tx": tx, "t": now}, f)
    except Exception:
        pass

def fmt_rate(kbs):
    if kbs >= 1024.0:
        return f"{kbs/1024.0:.1f} MB/s"
    return f"{kbs:.1f} KB/s"

ts_up = False
ts_ip = ""
try:
    out = subprocess.check_output(["tailscale", "ip", "-4"], stderr=subprocess.DEVNULL, text=True, timeout=1.5).strip()
    if out:
        ts_up = True
        ts_ip = out.splitlines()[0]
except Exception:
    pass

print(json.dumps({
    "online": online,
    "iface": iface or "Sin red",
    "kind": kind,
    "title": "Wi-Fi" if kind == "wifi" else ("Ethernet" if kind == "ethernet" else "Desconectado"),
    "ip": ip_addr,
    "speed": speed_str,
    "rx": fmt_rate(rx_kbs),
    "tx": fmt_rate(tx_kbs),
    "tailscale_up": ts_up,
    "tailscale_ip": ts_ip,
}, ensure_ascii=False))
PY
