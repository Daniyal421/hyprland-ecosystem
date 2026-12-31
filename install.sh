#!/usr/bin/env bash
# The whole desktop in one go, on a fresh Arch install (archinstall "minimal" or a bare
# Hyprland one): packages, Hyprland config, the Tide island fork, swaync, EasyEffects
# speaker preset, the Nimbus login screen (GRUB + SDDM), wallpapers, and NEXUS with its voice and
# language models. Asks every question first, then runs unattended.
#
#   ./install.sh              interactive
#   ./install.sh --yes        accept the defaults (API keys can come from the environment)
#   ./install.sh --dry-run    show what would happen, change nothing
#   ./install.sh --help
#
# Unattended: WANT_APPS WANT_DEV WANT_GAMING WANT_COSMIC WANT_NVIDIA WANT_SDDM WANT_FISH
# WANT_GRUB_THEME WANT_NEXUS WANT_EXTRA_MODELS (y/n), DATA_BACKUP (path), NEXUS_CITY, ELEVENLABS_API_KEY, ELEVENLABS_VOICE_ID, NEXUS_CALENDAR_URL,
# NEXUS_HASS_URL, NEXUS_HASS_TOKEN can be set in the environment.
#
# Safe to re-run: packages are --needed, and any of your files it would overwrite are
# moved to ~/.ecosystem-backup/<date>/ first.
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
NEXUS_REPO="${NEXUS_REPO:-Daniyal421/NEXUS}"
NEXUS_DIR="$HOME/NEXUS"
WHISPER_DIR="$HOME/whisper.cpp"
NIMBUS="$HOME/.local/share/nimbus-boot"   # GRUB + SDDM theme, built from the wallpaper (deployed with home/)
# The island fork (home/.local/share/tide-island-cooked) is built on tide-island 1.0.39; newer
# releases change the C++ plugin under it. Pinned to that AUR commit and held back from updates.
TIDE_ISLAND_VERSION="1.0.39"
TIDE_ISLAND_AUR_COMMIT="0f81e93"
OLLAMA_MODELS=(qwen3:4b-instruct qwen2.5-coder:3b nomic-embed-text gemma3:4b)
EXTRA_MODELS=(qwen3:4b qwen3:1.7b qwen3:0.6b llama3.2:3b anthony-maio/remnantinstruct-8b)  # optional
ECOSYSTEM_REPO="${ECOSYSTEM_REPO:-Daniyal421/hyprland-ecosystem}"
GTK_THEME="Colloid-Dark" ICON_THEME="Vivid-Glassy-Dark-Icons" CURSOR_THEME="default"
PRISM_THEME="Ore UI - Dark Amethyst" PRISM_ICONS="Ore UI - Icon Pack"
STAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP="$HOME/.ecosystem-backup/$STAMP"
LOG="$HOME/.cache/ecosystem-install-$STAMP.log"

YES=0 DRY=0
OTHER_DESKTOPS="" CURRENT_DM=""
for arg in "$@"; do
    case "$arg" in
        --yes|-y) YES=1 ;;
        --dry-run|-n) DRY=1 ;;
        --help|-h) awk 'NR > 1 && /^#/ { sub(/^# ?/, ""); print; next } NR > 1 { exit }' "$0"; exit 0 ;;
        *) echo "Unknown option: $arg (try --help)" >&2; exit 2 ;;
    esac
done

# ── output ───────────────────────────────────────────────────────────────
c_head=$'\033[1;35m' c_ok=$'\033[1;32m' c_warn=$'\033[1;33m' c_err=$'\033[1;31m' c_dim=$'\033[2m' c_off=$'\033[0m'
step() { printf '\n%s==>%s %s\n' "$c_head" "$c_off" "$*"; }
ok()   { printf '   %s✓%s %s\n' "$c_ok" "$c_off" "$*"; }
warn() { printf '   %s!%s %s\n' "$c_warn" "$c_off" "$*" >&2; WARNINGS+=("$*"); }
die()  { printf '%sError:%s %s\n' "$c_err" "$c_off" "$*" >&2; exit 1; }
WARNINGS=()

run() {  # run a command (or print it in --dry-run)
    if (( DRY )); then printf '   %s$ %s%s\n' "$c_dim" "$*" "$c_off"; return 0; fi
    "$@"
}
root() { run sudo "$@"; }

ask() {  # ask <var> <question> <default>
    local __var="$1" q="$2" def="${3:-}" ans
    if (( YES )); then printf -v "$__var" '%s' "${!__var:-$def}"; return; fi
    read -r -p "   $q ${def:+[$def] }" ans || true
    printf -v "$__var" '%s' "${ans:-$def}"
}
ask_yn() {  # ask_yn <var> <question> <y|n>
    local __var="$1" q="$2" def="$3" ans hint
    [[ "$def" == y ]] && hint="Y/n" || hint="y/N"
    if [[ -n "${!__var:-}" ]]; then printf -v "$__var" '%s' "${!__var,,}"; return; fi  # preset in the environment
    if (( YES )); then printf -v "$__var" '%s' "$def"; return; fi
    read -r -p "   $q [$hint] " ans || true
    ans="${ans:-$def}"; ans="${ans,,}"
    [[ "$ans" == y* ]] && printf -v "$__var" y || printf -v "$__var" n
}
ask_secret() {  # ask_secret <var> <question>   (input hidden; env var of the same name wins)
    local __var="$1" q="$2" ans=""
    if [[ -n "${!__var:-}" ]] || (( YES )); then return; fi
    read -r -s -p "   $q (Enter to skip): " ans || true
    echo
    printf -v "$__var" '%s' "$ans"
}

