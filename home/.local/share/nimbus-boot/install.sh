#!/usr/bin/env bash
# Nimbus boot theming — GRUB + SDDM matching hyprlock / tide-island.
# Builds both themes from your CURRENT wallpaper + island palette, then installs (asks for sudo).
#
#   install.sh              build + install GRUB and SDDM themes, switch both on
#   install.sh --grub       only the GRUB boot menu
#   install.sh --sddm       only the SDDM login screen
#   install.sh --sync       re-colour what's installed to the current wallpaper (no config changes;
#                           SUPER+SHIFT+W and "Nexus, sync my login screen" run this)
#   install.sh --revert     restore the configs from before the last install
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
BUILD="$HERE/build"
STAMP="$(date +%Y%m%d-%H%M%S)"
GRUB_DIR=/boot/grub/themes/nimbus
SDDM_DIR=/usr/share/sddm/themes/nimbus

DO_GRUB=1 DO_SDDM=1 SYNC=0
case "${1:-}" in
    --grub) DO_SDDM=0 ;;
    --sddm) DO_GRUB=0 ;;
    --sync)
        SYNC=1
        [[ -d $GRUB_DIR ]] || DO_GRUB=0
        [[ -d $SDDM_DIR ]] || DO_SDDM=0
        if (( !DO_GRUB && !DO_SDDM )); then SYNC=0 DO_GRUB=1 DO_SDDM=1; echo "nothing installed yet: doing a full install"; fi ;;
    --revert)
        g=$(ls -t /etc/default/grub.bak-nimbus-* 2>/dev/null | head -1 || true)
        s=$(ls -t /etc/sddm.conf.bak-nimbus-* 2>/dev/null | head -1 || true)
        [[ -f "$HERE/backup/15_uki.orig" ]] && sudo install -m755 "$HERE/backup/15_uki.orig" /etc/grub.d/15_uki
        [[ -n "$g" ]] && sudo cp "$g" /etc/default/grub && sudo grub-mkconfig -o /boot/grub/grub.cfg
        [[ -n "$s" ]] && sudo cp "$s" /etc/sddm.conf
        echo "reverted (grub: ${g:-none}, sddm: ${s:-none})"; exit 0 ;;
    "") ;;
    *) sed -n '2,10p' "$0"; exit 2 ;;
esac

# ── 1. build (as you) ───────────────────────────────────────────────────
WALL="$(awww query 2>/dev/null | sed -n 's/.*image: //p' | head -1 || true)"
[[ -f "$WALL" ]] || WALL="$HOME/Pictures/Wallpapers/clouds-2.png"
ACC=("#d864b0" "#c274dc" "#8585e0")
PAL="$HOME/.cache/tide-island-cooked/palette.json"
if [[ -f "$PAL" ]]; then
    read -r -a ACC < <(python3 -c "import json,sys;v=json.load(open(sys.argv[1]))['value'];print(v['accent'],v['accent2'],v['accent3'])" "$PAL") ||
        ACC=("#d864b0" "#c274dc" "#8585e0")
fi
echo "wallpaper: $WALL"; echo "accents:   ${ACC[*]}"
rm -rf "$BUILD"; mkdir -p "$BUILD/grub" "$BUILD/sddm"
if (( DO_GRUB )); then python3 "$HERE/build_grub.py" "$WALL" "$BUILD/grub/nimbus" "${ACC[@]}"; fi
if (( DO_SDDM )); then
    cp -a "$HERE/sddm/nimbus" "$BUILD/sddm/nimbus"
    python3 "$HERE/build_sddm.py" "$WALL" "$BUILD/sddm/nimbus" "${ACC[@]}"
fi

# ── 2. install (root) ───────────────────────────────────────────────────
echo; echo "installing — sudo needed"
sudo -v

if (( DO_GRUB )); then
    sudo mkdir -p /boot/grub/themes
    sudo rm -rf "$GRUB_DIR"
    sudo cp -r "$BUILD/grub/nimbus" "$GRUB_DIR"
    if (( !SYNC )); then   # same theme path + font names, so a re-colour needs no grub-mkconfig
        sudo cp /etc/default/grub "/etc/default/grub.bak-nimbus-$STAMP"
        set_grub() {  # key value
            if grep -qE "^#?\s*$1=" /etc/default/grub; then
                sudo sed -i -E "s|^#?\s*$1=.*|$1=\"$2\"|" /etc/default/grub
            else
                echo "$1=\"$2\"" | sudo tee -a /etc/default/grub >/dev/null
            fi
        }
        set_grub GRUB_THEME "$GRUB_DIR/theme.txt"
        set_grub GRUB_GFXMODE 1920x1080,auto
        set_grub GRUB_TERMINAL_OUTPUT gfxterm
        bash "$HERE/fix-grub.sh"   # boot entries (UKI-aware) + grub-mkconfig
    fi
    echo "✓ GRUB boot menu"
fi

if (( DO_SDDM )); then
    sudo rm -rf "$SDDM_DIR"
    sudo cp -r "$BUILD/sddm/nimbus" "$SDDM_DIR"
    if (( !SYNC )); then
        [[ -f /etc/sddm.conf ]] && sudo cp /etc/sddm.conf "/etc/sddm.conf.bak-nimbus-$STAMP"
        sudo install -m644 "$HERE/sddm.conf" /etc/sddm.conf
    fi
    echo "✓ SDDM login screen"
fi

echo
(( DO_SDDM )) && echo "preview the login screen: sddm-greeter-qt6 --test-mode --theme $SDDM_DIR"
(( SYNC )) || echo "revert with: bash $HERE/install.sh --revert"
exit 0
