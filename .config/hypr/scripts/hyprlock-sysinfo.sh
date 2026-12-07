#!/usr/bin/env bash
# System hostname and uptime for Hyprlock

host="${HOSTNAME:-$(uname -n 2>/dev/null)}"
up=$(uptime -p 2>/dev/null | sed -e 's/^up //' -e 's/ hours\?/h/g' -e 's/ minutes\?/m/g' -e 's/ days\?/d/g' -e 's/ weeks\?/w/g' -e 's/,//g')
printf '󰌢  %s   ·   󰥔  %s\n' "$host" "${up:-0m}"
