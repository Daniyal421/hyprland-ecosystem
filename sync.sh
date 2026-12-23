#!/usr/bin/env bash
# Copy this machine's live setup into the repo (configs, island fork, wallpapers, NEXUS
# config template), stripped of secrets and personal paths. Run it before committing.
#
#   ./sync.sh             update the repo from the live system
#   ./sync.sh --packages  also list installed packages that aren't in any packages/*.txt
#   ./sync.sh --assets    also re-upload the big icon theme as a GitHub release download
#
# Never copied: API keys, tokens, browser profiles, KDE Connect pairing keys, NEXUS's
# memory database, emulator keys, games.
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
H="$REPO/home"
ME="$HOME"

CONFIGS=(
    hypr swaync kitty fish starship.toml fastfetch btop cava easyeffects pipewire quickshell
    tide-island gtk-3.0 gtk-4.0 qt5ct qt6ct nwg-look xsettingsd mpv Thunar eden
    mimeapps.list user-dirs.dirs user-dirs.locale
    systemd/user/pipewire-pulse.service.d
)
SHARE=(tide-island-cooked nimbus-boot easyeffects applications PrismLauncher/themes PrismLauncher/iconthemes)
ICONS_RELEASE_TAG="assets"   # the big icon theme is a GitHub release download, not in git
ICONS_THEME="Vivid-Glassy-Dark-Icons"

say() { printf '\033[1;35m::\033[0m %s\n' "$*"; }

copy() {  # copy <src> <dest>, skipping backups and caches
    local src="$1" dest="$2"
    [[ -e "$src" ]] || { echo "   (missing, skipped) $src"; return; }
    mkdir -p "$(dirname "$dest")"
    rm -rf "$dest"
    cp -a "$src" "$dest"
    find "$dest" \( -name '*.bak*' -o -name '*.lock' -o -name '*.rmlock' -o -name '__pycache__' -o -name '*.pyc' -o -name '.git' \) -prune -exec rm -rf {} + 2>/dev/null || true
}

say "Configs"
rm -rf "$H/.config"
for c in "${CONFIGS[@]}"; do copy "$ME/.config/$c" "$H/.config/$c"; done

say "Keybind list (KEYBINDS.md)"
{
    echo "# Keybinds"
    echo
    echo "Press **SUPER + /** (or SUPER + F1) on the desktop for a searchable version of this list."
    echo "Generated from \`~/.config/hypr/modules/binds.lua\` by \`~/.config/hypr/scripts/keybinds.py --markdown\`."
    echo
    python3 "$ME/.config/hypr/scripts/keybinds.py" --markdown
} > "$REPO/KEYBINDS.md"

say "Island fork, EasyEffects presets"
for s in "${SHARE[@]}"; do copy "$ME/.local/share/$s" "$H/.local/share/$s"; done

say "GTK themes, cursor, Prism Launcher Ore UI themes"
rm -rf "$H/.themes" "$H/.icons"
for t in "$ME"/.themes/Colloid*; do copy "$t" "$H/.themes/$(basename "$t")"; done
copy "$ME/.icons/default" "$H/.icons/default"
rm -f "$H/.local/share/applications/mimeinfo.cache"
if [[ -d "$ME/Ore-UI-theme-pack" ]]; then
    for t in "$ME"/Ore-UI-theme-pack/Ore\ UI\ -\ *; do
        [[ -e "$H/.local/share/PrismLauncher/themes/$(basename "$t")" ]] || copy "$t" "$H/.local/share/PrismLauncher/themes/$(basename "$t")"
    done
fi

# Nimbus (GRUB + SDDM theme) travels as source in home/.local/share/nimbus-boot and is built
# from the wallpaper at install time; its build output and local backups stay out of git.
rm -rf "$H/.local/share/nimbus-boot/build" "$H/.local/share/nimbus-boot/backup"

say "Wallpapers"
copy "$ME/Pictures/Wallpapers" "$H/Pictures/Wallpapers"


