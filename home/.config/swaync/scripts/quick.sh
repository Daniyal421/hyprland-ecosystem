#!/bin/sh
# Quick toggles for the swaync panel.  quick.sh <wifi|bluetooth|nightlight> <set|state>
# "set" reads $SWAYNC_TOGGLE_STATE (true/false) from swaync; "state" prints true/false.
what=$1; action=$2
case "$what:$action" in
  wifi:set)        [ "$SWAYNC_TOGGLE_STATE" = true ] && nmcli radio wifi on || nmcli radio wifi off ;;
  wifi:state)      [ "$(nmcli radio wifi)" = enabled ] && echo true || echo false ;;
  bluetooth:set)   [ "$SWAYNC_TOGGLE_STATE" = true ] && bluetoothctl power on >/dev/null || bluetoothctl power off >/dev/null ;;
  bluetooth:state) bluetoothctl show | grep -q "Powered: yes" && echo true || echo false ;;
  nightlight:set)
    if [ "$SWAYNC_TOGGLE_STATE" = true ]; then setsid -f hyprsunset --temperature 4000 >/dev/null 2>&1
    else pkill -x hyprsunset; fi ;;
  nightlight:state) pgrep -x hyprsunset >/dev/null && echo true || echo false ;;
  lock:set)        swaync-client --close-panel >/dev/null; setsid -f hyprlock >/dev/null 2>&1 ;;
  *) echo "usage: quick.sh <wifi|bluetooth|nightlight|lock> <set|state>" >&2; exit 2 ;;
esac