pkgs() {  # the package names in packages/<group>.txt
    sed 's/#.*//' "$REPO/packages/$1.txt" | tr -s ' \t' '\n' | grep -v '^$' || true
}

# ── 0. checks ────────────────────────────────────────────────────────────
preflight() {
    step "Checking the system"
    [[ -f /etc/arch-release ]] || die "This installer is for Arch Linux."
    [[ $EUID -ne 0 ]] || die "Run it as your normal user, not root (it uses sudo when needed)."
    command -v sudo >/dev/null || die "sudo is missing: as root, run 'pacman -S sudo' and add yourself to the wheel group."
    curl -fsI --max-time 10 https://archlinux.org >/dev/null 2>&1 || die "No internet connection (try 'nmtui' or 'iwctl')."
    mkdir -p "$(dirname "$LOG")"
    if (( ! DRY )); then
        sudo -v || die "sudo didn't work."
        while true; do sudo -n true; sleep 50; kill -0 "$$" 2>/dev/null || exit; done 2>/dev/null &
    fi
    GPU_NVIDIA=n
    local dev  # (no lspci on a minimal install: read PCI ids directly; 0x10de = NVIDIA, class 0x03 = display)
    for dev in /sys/bus/pci/devices/*; do
        [[ "$(cat "$dev/vendor" 2>/dev/null)" == 0x10de && "$(cat "$dev/class" 2>/dev/null)" == 0x03* ]] && GPU_NVIDIA=y
    done
    CPU_UCODE=""
    grep -q GenuineIntel /proc/cpuinfo && CPU_UCODE=intel-ucode
    grep -q AuthenticAMD /proc/cpuinfo && CPU_UCODE=amd-ucode
    # another desktop already here? (GNOME, KDE, XFCE, i3, …) -> offer to install side by side
    local f name others=()
    for f in /usr/share/wayland-sessions/*.desktop /usr/share/xsessions/*.desktop; do
        [[ -f "$f" ]] || continue
        case "$(basename "$f")" in hyprland*|*uwsm*) continue ;; esac
        name="$(sed -n 's/^Name=//p' "$f" | head -1)"
        [[ -n "$name" ]] && others+=("$name")
    done
    (( ${#others[@]} )) && OTHER_DESKTOPS="$(printf '%s\n' "${others[@]}" | sort -u | paste -sd, - | sed 's/,/, /g')"
    CURRENT_DM="$(readlink /etc/systemd/system/display-manager.service 2>/dev/null || true)"
    CURRENT_DM="$(basename "${CURRENT_DM:-none}" .service)"; [[ $CURRENT_DM == none ]] && CURRENT_DM=""
    ok "Arch Linux, user $USER$( ((DRY)) && echo ', dry run: nothing will change')"
    [[ -n "$OTHER_DESKTOPS" ]] && ok "Already installed: $OTHER_DESKTOPS${CURRENT_DM:+ (login screen: $CURRENT_DM)}"
    ok "GPU: $([[ $GPU_NVIDIA == y ]] && echo NVIDIA || echo 'no NVIDIA (CPU builds)'), microcode: ${CPU_UCODE:-unknown}"
}

# ── 1. questions ─────────────────────────────────────────────────────────
questions() {
    step "A few questions first (then it runs on its own)"
    echo "   ${c_dim}Always installed: base tools, the Hyprland desktop, NEXUS.${c_off}"
    if [[ -n "$OTHER_DESKTOPS" ]]; then
        echo "   ${c_dim}You already have $OTHER_DESKTOPS. Side by side, it stays exactly as it is: Hyprland is"
        echo "   added as a separate session you pick on the login screen, with its own theme settings,"
        echo "   and your login screen, shell, default apps and audio settings are left alone.${c_off}"
        local side=y
        [[ -d "$HOME/.local/share/tide-island-cooked" ]] && side=n  # re-running on an ecosystem machine
        ask_yn COEXIST "Install Hyprland side by side and leave $OTHER_DESKTOPS untouched?" "$side"
    else
        COEXIST=n
    fi
    ask_yn WANT_APPS   "Everyday apps (browsers, LibreOffice, FreeCAD, VSCodium, Zoom, printing)?" y
    ask_yn WANT_DEV    "Development tools (Docker, Java, Clojure, cloudflared)?" y
    ask_yn WANT_GAMING "Gaming (Steam, Wine, Prism Launcher/Minecraft, Eden, ProtonUp)? Enables multilib." y
    ask_yn WANT_COSMIC "The COSMIC desktop as a second session?" n
    if [[ $GPU_NVIDIA == y ]]; then
        ask_yn WANT_NVIDIA "NVIDIA GPU found: install the driver, CUDA and GPU builds of the AI parts?" y
    else
        WANT_NVIDIA=n
    fi
    local keep=y; [[ $COEXIST == y ]] && keep=n  # side by side: shared things default to "leave it"
    if [[ $COEXIST == y && -n "$CURRENT_DM" && "$CURRENT_DM" != sddm ]]; then
        WANT_SDDM="${WANT_SDDM:-n}"
        [[ $WANT_SDDM == n ]] && echo "   ${c_dim}Keeping your $CURRENT_DM login screen; Hyprland shows up in its session list.${c_off}"
    elif [[ $COEXIST == y && "$CURRENT_DM" == sddm ]]; then
        ask_yn WANT_SDDM "Restyle your SDDM login screen with Nimbus (matches the lock screen)?" n
    else
        ask_yn WANT_SDDM "Use the Nimbus login screen (sets SDDM as the login manager)?" y
    fi
    if [[ -d /boot/grub ]] && command -v grub-mkconfig >/dev/null; then
        ask_yn WANT_GRUB_THEME "Use the Nimbus boot menu theme (GRUB)?" "$keep"
    else
        WANT_GRUB_THEME=n
    fi
    ask_yn WANT_FISH   "Make fish your login shell?" "$keep"
    ask_yn WANT_NEXUS  "Set up NEXUS (clones it from GitHub, builds whisper.cpp, downloads ~9 GB of models)?" y
    if [[ $WANT_NEXUS == y ]]; then
        ask_yn WANT_EXTRA_MODELS "Also download your other Ollama models (${EXTRA_MODELS[*]}, ~15 GB)?" n
        ask_yn WANT_PHONON "Use Phonon 2.5 speech recognition (offline, CPU, more accurate; ~2.4 GB)?" y
        ask_yn WANT_PHONE  "NEXUS phone app over Tailscale (installs tailscale and starts tailscaled at boot)?" y
    fi
    echo
    echo "   ${c_dim}Games and app data (Smash + Eden saves and keys, Wine prefix, Sober, Minecraft) come"
    echo "   from a drive made with ./backup-data.sh, never from GitHub.${c_off}"
    ask DATA_BACKUP "Folder with that backup (the drive, or its hypr-ecosystem-data folder; Enter = none):" "${DATA_BACKUP:-}"
    if [[ -n "$DATA_BACKUP" ]]; then
        [[ -d "$DATA_BACKUP/hypr-ecosystem-data" ]] && DATA_BACKUP="$DATA_BACKUP/hypr-ecosystem-data"
        [[ -d "$DATA_BACKUP" ]] || die "No backup at $DATA_BACKUP"
    fi

    if [[ $WANT_NEXUS == y ]]; then
        echo
        echo "   ${c_dim}NEXUS settings. Keys are stored only in ~/.config/nexus (readable by you alone),"
        echo "   never in this repo or in logs. Everything here can be changed later.${c_off}"
        ask NEXUS_CITY "Your city, for weather (e.g. London, UK; empty = ask later):" "${NEXUS_CITY:-}"
        ask_secret ELEVENLABS_API_KEY "ElevenLabs API key (the voice for both modes; without it local voices are used)"
        if [[ -n "${ELEVENLABS_API_KEY:-}" ]]; then
            ask ELEVENLABS_VOICE_ID "ElevenLabs voice ID for cute mode (normal mode uses Daniel):" "${ELEVENLABS_VOICE_ID:-StRtb6ay6TdEQrtx5ufA}"
        fi
        ask_secret NEXUS_CALENDAR_URL "Private iCal URL of your calendar (Google: Settings → Secret address in iCal format)"
        ask NEXUS_HASS_URL "Home Assistant URL (e.g. http://homeassistant.local:8123; empty = none):" "${NEXUS_HASS_URL:-}"
        if [[ -n "${NEXUS_HASS_URL:-}" ]]; then
            ask_secret NEXUS_HASS_TOKEN "Home Assistant long-lived access token"
        fi
    fi

    echo
    echo "   Summary:"
    [[ $COEXIST == y ]] && echo "     side by side with: $OTHER_DESKTOPS (left untouched)"
    echo "     apps=$WANT_APPS dev=$WANT_DEV gaming=$WANT_GAMING cosmic=$WANT_COSMIC nvidia=$WANT_NVIDIA"
    echo "     sddm=$WANT_SDDM grub-theme=$WANT_GRUB_THEME fish=$WANT_FISH data-backup=${DATA_BACKUP:-none}"
    echo "     nexus=$WANT_NEXUS${NEXUS_CITY:+ city=\"$NEXUS_CITY\"}" \
         "elevenlabs=$([[ -n "${ELEVENLABS_API_KEY:-}" ]] && echo yes || echo no)"
    local go=y
    ask_yn go "Start? This takes a while (mostly downloads)." y
    [[ $go == y ]] || die "Stopped; nothing was changed."
}

# ── 2. packages ──────────────────────────────────────────────────────────
pacman_retry() {  # pacman_retry <pacman args>: a stalled mirror shouldn't end the install
    local try
    for try in 1 2 3 4; do
        root pacman "$@" && return 0
        (( try < 4 )) || break
        warn "pacman hit a download problem (try $try of 4); retrying in $((try * 15)) s"
        sleep $((try * 15))
    done
    return 1
}

enable_multilib() {
    if grep -qE '^\[multilib\]' /etc/pacman.conf; then ok "multilib already enabled"; return; fi
    root cp /etc/pacman.conf "/etc/pacman.conf.bak-$STAMP"
    if grep -qE '^#\s*\[multilib\]' /etc/pacman.conf; then
        root sed -i '/^#\s*\[multilib\]/,/^#\s*Include/ s/^#\s*//' /etc/pacman.conf
    else
        printf '\n[multilib]\nInclude = /etc/pacman.d/mirrorlist\n' | root tee -a /etc/pacman.conf >/dev/null
    fi
    ok "Enabled multilib (backup: /etc/pacman.conf.bak-$STAMP)"
}

