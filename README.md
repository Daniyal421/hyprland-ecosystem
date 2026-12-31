# hyprland-ecosystem

My whole Arch + Hyprland setup, installable on a fresh machine with one script:

- **Hyprland** (Lua config): binds, window rules, decorations, autostart
- **Lock screen**: hyprlock locks after 5 minutes away (hypridle), but never while a video
  plays. Under the clock: the song playing, or how long you've been away, new notifications,
  the weather and your next event. When you unlock, NEXUS says how long you were gone, what
  you missed and what you were doing
- **Tide island** (my customised fork) and **swaync** with its quick toggles
- **NEXUS**, the voice assistant: cloned from its own repo, with whisper.cpp built for
  the GPU and all the speech, voice and language models
- **Desktop audio bars**: liquid-glass bars across the bottom half of an empty desktop that
  move with whatever is playing (cava). They hide when a window is open and take their
  colours from the current wallpaper, re-tinting when it changes
- **EasyEffects** speaker preset (stops the laptop speakers tearing), PipeWire tweaks
- **Boot menu + login screen (Nimbus)**: my own GRUB and SDDM themes that match the lock
  screen: your wallpaper behind frosted glass, the same big clock and password pill, and
  accent colours taken from the wallpaper. **SUPER+SHIFT+W** (or "Nexus, sync my login
  screen") re-colours both after you change wallpaper
- **Themes, switched on at setup**: Colloid-Dark (GTK 3/4), Vivid-Glassy-Dark icons, Ore UI
  for Prism Launcher
- Wallpapers, fonts, Qt theming, kitty, fish + starship, fastfetch, btop, cava, mpv, Thunar,
  app shortcuts
- **Games**: Steam, Wine, Eden, Prism Launcher, Sober (Roblox, from Flathub), and your games
  and saves restored from your own drive (see below)
- All my apps, in groups you can pick: everyday apps, development, gaming, COSMIC

## Screenshots

Everything below is from this setup running on a laptop (1920×1080), wallpaper `clouds-2.png`. A few personal details (Wi-Fi name, city, username, local IP) are blurred.

### Desktop and audio bars

The liquid-glass bars appear only on an empty workspace and take their colours from the wallpaper.

| | |
|---|---|
| <img src="docs/screenshots/desktop-audio-bars.webp" alt="Empty desktop: bars moving with the music"> | <img src="docs/screenshots/desktop-with-window.webp" alt="A window open: the bars fade away"> |
| *Empty desktop: bars moving with the music* | *A window open: the bars fade away* |
| <img src="docs/screenshots/audio-bars-light-wallpaper.webp" alt="Light wallpaper: deep teal glass, dark rims"> | <img src="docs/screenshots/audio-bars-dark-wallpaper.webp" alt="Dark blue wallpaper: warm amber glass"> |
| *Light wallpaper: deep teal glass, dark rims* | *Dark blue wallpaper: warm amber glass* |

### Tide island

| | |
|---|---|
| <img src="docs/screenshots/island-pill.webp" alt="Resting pill: weather, clock, music"> | <img src="docs/screenshots/island-status-strip.webp" alt="Status strip: CPU, RAM, music, volume, weather, battery"> |
| *Resting pill: weather, clock, music* | *Status strip: CPU, RAM, music, volume, weather, battery* |
| <img src="docs/screenshots/island-now-playing.webp" alt="Now playing"> | <img src="docs/screenshots/island-player.webp" alt="Player with album art and controls"> |
| *Now playing* | *Player with album art and controls* |
| <img src="docs/screenshots/island-timer.webp" alt="Timer"> | <img src="docs/screenshots/island-weather.webp" alt="Weather"> |
| *Timer* | *Weather* |
| <img src="docs/screenshots/island-calendar.webp" alt="Calendar"> | <img src="docs/screenshots/island-control-centre.webp" alt="Control centre: Wi-Fi, Bluetooth, display, sound"> |
| *Calendar* | *Control centre: Wi-Fi, Bluetooth, display, sound* |
| <img src="docs/screenshots/island-power-menu.webp" alt="Power menu"> | <img src="docs/screenshots/island-notification-history.webp" alt="Notification history"> |
| *Power menu* | *Notification history* |
| <img src="docs/screenshots/island-wallpaper-picker.webp" alt="Wallpaper picker"> | <img src="docs/screenshots/island-app-launcher.webp" alt="App launcher"> |
| *Wallpaper picker* | *App launcher* |
| <img src="docs/screenshots/island-file-shelf.webp" alt="File shelf (drop files here)"> | <img src="docs/screenshots/workspace-overview.webp" alt="Workspace overview (SUPER+Tab)"> |
| *File shelf (drop files here)* | *Workspace overview (SUPER+Tab)* |
| <img src="docs/screenshots/island-clipboard.webp" alt="Clipboard history (SUPER+V)"> | <img src="docs/screenshots/island-clipboard-preview.webp" alt="Clipboard: image preview"> |
| *Clipboard history (SUPER+V)* | *Clipboard: image preview* |
| <img src="docs/screenshots/osd-volume.webp" alt="Volume change"> | <img src="docs/screenshots/osd-brightness.webp" alt="Brightness change"> |
| *Volume change* | *Brightness change* |

### Notifications (swaync)

| | |
|---|---|
| <img src="docs/screenshots/notification-popup.webp" alt="A notification arriving"> | <img src="docs/screenshots/swaync-control-centre.webp" alt="swaync panel: toggles, media, sliders, history"> |
| *A notification arriving* | *swaync panel: toggles, media, sliders, history* |

### NEXUS

| | |
|---|---|
| <img src="docs/screenshots/nexus-chat.webp" alt="Sidebar: chat"> | <img src="docs/screenshots/nexus-commands.webp" alt="Sidebar: things you can say"> |
| *Sidebar: chat* | *Sidebar: things you can say* |
| <img src="docs/screenshots/nexus-settings.webp" alt="Sidebar: settings and model picker"> | <img src="docs/screenshots/keybind-viewer.webp" alt="Keybind viewer (SUPER + /)"> |
| *Sidebar: settings and model picker* | *Keybind viewer (SUPER + /)* |

**Phone app and Away mode.** Asked during install: NEXUS's iPhone app over Tailscale (installs
`tailscale`; then `sudo tailscale up` and `nexus --setup-phone`), and Phonon 2.5 offline speech
recognition. `SUPER + ALT + A` puts the laptop in Away mode: power-saver, screen off and locked,
NEXUS and its agents still working for your phone. The lock screen line shows it. Unlock to come
back. See NEXUS's [docs/PHONE.md](https://github.com/Daniyal421/NEXUS/blob/master/docs/PHONE.md).

