#!/usr/bin/env bash
# The whole desktop in one go, on a fresh Arch install (archinstall "minimal" or a bare
# Hyprland one): packages, Hyprland config, the Tide island fork, swaync, EasyEffects
# speaker preset, the SilentSDDM login screen, wallpapers, and NEXUS with its voice and
# language models. Asks every question first, then runs unattended.
#
#   ./install.sh              interactive
#   ./install.sh --yes        accept the defaults (API keys can come from the environment)
#   ./install.sh --dry-run    show what would happen, change nothing
#   ./install.sh --help
#
# Unattended: WANT_APPS WANT_DEV WANT_GAMING WANT_COSMIC WANT_NVIDIA WANT_SDDM WANT_FISH
# WANT_NEXUS (y/n), NEXUS_CITY, ELEVENLABS_API_KEY, ELEVENLABS_VOICE_ID, NEXUS_CALENDAR_URL,
# NEXUS_HASS_URL, NEXUS_HASS_TOKEN can be set in the environment.
#
# Safe to re-run: packages are --needed, and any of your files it would overwrite are
# moved to ~/.ecosystem-backup/<date>/ first.
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
NEXUS_REPO="${NEXUS_REPO:-Daniyal421/NEXUS}"
NEXUS_DIR="$HOME/NEXUS"
WHISPER_DIR="$HOME/whisper.cpp"
SILENT_SDDM_COMMIT="0dc4386"
# The island fork (home/.local/share/tide-island-cooked) is built on tide-island 1.0.39; newer
# releases change the C++ plugin under it. Pinned to that AUR commit and held back from updates.
TIDE_ISLAND_VERSION="1.0.39"
TIDE_ISLAND_AUR_COMMIT="0f81e93"
OLLAMA_MODELS=(qwen3:4b-instruct qwen2.5-coder:3b nomic-embed-text gemma3:4b)
STAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP="$HOME/.ecosystem-backup/$STAMP"
LOG="$HOME/.cache/ecosystem-install-$STAMP.log"

YES=0 DRY=0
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
    ok "Arch Linux, user $USER$( ((DRY)) && echo ', dry run: nothing will change')"
    ok "GPU: $([[ $GPU_NVIDIA == y ]] && echo NVIDIA || echo 'no NVIDIA (CPU builds)'), microcode: ${CPU_UCODE:-unknown}"
}

# ── 1. questions ─────────────────────────────────────────────────────────
questions() {
    step "A few questions first (then it runs on its own)"
    echo "   ${c_dim}Always installed: base tools, the Hyprland desktop, NEXUS.${c_off}"
    ask_yn WANT_APPS   "Everyday apps (browsers, LibreOffice, FreeCAD, VSCodium, Zoom, printing)?" y
    ask_yn WANT_DEV    "Development tools (Docker, Java, Clojure, cloudflared)?" y
    ask_yn WANT_GAMING "Gaming (Steam, Wine, Prism Launcher/Minecraft, Eden, ProtonUp)? Enables multilib." y
    ask_yn WANT_COSMIC "The COSMIC desktop as a second session?" n
    if [[ $GPU_NVIDIA == y ]]; then
        ask_yn WANT_NVIDIA "NVIDIA GPU found: install the driver, CUDA and GPU builds of the AI parts?" y
    else
        WANT_NVIDIA=n
    fi
    ask_yn WANT_SDDM   "Use the SilentSDDM login screen (sets SDDM as the login manager)?" y
    ask_yn WANT_FISH   "Make fish your login shell?" y
    ask_yn WANT_NEXUS  "Set up NEXUS (clones it from GitHub, builds whisper.cpp, downloads ~9 GB of models)?" y

    if [[ $WANT_NEXUS == y ]]; then
        echo
        echo "   ${c_dim}NEXUS settings. Keys are stored only in ~/.config/nexus (readable by you alone),"
        echo "   never in this repo or in logs. Everything here can be changed later.${c_off}"
        ask NEXUS_CITY "Your city, for weather (e.g. Kolkata, India; empty = ask later):" "${NEXUS_CITY:-}"
        ask_secret ELEVENLABS_API_KEY "ElevenLabs API key (the cute voice; without it a local voice is used)"
        if [[ -n "${ELEVENLABS_API_KEY:-}" ]]; then
            ask ELEVENLABS_VOICE_ID "ElevenLabs voice ID:" "${ELEVENLABS_VOICE_ID:-StRtb6ay6TdEQrtx5ufA}"
        fi
        ask_secret NEXUS_CALENDAR_URL "Private iCal URL of your calendar (Google: Settings → Secret address in iCal format)"
        ask NEXUS_HASS_URL "Home Assistant URL (e.g. http://homeassistant.local:8123; empty = none):" "${NEXUS_HASS_URL:-}"
        if [[ -n "${NEXUS_HASS_URL:-}" ]]; then
            ask_secret NEXUS_HASS_TOKEN "Home Assistant long-lived access token"
        fi
    fi

    echo
    echo "   Summary:"
    echo "     apps=$WANT_APPS dev=$WANT_DEV gaming=$WANT_GAMING cosmic=$WANT_COSMIC nvidia=$WANT_NVIDIA"
    echo "     sddm=$WANT_SDDM fish=$WANT_FISH nexus=$WANT_NEXUS${NEXUS_CITY:+ city=\"$NEXUS_CITY\"}" \
         "elevenlabs=$([[ -n "${ELEVENLABS_API_KEY:-}" ]] && echo yes || echo no)"
    local go=y
    ask_yn go "Start? This takes a while (mostly downloads)." y
    [[ $go == y ]] || die "Stopped; nothing was changed."
}

