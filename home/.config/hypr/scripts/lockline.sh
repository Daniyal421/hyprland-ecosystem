#!/bin/sh
# The line under hyprlock's clock. Never empty (an empty label shows hyprlock's "Sample Text").
#   music playing   →  󰎆  title  ·  artist
#   otherwise       →  NEXUS's line: away 12 min · 3 notifications · weather · next event
#   NEXUS not up    →  󰌾  Locked since 14:05
m=$(playerctl metadata --format '{{status}}|󰎆  {{ trunc(title, 40) }}  ·  {{ trunc(artist, 24) }}' 2>/dev/null)
if [ "${m%%|*}" = Playing ]; then echo "${m#*|}"; exit 0; fi
rt="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
if [ -s "$rt/nexus/lockinfo" ]; then printf '󰔟  %s\n' "$(cat "$rt/nexus/lockinfo")"; exit 0; fi
p=$(pidof -s hyprlock); p=${p:-0}
since="$rt/hyprlock-since"
[ "$(cut -d' ' -f1 "$since" 2>/dev/null)" = "$p" ] || echo "$p $(date +%H:%M)" > "$since"
t=$(cut -d' ' -f2 "$since" 2>/dev/null)
echo "󰌾  Locked since ${t:-$(date +%H:%M)}"