**Give it another name.** Say "call yourself Friday" (or run `nexus --rename Friday --also Fri,Jay`).
It introduces itself by the new name, wakes to it, and the sidebar shows it. "also answer to Jay"
and "stop answering to Jay" manage extra names.

### Lock screen, login screen, boot menu

| | |
|---|---|
| <img src="docs/screenshots/lock-screen.webp" alt="Lock screen (hyprlock) with the song playing"> | <img src="docs/screenshots/login-idle.webp" alt="Login screen (Nimbus SDDM)"> |
| *Lock screen (hyprlock) with the song playing* | *Login screen (Nimbus SDDM)* |
| <img src="docs/screenshots/login-typing.webp" alt="Login: typing the password"> | <img src="docs/screenshots/login-wrong-password.webp" alt="Login: wrong password"> |
| *Login: typing the password* | *Login: wrong password* |
| <img src="docs/screenshots/login-caps-lock.webp" alt="Login: caps lock warning"> | <img src="docs/screenshots/login-session-menu.webp" alt="Login: session picker"> |
| *Login: caps lock warning* | *Login: session picker* |
| <img src="docs/screenshots/boot-menu.webp" alt="Boot menu (Nimbus GRUB) counting down"> | <img src="docs/screenshots/boot-menu-selected.webp" alt="Boot menu: another entry selected"> |
| *Boot menu (Nimbus GRUB) counting down* | *Boot menu: another entry selected* |

The login screens are rendered from the real theme offscreen with Qt. The boot menus are laid out from the theme's own `theme.txt`, artwork and fonts, since GRUB can't be captured from a running system.

### Apps

| | |
|---|---|
| <img src="docs/screenshots/btop.webp" alt="btop"> | <img src="docs/screenshots/thunar.webp" alt="Thunar with the Colloid-Dark theme"> |
| *btop* | *Thunar with the Colloid-Dark theme* |

## Install on a fresh machine

1. Run `archinstall`. Pick the **minimal** profile (or Hyprland), **NetworkManager** for
   networking, and create your user with **sudo** (wheel). Reboot and log in on the console.
2. Then:

   ```bash
   sudo pacman -S --needed git
   git clone https://github.com/Daniyal421/hyprland-ecosystem
   cd hyprland-ecosystem
   ./install.sh
   ```

3. Answer the questions (app groups, your city, API keys, where your data backup is), wait,
   then `reboot` and pick **Hyprland** on the login screen.

