#!/usr/bin/env bash
# Copy this machine's live setup into the repo (configs, island fork, wallpapers, NEXUS
# config template), stripped of secrets and personal paths. Run it before committing.
#
#   ./sync.sh             update the repo from the live system
#   ./sync.sh --packages  also list installed packages that aren't in any packages/*.txt
#
# Never copied: API keys, tokens, browser profiles, KDE Connect pairing keys, NEXUS's
# memory database, emulator keys, games.
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
H="$REPO/home"
ME="$HOME"

CONFIGS=(
    hypr swaync kitty fish starship.toml fastfetch btop cava easyeffects pipewire quickshell
    tide-island gtk-3.0 gtk-4.0 qt5ct qt6ct nwg-look xsettingsd mpv Thunar
    mimeapps.list user-dirs.dirs user-dirs.locale
    systemd/user/pipewire-pulse.service.d
)
SHARE=(tide-island-cooked easyeffects)

say() { printf '\033[1;35m::\033[0m %s\n' "$*"; }

copy() {  # copy <src> <dest>, skipping backups and caches
    local src="$1" dest="$2"
    [[ -e "$src" ]] || { echo "   (missing, skipped) $src"; return; }
    mkdir -p "$(dirname "$dest")"
    rm -rf "$dest"
    cp -a "$src" "$dest"
    find "$dest" \( -name '*.bak*' -o -name '*.lock' -o -name '__pycache__' -o -name '*.pyc' -o -name '.git' \) -prune -exec rm -rf {} + 2>/dev/null || true
}

say "Configs"
rm -rf "$H/.config"
for c in "${CONFIGS[@]}"; do copy "$ME/.config/$c" "$H/.config/$c"; done

say "Island fork, EasyEffects presets"
for s in "${SHARE[@]}"; do copy "$ME/.local/share/$s" "$H/.local/share/$s"; done

say "Wallpapers"
copy "$ME/Pictures/Wallpapers" "$H/Pictures/Wallpapers"

say "Login screen config"
mkdir -p "$REPO/system"
cp /etc/sddm.conf "$REPO/system/sddm.conf"

say "NEXUS config template"
mkdir -p "$REPO/templates"
python3 - "$ME/.config/nexus/config.toml" "$REPO/templates/nexus-config.toml" <<'EOF'
import re, sys
src, dest = sys.argv[1:3]
text = open(src).read()
text = re.sub(r'(?m)^location = ".*"$', 'location = "@LOCATION@"', text)
text = re.sub(r'(?m)^elevenlabs_voice_id = ".*"$', 'elevenlabs_voice_id = "@ELEVENLABS_VOICE_ID@"', text)
# the cute mode's engine follows whether an ElevenLabs key was given at install
text = re.sub(r'(?m)^engine = "elevenlabs"$', 'engine = "@CUTE_ENGINE@"', text)
open(dest, "w").write(text)
EOF

say "Sanitising"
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

say "Secret check"
if grep -rnIiE '(sk-[A-Za-z0-9]{20,}|sk_[a-f0-9]{40,}|ghp_[A-Za-z0-9]{30,}|gho_[A-Za-z0-9]{30,}|AKIA[0-9A-Z]{16}|-----BEGIN [A-Z ]*PRIVATE KEY)' "$H" "$REPO/templates" "$REPO/system"; then
    echo "!! Something above looks like a secret. Remove it before committing." >&2
    exit 1
fi
echo "   clean"

if [[ "${1:-}" == "--packages" ]]; then
    say "Installed but not in any package list"
    listed="$(cat "$REPO"/packages/*.txt | sed 's/#.*//' | tr -s ' \t' '\n' | grep -v '^$' | sort -u)"
    comm -23 <(pacman -Qqe | sort -u) <(echo "$listed") | grep -vE -- '-debug$' || true
fi
say "Done. Review with: git -C \"$REPO\" status"