say "NEXUS config template"
mkdir -p "$REPO/templates"
python3 - "$ME/.config/nexus/config.toml" "$REPO/templates/nexus-config.toml" <<'EOF'
import re, sys
src, dest = sys.argv[1:3]
text = open(src).read()
text = re.sub(r'(?m)^location = ".*"$', 'location = "@LOCATION@"', text)
# Per section: cute mode gets the installer's voice ID; both modes use ElevenLabs only when a
# key was given at install (else cute: Kitten, normal: Kokoro). Normal mode always gets
# Daniel, an ElevenLabs stock voice anyone can use.
out, section = [], ""
for line in text.splitlines(keepends=True):
    if line.startswith("["):
        section = line.strip()
    if section == "[modes.cute]":
        line = re.sub(r'^elevenlabs_voice_id = ".*"$', 'elevenlabs_voice_id = "@ELEVENLABS_VOICE_ID@"', line)
        line = re.sub(r'^engine = "elevenlabs"$', 'engine = "@CUTE_ENGINE@"', line)
    elif section in ("[voice.tts]", "[modes.normal]"):
        line = re.sub(r'^engine = "elevenlabs"$', 'engine = "@NORMAL_ENGINE@"', line)
        # your own designed voice only works on your account: others get Daniel (a stock voice)
        line = re.sub(r'^elevenlabs_voice_id = ".*"$', 'elevenlabs_voice_id = "onwK4e9ZLuTAKqWW03F9"', line)
    out.append(line)
text = "".join(out)
# personal: speech through a blocked nose (voice/nasal.py) is opt-in for everyone else
text = re.sub(r'(?m)^blocked_nose = true$', 'blocked_nose = false', text)
open(dest, "w").write(text)
EOF

say "Sanitising"
if [[ -f "$H/.config/eden/qt-config.ini" ]]; then   # Eden's web-service login
    sed -i -E 's/^(eden_token|eden_username)=.*/\1=/; s/^(eden_token|eden_username)\\default=.*/\1\\default=true/' "$H/.config/eden/qt-config.ini"
fi
# symlinks into the home folder can't carry the path to another machine: record them,
# install.sh recreates them (e.g. ~/.config/gtk-4.0 -> the GTK theme)
: > "$REPO/home/.symlinks"
while IFS= read -r -d '' l; do
    target="$(readlink "$l")"
    printf '%s\t%s\n' "${l#"$H/"}" "${target/#$ME/@HOME@}" >> "$REPO/home/.symlinks"
    rm "$l"
done < <(find "$H" -type l -print0)
python3 - "$H/.config/tide-island/userconfig.json" <<'EOF'
import json, sys
p = sys.argv[1]
d = json.load(open(p))
d["tlpSudoPassword"] = None           # never ship a password, even an empty slot
d["weatherLocation"] = "@CITY@"
json.dump(d, open(p, "w"), indent=2)
EOF
# personal home path -> placeholder (install.sh puts the new home back)
grep -rlIF "$ME" "$H" "$REPO/templates" "$REPO/system" 2>/dev/null | while read -r f; do
    sed -i "s#$ME#@HOME@#g" "$f"
done
# leftover username (e.g. Wine's C:\users\<name>) -> placeholder
U="$(id -un)"
grep -rlIwF "$U" "$H" "$REPO/templates" "$REPO/system" 2>/dev/null | while read -r f; do
    sed -i "s#\b$U\b#@USER@#g" "$f"
done

say "Secret check"
if grep -rnIiE '(sk-[A-Za-z0-9]{20,}|sk_[a-f0-9]{40,}|ghp_[A-Za-z0-9]{30,}|gho_[A-Za-z0-9]{30,}|AKIA[0-9A-Z]{16}|-----BEGIN [A-Z ]*PRIVATE KEY)' "$H" "$REPO/templates" "$REPO/system"; then
    echo "!! Something above looks like a secret. Remove it before committing." >&2
    exit 1
fi
echo "   clean"

if [[ "${1:-}" == "--assets" ]]; then
    say "Uploading the $ICONS_THEME icon theme as a release download"
    mkdir -p "$REPO/dist"
    tar -C "$ME/.icons" -cf - "$ICONS_THEME" | zstd -19 -T0 -q -o "$REPO/dist/$ICONS_THEME.tar.zst" -f
    gh release view "$ICONS_RELEASE_TAG" >/dev/null 2>&1 \
        || gh release create "$ICONS_RELEASE_TAG" --title "Large assets" --notes "Files too big for git; install.sh downloads them."
    gh release upload "$ICONS_RELEASE_TAG" "$REPO/dist/$ICONS_THEME.tar.zst" --clobber
fi

if [[ "${1:-}" == "--packages" ]]; then
    say "Installed but not in any package list"
    listed="$(cat "$REPO"/packages/*.txt | sed 's/#.*//' | tr -s ' \t' '\n' | grep -v '^$' | sort -u)"
    comm -23 <(pacman -Qqe | sort -u) <(echo "$listed") | grep -vE -- '-debug$' || true
fi
say "Done. Review with: git -C \"$REPO\" status"
