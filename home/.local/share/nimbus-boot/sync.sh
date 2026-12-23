#!/bin/sh
# Re-colour the GRUB boot menu + SDDM login screen to the current wallpaper, in a terminal
# (sudo asks for your password there). Bound to SUPER+SHIFT+W; NEXUS's sync_boot_theme runs it.
DIR="$(cd "$(dirname "$0")" && pwd)"
exec kitty --class nimbus-sync --title "Boot & login theme" sh -c '
    if bash "$1/install.sh" --sync; then
        notify-send -a Nimbus -i preferences-desktop-theme "Boot & login theme synced" "GRUB and SDDM now match your wallpaper"
        sleep 1.5
    else
        notify-send -a Nimbus -u critical "Boot & login theme" "Sync failed, see the terminal"
        printf "\nfailed. press Enter to close "; read _
    fi' sh "$DIR"
