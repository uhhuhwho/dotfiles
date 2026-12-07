#!/usr/bin/env bash
# ==============================================================================
# Script: osk-toggle.sh
# Category: Hardware (ThinkPad X1 Yoga) / On-Screen Keyboard (wvkbd)
# Description:
#   Controls wvkbd-mobintl on Wayland/Hyprland using signals:
#     - SIGUSR2: show
#     - SIGUSR1: hide
#     - SIGRTMIN: toggle visibility
#
# Usage:
#   ./osk-toggle.sh toggle   # Show/hide keyboard (starts it if not running)
#   ./osk-toggle.sh show     # Show keyboard
#   ./osk-toggle.sh hide     # Hide keyboard
#   ./osk-toggle.sh start    # Pre-launch hidden in background (for instant toggle)
#   ./osk-toggle.sh stop     # Terminate wvkbd-mobintl
# ==============================================================================

set -euo pipefail

BIN="wvkbd-mobintl"

# Dracula-pink-accent palette matching dotfiles rice
WVKBD_ARGS=(
    -L 300
    --bg 282a36
    --fg 44475a
    --fg-sp 383a59
    --press ff79c6
    --press-sp bd93f9
    --text f8f8f2
    --text-sp f8f8f2
)

require_bin() {
    if ! command -v "$BIN" >/dev/null 2>&1; then
        command -v notify-send >/dev/null 2>&1 && notify-send -t 4000 "On-Screen Keyboard" "Install wvkbd first: yay -S wvkbd" || true
        return 1
    fi
}

is_running() {
    pgrep -x "$BIN" >/dev/null 2>&1
}

case "${1:-toggle}" in
    start)
        require_bin || exit 0
        if ! is_running; then
            setsid "$BIN" "${WVKBD_ARGS[@]}" --hidden >/dev/null 2>&1 &
        fi
        ;;
    show)
        require_bin || exit 1
        if is_running; then
            pkill -SIGUSR2 -x "$BIN"
        else
            setsid "$BIN" "${WVKBD_ARGS[@]}" >/dev/null 2>&1 &
        fi
        ;;
    hide)
        if is_running; then
            pkill -SIGUSR1 -x "$BIN"
        fi
        ;;
    toggle)
        require_bin || exit 1
        if is_running; then
            pkill -SIGRTMIN -x "$BIN"
        else
            setsid "$BIN" "${WVKBD_ARGS[@]}" >/dev/null 2>&1 &
        fi
        ;;
    stop)
        pkill -TERM -x "$BIN" 2>/dev/null || true
        ;;
    *)
        echo "Usage: $0 {toggle|show|hide|start|stop}" >&2
        exit 1
        ;;
esac