# ── 2. packages ──────────────────────────────────────────────────────────
enable_multilib() {
    if grep -qE '^\[multilib\]' /etc/pacman.conf; then ok "multilib already enabled"; return; fi
    root cp /etc/pacman.conf "/etc/pacman.conf.bak-$STAMP"
    root sed -i '/^#\[multilib\]/,/^#Include/ s/^#//' /etc/pacman.conf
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

    [[ $WANT_GAMING == y ]] && enable_multilib
    root pacman -Syu --noconfirm

    local all=() g
    for g in "${groups[@]}"; do mapfile -t -O "${#all[@]}" all < <(pkgs "$g"); done
    [[ -n "$CPU_UCODE" ]] && all+=("$CPU_UCODE")
    if [[ $WANT_NVIDIA == y ]]; then  # DKMS needs the headers of every installed kernel
        local k
        for k in /usr/lib/modules/*/pkgbase; do [[ -f "$k" ]] && all+=("$(cat "$k")-headers"); done
    fi
    mapfile -t all < <(printf '%s\n' "${all[@]}" | sort -u)

    # split into official-repo and AUR packages
    local repo_list repo=() aur=() p
    repo_list="$(pacman -Slq | sort -u)"
    for p in "${all[@]}"; do
        if grep -qxF "$p" <<<"$repo_list"; then repo+=("$p"); else aur+=("$p"); fi
    done
    ok "${#repo[@]} packages from the Arch repos, ${#aur[@]} from the AUR"
    root pacman -S --needed --noconfirm "${repo[@]}"

    if (( ${#aur[@]} )); then
        install_yay
        local helper; helper="$(command -v yay || command -v paru)"
        # one at a time, so one broken AUR package doesn't stop the rest
        for p in "${aur[@]}"; do
            if pacman -Q "$p" >/dev/null 2>&1; then continue; fi
            run "$helper" -S --needed --noconfirm --answerdiff None --answerclean None --removemake "$p" \
                || warn "AUR package $p failed to build; install it later with: yay -S $p"
        done
    fi
    install_tide_island
    ok "Packages done"
}

# ── 3. your files ────────────────────────────────────────────────────────
render() {  # render <src> <out>: copy, filling @HOME@ / @CITY@ in text files
    local city="${NEXUS_CITY%%,*}"
    if grep -qIE '@HOME@|@CITY@' "$1" 2>/dev/null; then
        sed -e "s#@HOME@#$HOME#g" -e "s#@CITY@#${city:-}#g" "$1" > "$2"
        chmod --reference="$1" "$2"
    else
        cp -a "$1" "$2"
    fi
}

deploy_home() {
    step "Configs, island fork, wallpapers"
    local src rel dest tmp n=0 b=0
    tmp="$(mktemp)"
    while IFS= read -r -d '' src; do
        rel="${src#"$REPO/home/"}"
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
    done < <(find "$REPO/home" -type f -print0)
    rm -f "$tmp"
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
    run xdg-user-dirs-update
}

# ── 4. system settings ───────────────────────────────────────────────────
system_setup() {
    step "Services and login screen"
    local svc
    for svc in NetworkManager bluetooth power-profiles-daemon ollama; do
        if root systemctl enable "$svc.service" >/dev/null 2>&1; then ok "enabled $svc"; else warn "couldn't enable $svc"; fi
    done
    if [[ $WANT_APPS == y ]]; then root systemctl enable cups.socket >/dev/null 2>&1 || true; fi
    if [[ $WANT_DEV == y ]]; then
        root systemctl enable docker.service >/dev/null 2>&1 || true
        root usermod -aG docker "$USER" && ok "added you to the docker group (after the next login)"
    fi
    run systemctl --user enable pipewire.socket pipewire-pulse.socket wireplumber.service >/dev/null 2>&1 || true

    if [[ $WANT_SDDM == y ]]; then
        if [[ ! -d /usr/share/sddm/themes/silent ]]; then
            local tmp; tmp="$(mktemp -d)"
            run git clone https://github.com/uiriansan/SilentSDDM.git "$tmp/silent"
            run git -C "$tmp/silent" checkout -q "$SILENT_SDDM_COMMIT"
            root cp -r "$tmp/silent" /usr/share/sddm/themes/silent
            rm -rf "$tmp"
            ok "SilentSDDM theme installed"
        fi
        [[ -f /etc/sddm.conf ]] && root cp /etc/sddm.conf "/etc/sddm.conf.bak-$STAMP"
        root cp "$REPO/system/sddm.conf" /etc/sddm.conf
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
    if ! gh auth status >/dev/null 2>&1; then
        echo "   NEXUS lives in a private GitHub repo: log in to GitHub (a browser code)."
        run gh auth login --hostname github.com --git-protocol https --web
        run gh auth setup-git
    fi
    run gh repo clone "$NEXUS_REPO" "$NEXUS_DIR"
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
    nexus_clone

    run uv venv --allow-existing --python /usr/bin/python3 "$NEXUS_DIR/.venv"
    run uv pip install --python "$NEXUS_DIR/.venv/bin/python" -e "${NEXUS_DIR}[dev,voice,ui,vision,companion]"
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

    root systemctl start ollama.service
    if (( ! DRY )); then for _ in $(seq 30); do curl -fs http://127.0.0.1:11434/api/version >/dev/null && break; sleep 1; done; fi
    for m in "${OLLAMA_MODELS[@]}"; do run ollama pull "$m" || warn "couldn't download $m; later: ollama pull $m"; done
    ok "Language models"

    # config: the template with your answers filled in
    local cfg="$HOME/.config/nexus/config.toml"
    run mkdir -p "$HOME/.config/nexus/secrets"
    run chmod 700 "$HOME/.config/nexus" "$HOME/.config/nexus/secrets"
    local engine=kitten
    [[ -n "${ELEVENLABS_API_KEY:-}" || -s "$HOME/.config/nexus/secrets/elevenlabs.key" ]] && engine=elevenlabs
    if [[ -f "$cfg" ]]; then
        ok "Kept your existing NEXUS config ($cfg)"
    elif (( ! DRY )); then
        sed -e "s#@LOCATION@#${NEXUS_CITY:-}#" -e "s#@ELEVENLABS_VOICE_ID@#${ELEVENLABS_VOICE_ID:-}#" \
            -e "s#@CUTE_ENGINE@#$engine#" -e "s#@HOME@#$HOME#g" "$REPO/templates/nexus-config.toml" > "$cfg"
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
    system_setup
    nexus_setup

    step "Done"
    if (( ${#WARNINGS[@]} )); then
        echo "   Things to look at:"; printf '     - %s\n' "${WARNINGS[@]}"
    fi
    cat <<EOF
   Log: $LOG
   Reboot, pick "Hyprland" on the login screen, and you're home.
   Keys: SUPER+A NEXUS sidebar · SUPER+SHIFT+B peek at NEXUS's browser · see ~/.config/hypr/modules/binds.lua
   Phone: pair it in the KDE Connect app. Update this repo from a running system with ./sync.sh
EOF
}
main
