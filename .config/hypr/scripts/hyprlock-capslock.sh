#!/usr/bin/env bash
# Caps Lock indicator for Hyprlock (prints once even with multiple keyboards)

for led in /sys/class/leds/input*::capslock/brightness; do
    if [ -r "$led" ] && [ "$(cat "$led" 2>/dev/null)" = "1" ]; then
        printf '󰘲  CAPS LOCK\n'
        exit 0
    fi
done