Everything is asked up front; after that it runs on its own. A full install downloads
roughly 15 GB (CUDA and the AI models are most of it).

## Already have a desktop? (GNOME, KDE Plasma, XFCE, Cinnamon, i3, Sway…)

Same steps: clone the repo and run `./install.sh` from a terminal in your current desktop.
The script notices the desktop you already have and offers to install Hyprland **side by
side** (the default). Hyprland becomes a separate session; your desktop stays as it was:

| | Side by side |
|---|---|
| Login screen | Yours is kept (GDM, SDDM, LightDM…). Pick **Hyprland** in its session menu. With no login screen at all, SDDM with Nimbus is offered |
| Themes | Hyprland gets its own GTK settings database, so its dark theme and icons never change your other desktop's look, and your desktop's settings don't leak into Hyprland |
| Shared config files | GTK 3/4 settings, the default cursor, default apps (`mimeapps.list`) and PipeWire tweaks are **not** touched |
| Shell, boot menu | fish and the GRUB theme are asked with "no" as the default |
| Services | An existing network setup (systemd-networkd, connman, netctl) and TLP are kept |
| Audio | PipeWire is required; if you're on PulseAudio it's swapped for `pipewire-pulse`, which every desktop works with |

NEXUS, the island, swaync and the rest start only inside the Hyprland session.
To go back, log out and pick your old desktop. Files that were replaced anyway are in
`~/.ecosystem-backup/<date>/`.

### API keys

`install.sh` asks for these (input is hidden; press Enter to skip any of them):

| Asked for | Stored in (mode 600, never in git) | Used for |
|---|---|---|
| ElevenLabs API key + voice ID | `~/.config/nexus/secrets/elevenlabs.key` | NEXUS's cute-mode voice. Skipped = a local voice (Kitten) |
| Calendar iCal URL | `~/.config/nexus/calendar-url` | "What's on today?", reminders before events |
| Home Assistant URL + token | `~/.config/nexus/config.toml` + `~/.config/nexus/hass-token` | Smart-home control |

For an unattended install, set them in the environment instead (see `./install.sh --help`):

```bash
WANT_GAMING=n NEXUS_CITY="London, UK" ELEVENLABS_API_KEY=... ./install.sh --yes
```

### Options

```text
./install.sh             interactive
./install.sh --yes       defaults, no questions (keys from the environment)
./install.sh --dry-run   print every step, change nothing
```

Re-running is safe: packages are `--needed`, an existing NEXUS config is kept, and any
file of yours it would overwrite is copied to `~/.ecosystem-backup/<date>/` first.

## Games and app data (Smash, Wine, Sober, Minecraft)

These are far too big for git, and game files, emulator keys, saves and app logins must
never go to GitHub, so they travel on your own drive instead:

```bash
# on the old system, with a drive plugged in (about 55 GB):
./backup-data.sh --dry-run /run/media/$USER/MyDrive   # what it would copy, with sizes
./backup-data.sh /run/media/$USER/MyDrive
```

| Backed up | From |
|---|---|
| Switch games (`.nsp`/`.xci`) | Eden's game folders (your home folder) |
| Eden saves, installed updates/DLC, keys, shaders | `~/.local/share/eden` |
| The Smash Windows build folder | `~/Super Smash Bros. Ultimate` |
| Wine prefix (The Complex - Expedition, …) | `~/.wine` |
| Sober (Roblox) data and login | `~/.var/app/org.vinegarhq.Sober` |
| Minecraft instances, worlds, Java, accounts | `~/.local/share/PrismLauncher` |

On the new system, plug the drive in and give `install.sh` its path when it asks (or set
`DATA_BACKUP=/run/media/$USER/MyDrive`). Everything goes back where it was; Eden's config
already points at the games, and Prism opens with the Ore UI theme. With `rsync` installed
later backups copy only what changed. Keep the drive private: it holds your keys and logins.

## What the script does

1. Checks it's Arch, you're not root, and there's internet. Detects an NVIDIA GPU, the CPU
   microcode, and any desktop you already have (then offers side-by-side mode, see above).
2. Packages from `packages/*.txt`: `base`, `desktop` and `nexus` always; `nvidia` when
   there's an NVIDIA GPU (driver, CUDA, kernel headers); `apps`, `dev`, `gaming` (enables
   multilib) and `cosmic` if you say yes. Official packages go through pacman, the rest
   through yay (installed if missing). One failing AUR package doesn't stop the rest.
