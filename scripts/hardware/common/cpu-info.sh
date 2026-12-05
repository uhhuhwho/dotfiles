#!/usr/bin/env bash
# Wayle custom CPU module: shows usage %, frequency, and temp in bar; rich telemetry + top processes on hover.

set -euo pipefail

python3 - <<'PY'
import glob
import json
import os
import subprocess
import time

# Sample /proc/stat over 150ms for accurate live CPU usage
def read_cpu_times():
    with open("/proc/stat", "r", encoding="utf-8") as f:
        parts = f.readline().split()[1:]
    vals = [int(x) for x in parts]
    idle = vals[3] + (vals[4] if len(vals) > 4 else 0)
    total = sum(vals)
    return idle, total

idle1, total1 = read_cpu_times()
time.sleep(0.15)
idle2, total2 = read_cpu_times()
dt = max(total2 - total1, 1)
di = idle2 - idle1
pct = round((1.0 - di / dt) * 100)

# Average & max CPU frequency (GHz)
freqs_khz = []
for p in sorted(glob.glob("/sys/devices/system/cpu/cpu[0-9]*/cpufreq/scaling_cur_freq")):
    try:
        freqs_khz.append(int(open(p).read().strip()))
    except OSError:
        pass
avg_ghz = (sum(freqs_khz) / len(freqs_khz) / 1_000_000) if freqs_khz else 0.0
max_ghz = (max(freqs_khz) / 1_000_000) if freqs_khz else 0.0

# Governor & Turbo Boost
governor = "unknown"
try:
    governor = open("/sys/devices/system/cpu/cpu0/cpufreq/scaling_governor").read().strip()
except OSError:
    pass

turbo = "unknown"
if os.path.exists("/sys/devices/system/cpu/intel_pstate/no_turbo"):
    val = open("/sys/devices/system/cpu/intel_pstate/no_turbo").read().strip()
    turbo = "on" if val == "0" else "off"
elif os.path.exists("/sys/devices/system/cpu/cpufreq/boost"):
    val = open("/sys/devices/system/cpu/cpufreq/boost").read().strip()
    turbo = "on" if val == "1" else "off"

# CPU Package & core temps + fan RPM from hwmon
pkg_temp = None
core_temps = []
fan_rpm = None
for hw in sorted(glob.glob("/sys/class/hwmon/hwmon*")):
    try:
        name = open(os.path.join(hw, "name")).read().strip()
    except OSError:
        continue
    if name in ("coretemp", "k10temp", "zenpower"):
        for tf in sorted(glob.glob(os.path.join(hw, "temp*_input"))):
            base = tf[:-6]
            label = ""
            try:
                label = open(base + "_label").read().strip()
            except OSError:
                pass
            try:
                c = int(open(tf).read().strip()) / 1000.0
            except OSError:
                continue
            if "Package" in label or "Tctl" in label:
                pkg_temp = c
            elif label.startswith("Core"):
                core_temps.append((label, c))
            elif pkg_temp is None:
                pkg_temp = c
    if name == "thinkpad" or fan_rpm is None:
        for ff in sorted(glob.glob(os.path.join(hw, "fan*_input"))):
            try:
                rpm = int(open(ff).read().strip())
                if rpm >= 0:
                    fan_rpm = rpm
                    break
            except OSError:
                pass

temp_c = round(pkg_temp) if pkg_temp is not None else 0

# Load average
load1, load5, load15 = os.getloadavg()

# CPU model (short)
model = "CPU"
try:
    with open("/proc/cpuinfo", "r", encoding="utf-8") as f:
        for line in f:
            if line.startswith("model name"):
                model = line.split(":", 1)[1].strip()
                model = model.replace("11th Gen Intel(R) Core(TM) ", "Intel ")
                break
except OSError:
    pass

# Top 5 processes by CPU%
top_lines = []
try:
    out = subprocess.check_output(
        ["ps", "-eo", "comm=,%cpu=", "--sort=-%cpu", "--no-headers"],
        text=True,
        stderr=subprocess.DEVNULL,
    )
    by_comm = {}
    for line in out.splitlines():
        parts = line.rsplit(None, 1)
        if len(parts) != 2:
            continue
        comm, cpu_s = parts
        try:
            cval = float(cpu_s)
        except ValueError:
            continue
        if cval <= 0.0:
            continue
        by_comm[comm] = by_comm.get(comm, 0.0) + cval
    for comm, cval in sorted(by_comm.items(), key=lambda kv: kv[1], reverse=True)[:5]:
        top_lines.append(f"  {comm:<18} {cval:>6.1f}%")
except Exception:
    pass

tooltip_lines = [
    f"{model}",
    f"Usage: {pct}%  |  Load: {load1:.2f} {load5:.2f} {load15:.2f}",
    f"Freq:  {avg_ghz:.2f} GHz avg (max {max_ghz:.2f} GHz)",
    f"Gov:   {governor}  |  Turbo: {turbo}",
]
temp_str = f"Temp:  {temp_c}°C"
if core_temps:
    cores = " ".join(f"C{i}:{round(c)}°" for i, (_, c) in enumerate(core_temps))
    temp_str += f"  ({cores})"
if fan_rpm is not None:
    temp_str += f"  |  Fan: {fan_rpm} RPM"
tooltip_lines.append(temp_str)

if top_lines:
    tooltip_lines.append("")
    tooltip_lines.append("Top CPU processes:")
    tooltip_lines.extend(top_lines)

tooltip_lines.append("")
tooltip_lines.append("Right-click: btop  |  Middle-click: Mission Center")

if pct >= 85 or temp_c >= 88:
    cls = "cpu-critical"
elif pct >= 65 or temp_c >= 75:
    cls = "cpu-warning"
else:
    cls = "cpu-normal"

bar_text = f"{pct}% @ {avg_ghz:.1f}GHz {temp_c}°C"
print(json.dumps({
    "text": bar_text,
    "percentage": pct,
    "class": cls,
    "tooltip": "\n".join(tooltip_lines),
}))
PY
