#!/usr/bin/env bash
# Copy your games and app data to a drive, so install.sh can put them back on a new
# system. This is NOT for GitHub: it holds game files, emulator keys, saves and app
# logins. Keep it on your own drive.
#
#   ./backup-data.sh /run/media/$USER/MyDrive          copy (only changed files on later runs)
#   ./backup-data.sh --dry-run /run/media/$USER/MyDrive show what would be copied, and sizes
#
# What goes in <drive>/hypr-ecosystem-data/:
#   switch-games/   Switch games for Eden (the .nsp/.xci files in your Eden game folders)
#   eden/           Eden's data: saves, installed updates and DLC (nand), keys, shaders
#   smash-windows/  ~/Super Smash Bros. Ultimate (the Windows build folder)
#   wine/           ~/.wine (Windows programs, e.g. The Complex - Expedition)
#   sober/          Sober (Roblox) data, including its login
#   prism/          Prism Launcher: Minecraft instances, worlds, Java, accounts
set -euo pipefail

DRY=0
if [[ "${1:-}" == "--dry-run" || "${1:-}" == "-n" ]]; then DRY=1; shift; fi
[[ $# -eq 1 ]] || { sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'; exit 2; }
DEST="$1/hypr-ecosystem-data"
HAVE_RSYNC=0; command -v rsync >/dev/null && HAVE_RSYNC=1   # without it: cp (copies everything each time)
[[ -d "$1" && -w "$1" ]] || { echo "Can't write to $1 (is the drive mounted?)" >&2; exit 1; }

say() { printf '\033[1;35m::\033[0m %s\n' "$*"; }
opts=(-a --info=progress2 --human-readable)
(( DRY )) && opts=(-a --dry-run --stats --human-readable)

copy_into() {  # copy_into <dest dir> <rsync options...> -- <sources...>
    local dest="$1"; shift
    local extra=() src=()
    while [[ $# -gt 0 && "$1" != -- ]]; do extra+=("$1"); shift; done
    shift
    src=("$@")
    (( DRY )) && return 0          # the sizes printed above are the plan
    mkdir -p "$dest"
    if (( HAVE_RSYNC )); then
        rsync "${opts[@]}" "${extra[@]}" "${src[@]}" "$dest/" | tail -n 3
    else
        cp -a --update "${src[@]}" "$dest/"
    fi
}

sync_dir() {  # sync_dir <label> <source dir> <dest name> [rsync options...]
    local label="$1" from="$2" name="$3"; shift 3
    if [[ ! -e "$from" ]]; then echo "   (none) $label"; return; fi
    say "$label  ($(du -sh "$from" 2>/dev/null | cut -f1))"
    if (( HAVE_RSYNC )); then
        copy_into "$DEST/$name" --delete "$@" -- "$from/"
    else
        copy_into "$DEST/$name" -- "$from"/.        # (cp ignores the excludes)
    fi
}

switch_files() {  # the game files in Eden's configured game folders (not the folders' other contents)
    local ini="$HOME/.config/eden/qt-config.ini" dir
    [[ -f "$ini" ]] || return 0
    grep -E '^Paths\\gamedirs\\[0-9]+\\path=/' "$ini" | cut -d= -f2- | while read -r dir; do
        [[ -d "$dir" ]] && find "$dir" -maxdepth 1 -type f \( -iname '*.nsp' -o -iname '*.xci' -o -iname '*.nsz' -o -iname '*.xcz' \)
    done | sort -u
}

(( DRY )) || mkdir -p "$DEST"
mapfile -t games < <(switch_files)
if (( ${#games[@]} )); then
    say "Switch games: ${#games[@]} files ($(du -ch "${games[@]}" | tail -1 | cut -f1))"
    copy_into "$DEST/switch-games" -- "${games[@]}"
fi
sync_dir "Eden data (saves, updates/DLC, keys)" "$HOME/.local/share/eden" eden --exclude log --exclude crash_dumps
sync_dir "Smash (Windows build folder)" "$HOME/Super Smash Bros. Ultimate" smash-windows
sync_dir "Wine prefix" "$HOME/.wine" wine
sync_dir "Sober (Roblox)" "$HOME/.var/app/org.vinegarhq.Sober" sober --exclude cache
sync_dir "Prism Launcher (Minecraft)" "$HOME/.local/share/PrismLauncher" prism --exclude cache --exclude logs --exclude metacache

if (( ! DRY )); then
    chmod 700 "$DEST"
    date -Iseconds > "$DEST/BACKUP-DATE"
    say "Done: $DEST ($(du -sh "$DEST" | cut -f1)). On the new system, give install.sh this folder's drive."
fi
