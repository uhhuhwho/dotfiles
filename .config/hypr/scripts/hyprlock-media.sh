#!/usr/bin/env bash
# Now Playing indicator for Hyprlock (Pango-safe, silent when idle)

escape_pango() {
    local s="$1"
    s="${s//&/&amp;}"
    s="${s//</&lt;}"
    s="${s//>/&gt;}"
    printf '%s' "$s"
}

status=$(playerctl status 2>/dev/null)
if [ "$status" != "Playing" ] && [ "$status" != "Paused" ]; then
    exit 0
fi

title=$(playerctl metadata --format '{{title}}' 2>/dev/null)
artist=$(playerctl metadata --format '{{artist}}' 2>/dev/null)

if [ -z "$title" ]; then
    exit 0
fi

if [ "${#title}" -gt 38 ]; then
    title="${title:0:37}…"
fi
if [ "${#artist}" -gt 24 ]; then
    artist="${artist:0:23}…"
fi

title=$(escape_pango "$title")
artist=$(escape_pango "$artist")

if [ "$status" = "Playing" ]; then
    icon="<span foreground='#89b4fa'>󰎆</span>"
else
    icon="<span foreground='#9399b2'>󰏤</span>"
fi

if [ -n "$artist" ]; then
    printf '%s  <b>%s</b>  <span foreground="#a6adc8">·  %s</span>\n' "$icon" "$title" "$artist"
else
    printf '%s  <b>%s</b>\n' "$icon" "$title"
fi
