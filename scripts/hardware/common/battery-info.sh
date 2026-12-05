#!/usr/bin/env bash
# Sends a detailed battery health & power telemetry notification (used on Wayle battery right-click).

set -euo pipefail

BAT_DIR="/sys/class/power_supply/BAT0"
[[ -d "$BAT_DIR" ]] || exit 0

read_val() { [[ -r "$BAT_DIR/$1" ]] && cat "$BAT_DIR/$1" || echo ""; }

STATUS="$(read_val status)"
CAP="$(read_val capacity)"
POWER_UW="$(read_val power_now)"
ENERGY_NOW="$(read_val energy_now)"
ENERGY_FULL="$(read_val energy_full)"
ENERGY_DESIGN="$(read_val energy_full_design)"
CYCLES="$(read_val cycle_count)"

MSG="$(python3 - "$STATUS" "$CAP" "$POWER_UW" "$ENERGY_NOW" "$ENERGY_FULL" "$ENERGY_DESIGN" "$CYCLES" <<'PY'
import sys
status, cap, p_uw, e_now, e_full, e_des, cycles = sys.argv[1:8]
lines = [f"Status: {status} ({cap}%)"]
if p_uw and int(p_uw) > 0:
    w = int(p_uw) / 1e6
    lines.append(f"Power:  {w:.2f} W")
    if e_now and e_full:
        now_wh = int(e_now) / 1e6
        full_wh = int(e_full) / 1e6
        if status == "Discharging":
            hrs = now_wh / w
            lines.append(f"Remain: {int(hrs)}h {int((hrs % 1) * 60):02d}m")
        elif status == "Charging" and full_wh > now_wh:
            hrs = (full_wh - now_wh) / w
            lines.append(f"To full: {int(hrs)}h {int((hrs % 1) * 60):02d}m")
if e_full and e_des and int(e_des) > 0:
    full_wh = int(e_full) / 1e6
    des_wh = int(e_des) / 1e6
    health = (full_wh / des_wh) * 100
    lines.append(f"Health: {health:.1f}% ({full_wh:.1f} / {des_wh:.1f} Wh)")
if cycles:
    lines.append(f"Cycles: {cycles}")
print("\n".join(lines))
PY
)"

notify-send -u normal -a "Wayle" -i "battery-good-symbolic" "Battery Details" "$MSG"
