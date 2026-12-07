#!/usr/bin/env bash
# Unified top-right status for Hyprlock: Network + Battery (never overlaps)

escape_pango() {
    local s="$1"
    s="${s//&/&amp;}"
    s="${s//</&lt;}"
    s="${s//>/&gt;}"
    printf '%s' "$s"
}

# --- Network ---
net_part=""
if command -v nmcli >/dev/null 2>&1; then
    ssid=$(nmcli -t -f active,ssid dev wifi 2>/dev/null | awk -F: '$1 == "yes" {sub(/^yes:/, ""); print; exit}')
    if [ -n "$ssid" ]; then
        if [ "${#ssid}" -gt 22 ]; then
            ssid="${ssid:0:21}…"
        fi
        net_part="<span foreground='#74c7ec'>󰤨  $(escape_pango "$ssid")</span>"
    elif nmcli -t -f TYPE,STATE dev 2>/dev/null | grep -q '^ethernet:connected$'; then
        net_part="<span foreground='#74c7ec'>󰈀  Ethernet</span>"
    else
        net_part="<span foreground='#6c7086'>󰤮  Offline</span>"
    fi
fi

# --- Battery ---
bat_part=""
bat_dir=""
for d in /sys/class/power_supply/BAT*; do
    if [ -d "$d" ]; then
        bat_dir="$d"
        break
    fi
done

if [ -n "$bat_dir" ] && [ -r "$bat_dir/capacity" ]; then
    cap=$(cat "$bat_dir/capacity" 2>/dev/null)
    stat=$(cat "$bat_dir/status" 2>/dev/null)
    color="#a6e3a1"

    if [ "$stat" = "Charging" ]; then
        icon="󰂄"
        color="#94e2d5"
    elif [ -z "$cap" ]; then
        icon="󰂑"
        cap="100"
    elif [ "$cap" -ge 90 ]; then icon="󰁹"
    elif [ "$cap" -ge 80 ]; then icon="󰂂"
    elif [ "$cap" -ge 70 ]; then icon="󰂁"
    elif [ "$cap" -ge 60 ]; then icon="󰂀"
    elif [ "$cap" -ge 50 ]; then icon="󰁿"
    elif [ "$cap" -ge 40 ]; then icon="󰁾"
    elif [ "$cap" -ge 30 ]; then icon="󰁽"; color="#f9e2af"
    elif [ "$cap" -ge 20 ]; then icon="󰁼"; color="#fab387"
    elif [ "$cap" -ge 10 ]; then icon="󰁻"; color="#f38ba8"
    else icon="󰁺"; color="#f38ba8"
    fi

    bat_part="<span foreground='${color}'>${icon} ${cap}%</span>"
else
    bat_part="<span foreground='#a6e3a1'>󰚥 AC</span>"
fi

if [ -n "$net_part" ] && [ -n "$bat_part" ]; then
    printf '%s   <span foreground="#6c7086">·</span>   %s\n' "$net_part" "$bat_part"
elif [ -n "$bat_part" ]; then
    printf '%s\n' "$bat_part"
elif [ -n "$net_part" ]; then
    printf '%s\n' "$net_part"
fi
