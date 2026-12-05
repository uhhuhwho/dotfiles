#!/usr/bin/env bash
# Wayle custom RAM module: shows usage % in bar and rich memory/swap/top-process details on hover.

set -euo pipefail

python3 - <<'PY'
import json
import subprocess

# Read /proc/meminfo for accurate memory and swap stats
mem = {}
with open("/proc/meminfo", "r", encoding="utf-8") as f:
    for line in f:
        parts = line.split()
        if len(parts) >= 2:
            mem[parts[0].rstrip(":")] = int(parts[1])  # kB

total_kb = mem.get("MemTotal", 0)
avail_kb = mem.get("MemAvailable", 0)
used_kb = max(total_kb - avail_kb, 0)
cached_kb = mem.get("Cached", 0) + mem.get("Buffers", 0)
shared_kb = mem.get("Shmem", 0)

swap_total_kb = mem.get("SwapTotal", 0)
swap_free_kb = mem.get("SwapFree", 0)
swap_used_kb = max(swap_total_kb - swap_free_kb, 0)

gib = 1024 * 1024
pct = round((used_kb / total_kb) * 100) if total_kb else 0
swap_pct = round((swap_used_kb / swap_total_kb) * 100) if swap_total_kb else 0

# Aggregate top 5 processes by RSS (grouped by command name)
top_lines = []
try:
    out = subprocess.check_output(
        ["ps", "-eo", "comm=,rss=", "--no-headers"],
        text=True,
        stderr=subprocess.DEVNULL,
    )
    by_comm = {}
    for line in out.splitlines():
        parts = line.rsplit(None, 1)
        if len(parts) != 2:
            continue
        comm, rss_str = parts
        try:
            rss_kb = int(rss_str)
        except ValueError:
            continue
        by_comm[comm] = by_comm.get(comm, 0) + rss_kb

    for comm, rss_kb in sorted(by_comm.items(), key=lambda kv: kv[1], reverse=True)[:5]:
        if rss_kb >= gib:
            size_str = f"{rss_kb / gib:.2f} GiB"
        else:
            size_str = f"{rss_kb / 1024:.0f} MiB"
        top_lines.append(f"  {comm:<18} {size_str:>9}")
except Exception:
    pass

tooltip_lines = [
    f"RAM:   {used_kb / gib:.1f} / {total_kb / gib:.1f} GiB ({pct}%)",
    f"Avail: {avail_kb / gib:.1f} GiB  |  Cache: {cached_kb / gib:.1f} GiB  |  Shared: {shared_kb / gib:.1f} GiB",
]
if swap_total_kb > 0:
    tooltip_lines.append(
        f"Swap:  {swap_used_kb / gib:.1f} / {swap_total_kb / gib:.1f} GiB ({swap_pct}%)"
    )
else:
    tooltip_lines.append("Swap:  disabled")

if top_lines:
    tooltip_lines.append("")
    tooltip_lines.append("Top processes:")
    tooltip_lines.extend(top_lines)

tooltip_lines.append("")
tooltip_lines.append("Right-click: btop  |  Middle-click: Mission Center")

if pct >= 85:
    cls = "ram-critical"
elif pct >= 70:
    cls = "ram-warning"
else:
    cls = "ram-normal"

print(json.dumps({
    "text": f"{pct}%",
    "percentage": pct,
    "class": cls,
    "tooltip": "\n".join(tooltip_lines),
}))
PY
