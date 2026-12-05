#!/usr/bin/env bash
# Wayle custom Storage module: shows root usage % and free GiB in bar; all mounts + NVMe temp + swap on hover.

set -euo pipefail

python3 - <<'PY'
import glob
import json
import os
import shutil

gib = 1024 ** 3

# Root partition for bar label
root_usage = shutil.disk_usage("/")
root_pct = round((root_usage.used / root_usage.total) * 100) if root_usage.total else 0
root_free_gib = root_usage.free / gib

# Collect unique real block-device mounts (skip duplicate btrfs subvolumes of same device)
seen_devs = set()
mounts = []
try:
    with open("/proc/mounts", "r", encoding="utf-8") as f:
        for line in f:
            dev, mnt, fstype, *_ = line.split()
            if not dev.startswith("/dev/"):
                continue
            if dev in seen_devs:
                continue
            seen_devs.add(dev)
            try:
                u = shutil.disk_usage(mnt)
            except OSError:
                continue
            if u.total == 0:
                continue
            pct = round((u.used / u.total) * 100)
            mounts.append((mnt, fstype, u.used / gib, u.total / gib, u.free / gib, pct))
except OSError:
    pass

# NVMe temperature from hwmon
nvme_temp = None
for hw in sorted(glob.glob("/sys/class/hwmon/hwmon*")):
    try:
        name = open(os.path.join(hw, "name")).read().strip()
        if name == "nvme":
            c = int(open(os.path.join(hw, "temp1_input")).read().strip()) / 1000.0
            nvme_temp = round(c)
            break
    except OSError:
        continue

tooltip_lines = ["Mounted drives:"]
for mnt, fstype, used, total, free, pct in mounts:
    tooltip_lines.append(
        f"  {mnt:<10} {used:>5.1f}/{total:<5.1f} GiB  ({pct:>2}% used, {free:.1f} GiB free) [{fstype}]"
    )

if nvme_temp is not None:
    tooltip_lines.append("")
    tooltip_lines.append(f"NVMe Temp: {nvme_temp}°C")

tooltip_lines.append("")
tooltip_lines.append("Right-click: Disk Usage Analyzer  |  Middle-click: lsblk / df")

if root_pct >= 90:
    cls = "storage-critical"
elif root_pct >= 80:
    cls = "storage-warning"
else:
    cls = "storage-normal"

print(json.dumps({
    "text": f"{root_pct}% {root_free_gib:.0f} GiB",
    "percentage": root_pct,
    "class": cls,
    "tooltip": "\n".join(tooltip_lines),
}))
PY