install_yay() {
    if command -v yay >/dev/null || command -v paru >/dev/null; then ok "AUR helper present"; return; fi
    local tmp; tmp="$(mktemp -d)"
    run git clone --depth 1 https://aur.archlinux.org/yay-bin.git "$tmp/yay-bin"
    (cd "$tmp/yay-bin" && run makepkg -si --noconfirm)
    rm -rf "$tmp"
    ok "Installed yay"
}

install_tide_island() {
    if [[ "$(pacman -Q tide-island 2>/dev/null | awk '{print $2}')" == "$TIDE_ISLAND_VERSION"-* ]]; then
        ok "tide-island $TIDE_ISLAND_VERSION present"
    else
        local tmp; tmp="$(mktemp -d)"
        run git clone -q https://aur.archlinux.org/tide-island.git "$tmp/tide-island"
        run git -C "$tmp/tide-island" checkout -q "$TIDE_ISLAND_AUR_COMMIT"
        (cd "$tmp/tide-island" && run makepkg -si --noconfirm --needed) \
            || warn "tide-island $TIDE_ISLAND_VERSION failed to build"
        rm -rf "$tmp"
        ok "tide-island $TIDE_ISLAND_VERSION (pinned for the island fork)"
    fi
    if ! grep -qE '^IgnorePkg.*\btide-island\b' /etc/pacman.conf; then
        if grep -qE '^IgnorePkg' /etc/pacman.conf; then
            root sed -i -E 's/^(IgnorePkg\s*=.*)$/\1 tide-island/' /etc/pacman.conf
        else
            root sed -i -E 's/^#\s*IgnorePkg\s*=.*$/IgnorePkg = tide-island/' /etc/pacman.conf
            grep -qE '^IgnorePkg' /etc/pacman.conf || root sed -i '/^\[options\]/a IgnorePkg = tide-island' /etc/pacman.conf
        fi
        ok "tide-island held at $TIDE_ISLAND_VERSION (IgnorePkg in /etc/pacman.conf)"
    fi
}

