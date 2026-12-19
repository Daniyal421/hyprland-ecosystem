# hyprland-ecosystem

My whole Arch + Hyprland setup, installable on a fresh machine with one script:

- **Hyprland** (Lua config): binds, window rules, decorations, autostart, hyprlock
- **Tide island** (my customised fork) and **swaync** with its quick toggles
- **NEXUS**, the voice assistant: cloned from its own repo, with whisper.cpp built for
  the GPU and all the speech, voice and language models
- **EasyEffects** speaker preset (stops the laptop speakers tearing), PipeWire tweaks
- **SilentSDDM** login screen, wallpapers, fonts, GTK/Qt theming, kitty, fish + starship,
  fastfetch, btop, cava, mpv, Thunar
- All my apps, in groups you can pick: everyday apps, development, gaming, COSMIC

## Install on a fresh machine

1. Run `archinstall`. Pick the **minimal** profile (or Hyprland), **NetworkManager** for
   networking, and create your user with **sudo** (wheel). Reboot and log in on the console.
2. Then:

   ```bash
   sudo pacman -S --needed git github-cli
   gh auth login                    # this repo and NEXUS are private
   gh repo clone Daniyal421/hyprland-ecosystem
   cd hyprland-ecosystem
   ./install.sh
   ```

3. Answer the questions (app groups, your city, API keys), wait, then `reboot` and pick
   **Hyprland** on the login screen.

Everything is asked up front; after that it runs on its own. A full install downloads
roughly 15 GB (CUDA and the AI models are most of it).

### API keys

`install.sh` asks for these (input is hidden; press Enter to skip any of them):

| Asked for | Stored in (mode 600, never in git) | Used for |
|---|---|---|
| ElevenLabs API key + voice ID | `~/.config/nexus/secrets/elevenlabs.key` | NEXUS's cute-mode voice. Skipped = a local voice (Kitten) |
| Calendar iCal URL | `~/.config/nexus/calendar-url` | "What's on today?", reminders before events |
| Home Assistant URL + token | `~/.config/nexus/config.toml` + `~/.config/nexus/hass-token` | Smart-home control |

For an unattended install, set them in the environment instead (see `./install.sh --help`):

```bash
WANT_GAMING=n NEXUS_CITY="Kolkata, India" ELEVENLABS_API_KEY=... ./install.sh --yes
```

### Options

```text
./install.sh             interactive
./install.sh --yes       defaults, no questions (keys from the environment)
./install.sh --dry-run   print every step, change nothing
```

Re-running is safe: packages are `--needed`, an existing NEXUS config is kept, and any
file of yours it would overwrite is copied to `~/.ecosystem-backup/<date>/` first.

## What the script does

1. Checks it's Arch, you're not root, and there's internet. Detects an NVIDIA GPU and the CPU microcode.
2. Packages from `packages/*.txt`: `base`, `desktop` and `nexus` always; `nvidia` when
   there's an NVIDIA GPU (driver, CUDA, kernel headers); `apps`, `dev`, `gaming` (enables
   multilib) and `cosmic` if you say yes. Official packages go through pacman, the rest
   through yay (installed if missing). One failing AUR package doesn't stop the rest.
3. Copies `home/` into your home, filling in your home path and city.
4. Enables NetworkManager, Bluetooth, power profiles, Ollama, SDDM with SilentSDDM
   (pinned version); optionally CUPS, Docker, fish as your shell.
5. NEXUS: clones it, makes its Python environment, builds whisper.cpp (CUDA on NVIDIA),
   downloads the whisper, Piper and Kokoro models and the Ollama models
   (`qwen3:4b-instruct`, `qwen2.5-coder:3b`, `nomic-embed-text`, `gemma3:4b`), writes
   its config, and runs its self-check.

## Not included (on purpose)

- API keys, tokens and passwords (typed in at setup instead)
- Browser profiles and logins, KDE Connect pairing keys, the GitHub login
- NEXUS's memory database (its notes about me) and NEXUS's own browser profile
- Games, ROMs, emulator keys, Steam libraries
- The kernel and bootloader (archinstall handles those)

## Repo layout

| Path | What's in it |
|---|---|
| `install.sh` | The installer |
| `sync.sh` | Copies the live setup back into the repo |
| `packages/*.txt` | Package groups (official and AUR mixed; the installer sorts them) |
| `home/` | Copied into `~`: `.config/` (Hyprland, swaync, kitty, fish, island settings…), `.local/share/` (island fork, EasyEffects presets), `Pictures/Wallpapers/` |
| `system/sddm.conf` | Login screen config, copied to `/etc/sddm.conf` |
| `templates/nexus-config.toml` | NEXUS's config, filled in with your answers |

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

`SUPER+A` NEXUS sidebar · `SUPER+SHIFT+B` peek at NEXUS's hidden browser ·
everything else in `home/.config/hypr/modules/binds.lua`.
