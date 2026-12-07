#!/usr/bin/env bash
# Biometric status indicator for Hyprlock (Fingerprint + IR Camera / Howdy)

# --- Fingerprint status ---
fp_part=""
if grep -qi '^06cb$' /sys/bus/usb/devices/*/idVendor 2>/dev/null; then
    if command -v fprintd-list >/dev/null 2>&1 && fprintd-list "$USER" 2>/dev/null | grep -q ' - '; then
        fp_part="<span foreground='#a6e3a1'>󰈷  Touch Ready</span>"
    else
        fp_part="<span foreground='#f9e2af'>󰈷  Enroll Print</span>"
    fi
else
    fp_part="<span foreground='#6c7086'>󰈷  No Sensor</span>"
fi

# --- IR Camera / Howdy status ---
ir_part=""
if [ -e /dev/video2 ]; then
    if grep -qs 'pam_howdy\.so' /etc/pam.d/hyprlock /etc/pam.d/login /etc/pam.d/system-local-login 2>/dev/null; then
        ir_part="<span foreground='#a6e3a1'>󰻛  Face Ready</span>"
    else
        ir_part="<span foreground='#89b4fa'>󰻛  IR Camera</span>"
    fi
else
    ir_part="<span foreground='#6c7086'>󰻛  No IR</span>"
fi

printf '%s   <span foreground="#585b70">·</span>   %s\n' "$fp_part" "$ir_part"