packages() {
    step "Packages"
    local groups=(base desktop nexus)
    [[ $WANT_NVIDIA == y ]] && groups+=(nvidia)
    [[ $WANT_APPS == y ]] && groups+=(apps)
    [[ $WANT_DEV == y ]] && groups+=(dev)
    [[ $WANT_GAMING == y ]] && groups+=(gaming)
    [[ $WANT_COSMIC == y ]] && groups+=(cosmic)
    [[ ${WANT_PHONE:-n} == y ]] && groups+=(phone)

    [[ $WANT_GAMING == y ]] && enable_multilib
    pacman_retry -Syu --noconfirm || die "Couldn't update the system (mirror trouble? try: sudo pacman -Syu)"

    local all=() g
    for g in "${groups[@]}"; do mapfile -t -O "${#all[@]}" all < <(pkgs "$g"); done
    [[ -n "$CPU_UCODE" ]] && all+=("$CPU_UCODE")
    if [[ $WANT_NVIDIA == y ]]; then  # DKMS needs the headers of every installed kernel
        local k
        for k in /usr/lib/modules/*/pkgbase; do [[ -f "$k" ]] && all+=("$(cat "$k")-headers"); done
    fi
    mapfile -t all < <(printf '%s\n' "${all[@]}" | sort -u)
    # TLP and power-profiles-daemon conflict: keep the TLP that's already managing power
    if pacman -Q tlp >/dev/null 2>&1; then
        mapfile -t all < <(printf '%s\n' "${all[@]}" | grep -vx power-profiles-daemon)
    fi

    # split into official-repo and AUR packages
    local repo_list repo=() aur=() p
    repo_list="$(pacman -Slq | sort -u)"
    for p in "${all[@]}"; do
        if grep -qxF "$p" <<<"$repo_list"; then repo+=("$p"); else aur+=("$p"); fi
    done
    ok "${#repo[@]} packages from the Arch repos, ${#aur[@]} from the AUR"
    # PulseAudio / JACK2 -> PipeWire. pipewire-pulse and pipewire-jack provide what their
    # add-ons (pulseaudio-bluetooth, …) were for, so those go too, right before the install.
    local swap=()
    mapfile -t swap < <(pacman -Qq 2>/dev/null | grep -xE 'pulseaudio(-.+)?|jack2(-.+)?' || true)
    if (( ${#swap[@]} )); then
        root pacman -Rdd --noconfirm "${swap[@]}"
        ok "replaced ${swap[*]} with PipeWire (works with every desktop)"
    fi
    # --ask 4: say yes when a package replaces a conflicting one
    pacman_retry -S --needed --noconfirm --ask 4 "${repo[@]}" \
        || die "Package download kept failing; check the connection or mirrors, then run ./install.sh again"

    if (( ${#aur[@]} )); then
        install_yay
        local helper; helper="$(command -v yay || command -v paru)"
        # one at a time, so one broken AUR package doesn't stop the rest; anything that fails
        # gets a second go at the end (it may need an AUR package that came later, e.g. bluej
        # needs java21-openjfx-bin)
        local failed=() pass
        for pass in 1 2; do
            if (( pass == 2 )); then (( ${#failed[@]} )) || break; aur=("${failed[@]}"); failed=(); fi
            for p in "${aur[@]}"; do
                # a -bin package counts as present if its source-built twin is installed
                if pacman -Q "$p" >/dev/null 2>&1 || pacman -Q "${p%-bin}" >/dev/null 2>&1; then continue; fi
                run "$helper" -S --needed --noconfirm --answerdiff None --answerclean None --removemake "$p" \
                    || failed+=("$p")
            done
        done
        for p in "${failed[@]}"; do warn "AUR package $p failed to build; install it later with: yay -S $p"; done
    fi
    install_tide_island
    ok "Packages done"
}

# ── 3. your files ────────────────────────────────────────────────────────
render() {  # render <src> <out>: copy, filling @HOME@ / @USER@ / @CITY@ in text files
    local city="${NEXUS_CITY%%,*}"
    if grep -qIE '@HOME@|@USER@|@CITY@' "$1" 2>/dev/null; then
        sed -e "s#@HOME@#$HOME#g" -e "s#@USER@#$(id -un)#g" -e "s#@CITY@#${city:-}#g" "$1" > "$2"
        chmod --reference="$1" "$2"
    else
        cp -a "$1" "$2"
    fi
}

shared_with_other_desktop() {  # files every desktop reads: left alone when side by side
    [[ $COEXIST == y ]] || return 1
    case "$1" in
        .config/gtk-3.0/*|.config/gtk-4.0/*|.config/xsettingsd/*|.config/mimeapps.list|\
        .config/pipewire/*|.config/systemd/*|.icons/default/*) return 0 ;;
    esac
    return 1
}

deploy_home() {
    step "Configs, island fork, wallpapers"
    local src rel dest tmp n=0 b=0
    tmp="$(mktemp)"
    while IFS= read -r -d '' src; do
        rel="${src#"$REPO/home/"}"
        shared_with_other_desktop "$rel" && continue
        dest="$HOME/$rel"
        render "$src" "$tmp"
        if [[ -e "$dest" ]] && cmp -s "$tmp" "$dest"; then continue; fi
        if [[ -e "$dest" ]]; then  # keep your version
            run mkdir -p "$(dirname "$BACKUP/$rel")"
            run cp -a "$dest" "$BACKUP/$rel"
            b=$((b + 1))
        fi
        run mkdir -p "$(dirname "$dest")"
        run cp "$tmp" "$dest"
        (( DRY )) || chmod --reference="$src" "$dest"
        n=$((n + 1))
    done < <(find "$REPO/home" -type f ! -name .symlinks -print0)
    rm -f "$tmp"
    local link target
    while IFS=$'\t' read -r link target; do
        [[ -n "$link" ]] || continue
        shared_with_other_desktop "$link" && continue
        target="${target//@HOME@/$HOME}"
        run mkdir -p "$(dirname "$HOME/$link")"
        if [[ -e "$HOME/$link" && ! -L "$HOME/$link" ]]; then
            run mkdir -p "$(dirname "$BACKUP/$link")"; run mv "$HOME/$link" "$BACKUP/$link"
        fi
        run ln -sfn "$target" "$HOME/$link"
    done < "$REPO/home/.symlinks"
    (( DRY )) || find "$HOME/.config/swaync/scripts" "$HOME/.local/share/tide-island-cooked/scripts" "$HOME/.local/share/tide-island-cooked/bin" \
        -type f \( -name '*.sh' -o -name '*.py' -o -perm -u+x \) -exec chmod +x {} + 2>/dev/null || true
    ok "$n files written$( ((b)) && echo ", $b of your old ones saved in $BACKUP")"

    # first login: set the wallpaper once if awww has none yet (fresh install)
    local auto="$HOME/.config/hypr/modules/autostart.lua"
    if [[ -f "$auto" ]] && ! grep -q 'ecosystem: first wallpaper' "$auto"; then
        run sed -i '/hl.exec_cmd("awww-daemon")/a\	hl.exec_cmd("sh -c '"'"'sleep 2; awww query | grep -q image || awww img ~/Pictures/Wallpapers/clouds-2.png'"'"'") -- ecosystem: first wallpaper' "$auto"
    fi
    # NVIDIA-only environment variables break other GPUs
    if [[ $WANT_NVIDIA != y && -f "$HOME/.config/hypr/modules/env.lua" ]]; then
        run sed -i -E 's/^(hl\.env\("(LIBVA_DRIVER_NAME|GBM_BACKEND)")/-- (no NVIDIA) \1/' "$HOME/.config/hypr/modules/env.lua"
    fi
    # side by side: Hyprland gets its own GTK settings database (DCONF_PROFILE), so themes
    # picked in Hyprland never change the other desktop, and vice versa
    local env_lua="$HOME/.config/hypr/modules/env.lua"
    if [[ $COEXIST == y && -f "$env_lua" ]] && ! grep -q 'ecosystem: side by side' "$env_lua"; then
        (( DRY )) || printf 'user-db:hyprland\n' > "$HOME/.config/hypr/dconf.profile"
        (( DRY )) || cat >> "$env_lua" <<EOF

-- ecosystem: side by side with $OTHER_DESKTOPS. Hyprland keeps its own theme settings.
hl.env("DCONF_PROFILE", "$HOME/.config/hypr/dconf.profile")
hl.env("GTK_THEME", "$GTK_THEME")
EOF
        ok "Hyprland has its own theme settings (your other desktop's are untouched)"
    fi
    run xdg-user-dirs-update
}

# ── 3b. look: GTK, icons, cursor, Prism theme, boot menu ───────────────────
appearance() {
    step "Themes (GTK, icons, cursor, Prism Launcher, boot menu)"
    if [[ ! -d "$HOME/.icons/$ICON_THEME" ]]; then  # too big for git: a release download of this repo
        local tmp; tmp="$(mktemp -d)"
        if run curl -fsSL -o "$tmp/$ICON_THEME.tar.zst" "https://github.com/$ECOSYSTEM_REPO/releases/download/assets/$ICON_THEME.tar.zst" \
            || run gh release download assets -R "$ECOSYSTEM_REPO" -p "$ICON_THEME.tar.zst" -D "$tmp"; then
            run mkdir -p "$HOME/.icons"
            run tar --zstd -xf "$tmp/$ICON_THEME.tar.zst" -C "$HOME/.icons"
            ok "Icon theme $ICON_THEME"
        else
            warn "couldn't download the $ICON_THEME icons (check the connection, then re-run)"
        fi
        rm -rf "$tmp"
    fi
    # GTK 3/4 read settings.ini (already in place); libadwaita and portals read gsettings
    if command -v gsettings >/dev/null; then
        local gs=(gsettings)
        [[ $COEXIST == y ]] && gs=(env "DCONF_PROFILE=$HOME/.config/hypr/dconf.profile" gsettings)
        run "${gs[@]}" set org.gnome.desktop.interface gtk-theme "$GTK_THEME" || true
        run "${gs[@]}" set org.gnome.desktop.interface icon-theme "$ICON_THEME" || true
        [[ $COEXIST == y ]] || run "${gs[@]}" set org.gnome.desktop.interface cursor-theme "$CURSOR_THEME" || true
        run "${gs[@]}" set org.gnome.desktop.interface color-scheme prefer-dark || true
    fi
    ok "GTK $GTK_THEME, icons $ICON_THEME, cursor $CURSOR_THEME"

    local cfg="$HOME/.local/share/PrismLauncher/prismlauncher.cfg"
    run mkdir -p "$(dirname "$cfg")"
    if (( ! DRY )); then
        [[ -f "$cfg" ]] || printf '[General]\n' > "$cfg"
        local key val
        for key in ApplicationTheme IconTheme; do
            [[ $key == ApplicationTheme ]] && val="$PRISM_THEME" || val="$PRISM_ICONS"
            if grep -q "^$key=" "$cfg"; then sed -i "s|^$key=.*|$key=$val|" "$cfg"
            else sed -i "/^\[General\]/a $key=$val" "$cfg"; fi
        done
    fi
    ok "Prism Launcher: $PRISM_THEME"

    if [[ $WANT_GRUB_THEME == y && -x "$NIMBUS/install.sh" ]]; then
        # Builds the theme from the wallpaper, backs up /etc/default/grub, runs grub-mkconfig.
        # On UKI-only systems (no initramfs in /boot) it also swaps 10_linux for themed UKI entries.
        if run bash "$NIMBUS/install.sh" --grub >>"$LOG" 2>&1; then ok "Nimbus boot menu (revert: $NIMBUS/install.sh --revert)"
        else warn "the Nimbus boot menu didn't install; see $LOG (your old /etc/default/grub is at /etc/default/grub.bak-nimbus-*)"; fi
    fi
}

# ── 3c. games: Sober, and your data from backup-data.sh ──────────────────
games_setup() {
    [[ $WANT_GAMING == y || -n "${DATA_BACKUP:-}" ]] || return 0
    step "Games and app data"
    if [[ $WANT_GAMING == y ]] && command -v flatpak >/dev/null; then
        root flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
        if root flatpak install -y --noninteractive flathub org.vinegarhq.Sober >>"$LOG" 2>&1; then ok "Sober (Roblox)"
        else warn "Sober didn't install; later: flatpak install flathub org.vinegarhq.Sober"; fi
    fi
    [[ -n "${DATA_BACKUP:-}" ]] || return 0
    local d="$DATA_BACKUP"
    restore() {  # restore <dir in backup> <destination> <label>
        [[ -d "$d/$1" ]] || return 0
        run mkdir -p "$2"
        if run rsync -a --info=progress2 --human-readable "$d/$1/" "$2/"; then ok "$3"; else warn "couldn't restore $3"; fi
    }
    restore switch-games "$HOME" "Switch games (Eden looks in your home folder)"
    restore eden "$HOME/.local/share/eden" "Eden saves, updates/DLC and keys"
    (( DRY )) || chmod -R go-rwx "$HOME/.local/share/eden/keys" 2>/dev/null || true
    restore smash-windows "$HOME/Super Smash Bros. Ultimate" "Smash (Windows build folder)"
    restore wine "$HOME/.wine" "Wine prefix"
    restore sober "$HOME/.var/app/org.vinegarhq.Sober" "Sober data and login"
    restore prism "$HOME/.local/share/PrismLauncher" "Minecraft instances, worlds and accounts"
}

# ── 4. system settings ───────────────────────────────────────────────────
system_setup() {
    step "Services and login screen"
    local svc
    local services=(bluetooth ollama) other_net=""
    pacman -Q power-profiles-daemon >/dev/null 2>&1 && services+=(power-profiles-daemon)
    for svc in systemd-networkd connman netctl; do
        systemctl is-enabled "$svc.service" >/dev/null 2>&1 && other_net="$svc"
    done
    if [[ -n "$other_net" ]]; then ok "keeping $other_net for networking"; else services+=(NetworkManager); fi
    for svc in "${services[@]}"; do
        if root systemctl enable "$svc.service" >/dev/null 2>&1; then ok "enabled $svc"; else warn "couldn't enable $svc"; fi
    done
    if [[ $WANT_APPS == y ]]; then root systemctl enable cups.socket >/dev/null 2>&1 || true; fi
    if [[ $WANT_DEV == y ]]; then
        root systemctl enable docker.service >/dev/null 2>&1 || true
        root usermod -aG docker "$USER" && ok "added you to the docker group (after the next login)"
    fi
    run systemctl --user enable pipewire.socket pipewire-pulse.socket wireplumber.service >/dev/null 2>&1 || true

    if [[ $WANT_SDDM == y ]]; then
        if run bash "$NIMBUS/install.sh" --sddm >>"$LOG" 2>&1; then ok "Nimbus login screen"
        else warn "the Nimbus login screen didn't install; see $LOG"; fi
        local current
        current="$(readlink /etc/systemd/system/display-manager.service 2>/dev/null || true)"
        if [[ -n "$current" && "$current" != *sddm* ]]; then
            root systemctl disable "$(basename "$current")" >/dev/null 2>&1 || true
            ok "replaced $(basename "$current" .service) with SDDM"
        fi
        root systemctl enable sddm.service >/dev/null 2>&1 && ok "SDDM is the login screen"
    fi

    if [[ $WANT_FISH == y && "$(getent passwd "$USER" | cut -d: -f7)" != */fish ]]; then
        root chsh -s /usr/bin/fish "$USER" && ok "fish is your login shell"
    fi
}

