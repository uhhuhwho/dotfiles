#!/usr/bin/env bash
# Apply Minimal Monochrome + Blue/Purple Plasma DOOM Fire theme to /etc/ly/config.ini
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
    echo "Please run with sudo: sudo $0" >&2
    exit 1
fi

CFG="/etc/ly/config.ini"
BACKUP="${CFG}.bak.$(date +%s)"
cp -a "${CFG}" "${BACKUP}"
echo "==> Backed up ${CFG} to ${BACKUP}"

python3 - "${CFG}" <<'PY'
import re
import sys

cfg_path = sys.argv[1]
text = open(cfg_path, "r", encoding="utf-8").read()

updates = {
    "full_color": "true",
    # Minimal Monochrome UI
    "bg": "0x000A0A0F",
    "fg": "0x00F5F5F7",
    "border_fg": "0x006E6E73",
    "error_bg": "0x000A0A0F",
    "error_fg": "0x01FF453A",
    # Blue/Purple Plasma DOOM Fire
    "animation": "doom",
    "animation_frame_delay": "5",
    "doom_fire_height": "6",
    "doom_fire_spread": "2",
    "doom_top_color": "0x00BF5AF2",
    "doom_middle_color": "0x000071E3",
    "doom_bottom_color": "0x00E5F0FF",
    # Clean box & useful laptop info
    "battery_id": "BAT0",
    "sleep_cmd": "/sbin/systemctl suspend",
    "hibernate_cmd": "/sbin/systemctl hibernate",
}

for key, val in updates.items():
    pattern = re.compile(rf'^(\s*#?\s*{re.escape(key)}\s*=\s*).*$', re.MULTILINE)
    if pattern.search(text):
        text = pattern.sub(rf'{key} = {val}', text, count=1)
    else:
        text += f"\n{key} = {val}\n"

with open(cfg_path, "w", encoding="utf-8") as f:
    f.write(text)
PY

echo "==> Applied Ly theme. Active theme settings:"
grep -E '^(bg|fg|border_fg|error_fg|animation|doom_|battery_id|sleep_cmd|hibernate_cmd) =' "${CFG}"
echo ""
echo "Done! You will see the new Ly theme on your next logout or reboot."
