#!/usr/bin/env bash
# =============================================================================
# Mado System Telemetry Helper for Quickshell (CPU, RAM, Disks, Uptime, Batteries)
# =============================================================================
# Fast single-shot JSON snapshot (zero external deps beyond python3 / upower).
# =============================================================================

set -euo pipefail

python3 - <<'PY'
import glob, json, os, shutil, subprocess, time

cache_file = "/tmp/mado-cpu-prev.json"

# 1. CPU model, threads & usage delta
cpu_model = "CPU"
threads = os.cpu_count() or 1
try:
    with open("/proc/cpuinfo") as f:
        for line in f:
            if line.startswith("model name"):
                cpu_model = line.split(":", 1)[1].strip()
                cpu_model = cpu_model.replace("AMD ", "").replace("Intel(R) Core(TM) ", "")
                cpu_model = cpu_model.split(" 12-Core")[0].split(" 16-Core")[0].split(" 8-Core")[0].split(" 6-Core")[0].split(" Processor")[0].strip()
                break
except Exception:
    pass

def read_cpu():
    with open("/proc/stat") as f:
        parts = f.readline().split()[1:9]
    vals = [int(x) for x in parts]
    idle = vals[3] + vals[4]
    total = sum(vals)
    return idle, total

cpu_pct = 0
try:
    idle, total = read_cpu()
    prev_idle, prev_total = 0, 0
    if os.path.exists(cache_file):
        with open(cache_file) as f:
            d = json.load(f)
            prev_idle = int(d.get("idle", 0))
            prev_total = int(d.get("total", 0))
    with open(cache_file, "w") as f:
        json.dump({"idle": idle, "total": total}, f)
    dt = total - prev_total
    di = idle - prev_idle
    if dt > 0:
        cpu_pct = max(0, min(100, int(round((dt - di) * 100.0 / dt))))
except Exception:
    pass

# 2. RAM (GB)
ram_used_gb = 0.0
ram_total_gb = 0.0
ram_pct = 0
try:
    mem = {}
    with open("/proc/meminfo") as f:
        for line in f:
            k, v = line.split(":", 1)
            mem[k] = int(v.strip().split()[0])
    total_kb = mem.get("MemTotal", 0)
    avail_kb = mem.get("MemAvailable", mem.get("MemFree", 0))
    used_kb = max(0, total_kb - avail_kb)
    ram_total_gb = round(total_kb / 1048576.0, 1)
    ram_used_gb = round(used_kb / 1048576.0, 1)
    if total_kb > 0:
        ram_pct = int(round(used_kb * 100.0 / total_kb))
except Exception:
    pass

# 3. Uptime human string ("11 h, 9 min")
uptime_str = "0 min"
try:
    with open("/proc/uptime") as f:
        secs = int(float(f.readline().split()[0]))
    days, rem = divmod(secs, 86400)
    hours, rem = divmod(rem, 3600)
    mins = rem // 60
    if days > 0:
        uptime_str = f"{days} d, {hours} h"
    elif hours > 0:
        uptime_str = f"{hours} h, {mins} min"
    else:
        uptime_str = f"{mins} min"
except Exception:
    pass

# 4. Mounted real disks (always include / + any distinct /home, /mnt/*, /run/media/*)
disks = []
seen_fs = set()
candidates = ["/"]
try:
    with open("/proc/mounts") as f:
        for line in f:
            parts = line.split()
            if len(parts) < 3:
                continue
            dev, mp, fstype = parts[0], parts[1], parts[2]
            if fstype in ("squashfs", "tmpfs", "devtmpfs", "vfat", "efivarfs", "proc", "sysfs", "cgroup2", "overlay"):
                continue
            if mp in ("/", "/home") or mp.startswith("/mnt/") or mp.startswith("/run/media/"):
                if mp not in candidates:
                    candidates.append(mp)
except Exception:
    pass

for mp in candidates:
    try:
        st_dev = os.stat(mp).st_dev
        if st_dev in seen_fs:
            continue
        seen_fs.add(st_dev)
        st = shutil.disk_usage(mp)
        if st.total <= 0:
            continue
        total_gb = round(st.total / (1024**3))
        used_gb = round(st.used / (1024**3))
        pct = int(round(st.used * 100.0 / st.total))
        label = "/" if mp == "/" else (os.path.basename(mp.rstrip("/")) or mp)
        disks.append({
            "mount": mp,
            "label": label[:12],
            "used_gb": used_gb,
            "total_gb": total_gb,
            "pct": pct,
        })
    except Exception:
        pass

# 5. Peripheral batteries (Bluetooth mouse/keyboard/headset via upower or sysfs)
batteries = []
try:
    for p in sorted(glob.glob("/sys/class/power_supply/*")):
        cap_f = os.path.join(p, "capacity")
        if not os.path.isfile(cap_f):
            continue
        with open(cap_f) as f:
            pct = int(f.read().strip())
        name = os.path.basename(p)
        model_f = os.path.join(p, "model_name")
        if os.path.isfile(model_f):
            with open(model_f) as f:
                m = f.read().strip()
                if m:
                    name = m
        kind = "battery"
        low = name.lower()
        if "mouse" in low or "razer" in low or "logi" in low or "g pro" in low or "viper" in low:
            kind = "mouse"
        elif "key" in low or "kbd" in low:
            kind = "keyboard"
        elif "head" in low or "bud" in low or "airpod" in low:
            kind = "headset"
        batteries.append({"name": name[:20], "pct": pct, "kind": kind})
except Exception:
    pass

if not batteries:
    try:
        out = subprocess.check_output(["upower", "-e"], stderr=subprocess.DEVNULL, text=True, timeout=1.5)
        for dev in out.splitlines():
            if "DisplayDevice" in dev or "line_power" in dev:
                continue
            info = subprocess.check_output(["upower", "-i", dev], stderr=subprocess.DEVNULL, text=True, timeout=1.5)
            pct = None
            model = ""
            kind = "battery"
            for ln in info.splitlines():
                s = ln.strip()
                if s.startswith("percentage:"):
                    try:
                        pct = int(s.split(":")[1].strip().rstrip("%"))
                    except Exception:
                        pass
                elif s.startswith("model:"):
                    model = s.split(":", 1)[1].strip()
                elif s.startswith("mouse"):
                    kind = "mouse"
                elif s.startswith("keyboard"):
                    kind = "keyboard"
            if pct is not None:
                if "mouse" in dev.lower() or "mouse" in model.lower():
                    kind = "mouse"
                elif "keyboard" in dev.lower() or "key" in model.lower():
                    kind = "keyboard"
                batteries.append({"name": (model or os.path.basename(dev))[:20], "pct": pct, "kind": kind})
    except Exception:
        pass

print(json.dumps({
    "cpu_model": cpu_model,
    "cpu_pct": cpu_pct,
    "cpu_threads": threads,
    "ram_used_gb": ram_used_gb,
    "ram_total_gb": ram_total_gb,
    "ram_pct": ram_pct,
    "uptime": uptime_str,
    "disks": disks[:4],
    "batteries": batteries[:3],
}))
PY