# ── 5. NEXUS ─────────────────────────────────────────────────────────────
write_secret() {  # write_secret <file> <value>: private file, value never echoed or logged
    local f="$1" v="$2"
    [[ -n "$v" ]] || return 0
    if (( DRY )); then printf '   %s(would write %s, mode 600)%s\n' "$c_dim" "$f" "$c_off"; return; fi
    mkdir -p "$(dirname "$f")"
    ( umask 077; printf '%s\n' "$v" > "$f" )
    chmod 600 "$f"
}

nexus_clone() {
    if [[ -d "$NEXUS_DIR/.git" ]]; then
        run git -C "$NEXUS_DIR" pull --ff-only || warn "couldn't update $NEXUS_DIR (local changes?)"
        return
    fi
    # public repo: a plain clone; private: needs a GitHub login with access to it
    if GIT_TERMINAL_PROMPT=0 run git clone "https://github.com/$NEXUS_REPO.git" "$NEXUS_DIR" 2>/dev/null; then return; fi
    if ! gh auth status >/dev/null 2>&1; then
        if (( YES )); then
            warn "couldn't clone NEXUS ($NEXUS_REPO is private): run 'gh auth login', then ./install.sh again"
            return 1
        fi
        echo "   NEXUS is in a private GitHub repo: log in to a GitHub account that has access (a browser code)."
        run gh auth login --hostname github.com --git-protocol https --web
        run gh auth setup-git
    fi
    run gh repo clone "$NEXUS_REPO" "$NEXUS_DIR" || { warn "couldn't clone $NEXUS_REPO (no access?)"; return 1; }
}