3. Copies `home/` into your home, filling in your home path and city, and recreates the
   symlinks listed in `home/.symlinks` (e.g. GTK 4 pointing at the theme).
4. Turns the themes on: downloads the icon theme (a release file of this repo), sets GTK,
   icons and cursor through gsettings, sets Prism's Ore UI theme, and builds the Nimbus GRUB
   theme from your wallpaper (backs up `/etc/default/grub`, then runs `grub-mkconfig`). If the
   machine boots unified kernel images only (no initramfs in `/boot`), it also replaces GRUB's
   `10_linux` entries, which can't boot there, with themed UKI entries.
5. Installs Sober from Flathub and restores your games and app data from the backup drive.
6. Enables NetworkManager, Bluetooth, power profiles, Ollama, SDDM with the Nimbus login
   screen; optionally CUPS, Docker, fish as your shell.
7. NEXUS: clones it, makes its Python environment, builds whisper.cpp (CUDA on NVIDIA),
   downloads the whisper, Piper and Kokoro models and the Ollama models
   (`qwen3:4b-instruct`, `qwen2.5-coder:3b`, `nomic-embed-text`, `gemma3:4b`), writes
   its config, and runs its self-check. Optionally also your other Ollama models.

## Not included (on purpose)

- API keys, tokens and passwords (typed in at setup instead)
- Browser profiles and logins, KDE Connect pairing keys, the GitHub login
- NEXUS's memory database (its notes about me) and NEXUS's own browser profile
- Games, ROMs, emulator keys, saves, Wine/Sober/Minecraft data (they go on your drive, see above)
- Steam libraries (Steam re-downloads games), browser data
- The kernel and bootloader (archinstall handles those)

## Repo layout

| Path | What's in it |
|---|---|
| `install.sh` | The installer |
| `sync.sh` | Copies the live setup back into the repo (`--assets` re-uploads the icon theme) |
| `backup-data.sh` | Copies games and app data to your own drive |
| `packages/*.txt` | Package groups (official and AUR mixed; the installer sorts them) |
| `home/` | Copied into `~`: `.config/` (Hyprland, swaync, kitty, fish, island settings…), `.local/share/` (island fork, EasyEffects presets), `Pictures/Wallpapers/` |
| `home/.local/share/nimbus-boot` | Nimbus GRUB + SDDM theme source; `install.sh` there builds it from the wallpaper (`--sync` re-colours, `--revert` undoes) |
| `home/.symlinks` | Symlinks to recreate (path, then target) |
| Release `assets` | `Vivid-Glassy-Dark-Icons.tar.zst` (too big for git) |
| `templates/nexus-config.toml` | NEXUS's config, filled in with your answers |
| `KEYBINDS.md` | Every keybind (generated by `sync.sh`) |
| `THIRD-PARTY.md`, `licenses/` | Credits and licences for the themes and the island fork |

## If something goes wrong

- Everything after the questions is logged to `~/.cache/ecosystem-install-<date>.log`.
- Problems that didn't stop the install (an AUR package that failed to build, a model that
  didn't download) are listed again at the end, each with the command to finish it by hand.
- Fix the cause and run `./install.sh` again: finished steps are skipped.
- Your previous versions of any replaced files are in `~/.ecosystem-backup/<date>/`.

## Keeping it up to date

After changing something on the running system:

```bash
cd ~/hyprland-ecosystem
./sync.sh               # copies the live configs in, strips secrets and personal paths
./sync.sh --packages    # also lists installed packages that aren't in any list yet
git add -A && git commit -m "…" && git push
```

`sync.sh` refuses to finish if anything looks like an API key or private key.

## Machine-specific bits

- `hypr/modules/monitors.lua` sets `eDP-1` to 1920x1080@144; other screens use their defaults.
- The EasyEffects preset auto-loads only on this laptop's speaker output (Realtek ALC256).
- The NVIDIA environment variables in `env.lua` are commented out on machines without NVIDIA.
- `tide-island` is pinned to 1.0.39 (the island fork is built on it) and added to `IgnorePkg` in
  `/etc/pacman.conf` so updates don't break the island. To move to a newer one, the fork needs
  re-basing first.

## Keys

Press **`SUPER + /`** (or `SUPER + F1`) for a searchable list of every keybind and what it
does. It's read live from `binds.lua`, so it stays right when you change a bind. The same
list is in [KEYBINDS.md](KEYBINDS.md). The ones to know first: `SUPER+A` NEXUS sidebar,
`SUPER+Space` talk to NEXUS, `SUPER+D` app launcher, `SUPER+Enter` terminal.
