#!/usr/bin/env bash
# ==============================================================================
# Script: tablet-mode.sh
# Category: Hardware (ThinkPad X1 Yoga) / Tablet Mode Lockout
# Description:
#   Disables or re-enables the internal keyboard, touchpad, and TrackPoint
#   in Hyprland when folding/unfolding the 360° hinge (SW_TABLET_MODE).
#   Touchscreen (wacom-hid-527a-finger) and stylus (wacom-hid-527a-pen) stay on.
#
# Usage:
#   ./tablet-mode.sh on      # Enter tablet mode (lock out keyboard/touchpad/TrackPoint)
#   ./tablet-mode.sh off     # Exit tablet mode (re-enable devices)
#   ./tablet-mode.sh toggle  # Toggle current state
#   ./tablet-mode.sh status  # Print current state ("on" or "off")
# ==============================================================================

set -euo pipefail

STATE_FILE="${XDG_RUNTIME_DIR:-/tmp}/thinkpad-tablet-mode"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

DEVICES=(
    "at-translated-set-2-keyboard"
    "syna8008:00-06cb:ce58-touchpad"
    "syna8008:00-06cb:ce58-mouse"
    "tpps/2-elan-trackpoint"
)

set_devices() {
    local enabled="$1"
    local lua=""
    for dev in "${DEVICES[@]}"; do
        lua+="hl.device({ name = \"${dev}\", enabled = ${enabled} }); "
    done
    hyprctl eval "$lua" >/dev/null
}

current_state() {
    if [[ -f "$STATE_FILE" ]]; then
        cat "$STATE_FILE"
    else
        echo "off"
    fi
}

enter_tablet_mode() {
    set_devices false
    "$SCRIPT_DIR/auto-rotate.sh" start
    "$SCRIPT_DIR/osk-toggle.sh" start
    echo "on" > "$STATE_FILE"
    command -v notify-send >/dev/null 2>&1 && notify-send -t 2000 "Tablet Mode" "Keyboard locked · Auto-rotate enabled" || true
}

exit_tablet_mode() {
    set_devices true
    "$SCRIPT_DIR/auto-rotate.sh" stop
    "$SCRIPT_DIR/osk-toggle.sh" stop
    echo "off" > "$STATE_FILE"
    command -v notify-send >/dev/null 2>&1 && notify-send -t 2000 "Laptop Mode" "Keyboard enabled · Rotation reset" || true
}

case "${1:-status}" in
    on)
        enter_tablet_mode
        ;;
    off)
        exit_tablet_mode
        ;;
    toggle)
        if [[ "$(current_state)" == "on" ]]; then
            exit_tablet_mode
        else
            enter_tablet_mode
        fi
        ;;
    status)
        current_state
        ;;
    *)
        echo "Usage: $0 {on|off|toggle|status}" >&2
        exit 1
        ;;
esac