whisper_build() {
    local build="build" flags=(-DCMAKE_BUILD_TYPE=Release)
    if [[ $WANT_NVIDIA == y ]]; then
        build="build-cuda"
        flags+=(-DGGML_CUDA=ON)
        local cap
        cap="$(nvidia-smi --query-gpu=compute_cap --format=csv,noheader 2>/dev/null | head -1 | tr -d '.')"
        [[ -n "$cap" ]] && flags+=("-DCMAKE_CUDA_ARCHITECTURES=$cap")
        export PATH="/opt/cuda/bin:$PATH"
    fi
    WHISPER_BUILD="$build"
    if [[ -x "$WHISPER_DIR/$build/bin/whisper-cli" && -x "$WHISPER_DIR/$build/bin/whisper-server" ]]; then
        ok "whisper.cpp already built"; return
    fi
    [[ -d "$WHISPER_DIR/.git" ]] || run git clone --depth 1 https://github.com/ggml-org/whisper.cpp.git "$WHISPER_DIR"
    run cmake -S "$WHISPER_DIR" -B "$WHISPER_DIR/$build" "${flags[@]}"
    run cmake --build "$WHISPER_DIR/$build" -j "$(nproc)" --config Release --target whisper-cli whisper-server
    ok "whisper.cpp built ($build)"
}

