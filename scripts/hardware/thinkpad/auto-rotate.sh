#!/usr/bin/env bash
# ==============================================================================
# Script: auto-rotate.sh
# Category: Hardware (ThinkPad X1 Yoga) / Auto-Rotation
# Description:
#   Watches iio-sensor-proxy (`monitor-sensor --accel`) and rotates the internal
#   display (eDP-1) along with Wacom touch and stylus input transforms in Hyprland.
#   Preserves the monitor's current scale factor dynamically.
#
# Usage:
#   ./auto-rotate.sh start        # Start background accelerometer watcher
#   ./auto-rotate.sh stop         # Stop watcher and reset display to normal (0)
#   ./auto-rotate.sh toggle       # Toggle watcher on/off
#   ./auto-rotate.sh status       # Print "running" or "stopped"
#   ./auto-rotate.sh set <0-3>    # Manually apply Hyprland transform (0/1/2/3)
# ==============================================================================

set -euo pipefail

OUTPUT="eDP-1"
PID_FILE="${XDG_RUNTIME_DIR:-/tmp}/thinkpad-autorotate.pid"

get_current_scale() {
    hyprctl monitors -j 2>/dev/null | python3 -c "
import sys, json
for m in json.load(sys.stdin):
    if m.get('name') == '${OUTPUT}':
        print(m.get('scale', 1.2))
        break
" 2>/dev/null || echo "1.2"
}

apply_transform() {
    local t="$1"
    local scale
    scale="$(get_current_scale)"
    hyprctl eval "hl.monitor({ output = \"${OUTPUT}\", mode = \"preferred\", position = \"0x0\", scale = ${scale}, cm = \"srgb\", transform = ${t} }); hl.config({ input = { touchdevice = { output = \"${OUTPUT}\", transform = ${t} }, tablet = { output = \"${OUTPUT}\", transform = ${t} } } })" >/dev/null
}

is_running() {
    [[ -f "$PID_FILE" ]] && kill -0 "$(cat "$PID_FILE")" 2>/dev/null
}

watch_loop() {
    stdbuf -oL monitor-sensor --accel 2>/dev/null | while IFS= read -r line; do
        case "$line" in
            *"orientation changed: normal"*)    apply_transform 0 ;;
            *"orientation changed: left-up"*)   apply_transform 1 ;;
            *"orientation changed: bottom-up"*) apply_transform 2 ;;
            *"orientation changed: right-up"*)  apply_transform 3 ;;
        esac
    done
}

start_watcher() {
    if is_running; then
        return 0
    fi
    if ! command -v monitor-sensor >/dev/null 2>&1; then
        echo "Error: monitor-sensor (iio-sensor-proxy) not found." >&2
        exit 1
    fi
    # Start in a new session so stopping kills both the loop and monitor-sensor
    setsid "$0" _loop </dev/null >/dev/null 2>&1 &
    echo $! > "$PID_FILE"
}

stop_watcher() {
    if is_running; then
        local pgid
        pgid="$(cat "$PID_FILE")"
        kill -- -"$pgid" 2>/dev/null || kill "$pgid" 2>/dev/null || true
    fi
    rm -f "$PID_FILE"
    apply_transform 0
}

case "${1:-status}" in
    _loop)
        watch_loop
        ;;
    start)
        start_watcher
        ;;
    stop)
        stop_watcher
        ;;
    toggle)
        if is_running; then
            stop_watcher
            command -v notify-send >/dev/null 2>&1 && notify-send -t 2000 "Auto-Rotate" "Locked to landscape" || true
        else
            start_watcher
            command -v notify-send >/dev/null 2>&1 && notify-send -t 2000 "Auto-Rotate" "Enabled" || true
        fi
        ;;
    status)
        if is_running; then echo "running"; else echo "stopped"; fi
        ;;
    set)
        apply_transform "${2:-0}"
        ;;
    *)
        echo "Usage: $0 {start|stop|toggle|status|set <0-3>}" >&2
        exit 1
        ;;
esac
