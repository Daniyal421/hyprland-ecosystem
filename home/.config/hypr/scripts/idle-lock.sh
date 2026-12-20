#!/bin/sh
# Run by hypridle after 5 minutes without input. Doesn't lock while a video is playing
# (YouTube in the browser, mpv, VLC…) even if the browser forgot to keep the screen awake;
# once it stops, locks after another 5 minutes of nothing. Any input cancels this
# (hypridle's on-resume kills it).
video_playing() {
    playerctl -a metadata --format '{{playerName}} {{status}}' 2>/dev/null |
        grep -Eiq '^(firefox|zen|chromium|chrome|brave|vivaldi|mpv|vlc|celluloid|totem|haruna)[^ ]* Playing$'
}
while video_playing; do sleep 15; done
waited=0
while [ "$waited" -lt "${1:-0}" ]; do
    sleep 15; waited=$((waited + 15))
    if video_playing; then waited=0; fi
done
pidof hyprlock >/dev/null || loginctl lock-session