download() {  # download <url> <dest> (skips files already there)
    [[ -s "$2" ]] && return 0
    run mkdir -p "$(dirname "$2")"
    run curl -fL --retry 3 -o "$2.part" "$1" && run mv "$2.part" "$2"
}

nexus_setup() {
    [[ $WANT_NEXUS == y ]] || return 0
    step "NEXUS"
    nexus_clone || return 0

    run uv venv --allow-existing --python /usr/bin/python3 "$NEXUS_DIR/.venv"
    run uv pip install --python "$NEXUS_DIR/.venv/bin/python" -e "${NEXUS_DIR}[dev,voice,ui,vision,companion,phone]"
    ok "Python environment ready"

    whisper_build
    for m in small.en-q5_1 base.en; do
        download "https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-$m.bin" "$WHISPER_DIR/models/ggml-$m.bin"
    done
    ok "Speech-recognition models"

    local voices="$HOME/.local/share/nexus/voices" hf="https://huggingface.co/rhasspy/piper-voices/resolve/main/en/en_GB/alan/medium"
    download "$hf/en_GB-alan-medium.onnx" "$voices/en_GB-alan-medium.onnx"
    download "$hf/en_GB-alan-medium.onnx.json" "$voices/en_GB-alan-medium.onnx.json"
    for f in kokoro-v1.0.onnx voices-v1.0.bin; do
        download "https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.0/$f" "$voices/kokoro/$f"
    done
    ok "Voices (Kitten downloads itself on first run)"

    root systemctl start ollama.service 2>/dev/null || warn "couldn't start Ollama now (it starts on the next boot)"
    if (( ! DRY )); then for _ in $(seq 30); do curl -fs http://127.0.0.1:11434/api/version >/dev/null && break; sleep 1; done; fi
    local models=("${OLLAMA_MODELS[@]}")
    [[ "${WANT_EXTRA_MODELS:-n}" == y ]] && models+=("${EXTRA_MODELS[@]}")
    for m in "${models[@]}"; do run ollama pull "$m" || warn "couldn't download $m; later: ollama pull $m"; done
    ok "Language models"

    # config: the template with your answers filled in
    local cfg="$HOME/.config/nexus/config.toml"
    run mkdir -p "$HOME/.config/nexus/secrets"
    run chmod 700 "$HOME/.config/nexus" "$HOME/.config/nexus/secrets"
    local engine=kitten normal_engine=kokoro
    if [[ -n "${ELEVENLABS_API_KEY:-}" || -s "$HOME/.config/nexus/secrets/elevenlabs.key" ]]; then
        engine=elevenlabs normal_engine=elevenlabs
    fi
    if [[ -f "$cfg" ]]; then
        ok "Kept your existing NEXUS config ($cfg)"
    elif (( ! DRY )); then
        sed -e "s#@LOCATION@#${NEXUS_CITY:-}#" -e "s#@ELEVENLABS_VOICE_ID@#${ELEVENLABS_VOICE_ID:-}#" \
            -e "s#@CUTE_ENGINE@#$engine#" -e "s#@NORMAL_ENGINE@#$normal_engine#" -e "s#@HOME@#$HOME#g" "$REPO/templates/nexus-config.toml" > "$cfg"
        [[ "$WHISPER_BUILD" == build-cuda ]] || sed -i "s#whisper.cpp/build-cuda/#whisper.cpp/$WHISPER_BUILD/#" "$cfg"
        if [[ -n "${NEXUS_HASS_URL:-}" ]]; then
            sed -i "/^\[companion\]/a home_assistant_url = \"$NEXUS_HASS_URL\"" "$cfg"
        fi
    fi
    write_secret "$HOME/.config/nexus/secrets/elevenlabs.key" "${ELEVENLABS_API_KEY:-}"
    write_secret "$HOME/.config/nexus/calendar-url" "${NEXUS_CALENDAR_URL:-}"
    write_secret "$HOME/.config/nexus/hass-token" "${NEXUS_HASS_TOKEN:-}"
    unset ELEVENLABS_API_KEY NEXUS_CALENDAR_URL NEXUS_HASS_TOKEN
    ok "NEXUS configured (cute mode voice: $engine)"

    if [[ "${WANT_PHONON:-n}" == y ]]; then
        run "$NEXUS_DIR/.venv/bin/nexus" --setup-phonon --yes || warn "Phonon didn't install; whisper.cpp is used. Later: nexus --setup-phonon"
    fi
    if [[ "${WANT_PHONE:-n}" == y ]]; then
        root systemctl enable --now tailscaled.service || warn "couldn't start tailscaled"
        root tailscale set --operator="$USER" 2>/dev/null || true   # lets NEXUS run `tailscale serve` without sudo
        ok "Tailscale installed. Next: sudo tailscale up (sign in), install Tailscale on the iPhone, then: nexus --setup-phone"
    fi

    if run "$NEXUS_DIR/.venv/bin/nexus" --diagnose >>"$LOG" 2>&1; then
        ok "NEXUS self-check passed"
    else
        warn "NEXUS self-check reported problems; see $LOG or run: ~/NEXUS/.venv/bin/nexus --diagnose"
    fi
}

# ── go ───────────────────────────────────────────────────────────────────
main() {
    preflight
    questions
    exec > >(tee -a "$LOG") 2>&1   # log from here on (after the secret questions)
    packages
    deploy_home
    games_setup
    appearance
    system_setup
    nexus_setup

    step "Done"
    if (( ${#WARNINGS[@]} )); then
        echo "   Things to look at:"; printf '     - %s\n' "${WARNINGS[@]}"
    fi
    cat <<EOF
   Log: $LOG
   $(if [[ $COEXIST == y ]]; then echo "Log out (or reboot) and pick \"Hyprland\" in the login screen's session menu. $OTHER_DESKTOPS is unchanged."; else echo "Reboot, pick \"Hyprland\" on the login screen, and you're home."; fi)
   Keys: SUPER+/ shows every keybind · SUPER+A NEXUS sidebar · SUPER+Space talk to NEXUS
   Phone: pair it in the KDE Connect app. Update this repo from a running system with ./sync.sh
EOF
}
main
