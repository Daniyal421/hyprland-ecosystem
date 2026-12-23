#!/usr/bin/env bash
# Make GRUB's menu boot correctly on UKI-only systems, then regenerate grub.cfg.
# Only when the machine boots unified kernel images (EFI/Linux/*.efi) and has NO separate
# initramfs in /boot:
#  - remove 10_linux (it writes kernel-without-initrd entries that panic with
#    "unknown-block(0,0)") and tell pacman not to reinstall it (NoExtract)
#  - install a 15_uki that writes themed entries (--class arch → icon) for each UKI
# Always: hide efibootmgr "BootNext" entries unless a Windows (NTFS) partition exists
# (otherwise they're only PXE / stale Windows / loops back into GRUB).
# On an ordinary kernel+initramfs system the Linux entries are left exactly as they are.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
sudo -v

esp=""
for d in /boot /efi /boot/efi; do
    compgen -G "$d/EFI/Linux/*.efi" >/dev/null && { esp="$d"; break; }
done
initrd=$(compgen -G "/boot/initramfs-*.img" || true)

set_kv() {  # set_kv KEY VALUE in /etc/default/grub
    if grep -qE "^#?\s*$1=" /etc/default/grub; then sudo sed -i -E "s|^#?\s*$1=.*|$1=$2|" /etc/default/grub
    else echo "$1=$2" | sudo tee -a /etc/default/grub >/dev/null; fi
}

if [[ -n "$esp" && -z "$initrd" ]]; then
    echo "UKI-only boot ($esp/EFI/Linux): using themed UKI entries, dropping 10_linux"
    mkdir -p "$HERE/backup"
    [[ -f "$HERE/backup/15_uki.orig" || ! -f /etc/grub.d/15_uki ]] || cp /etc/grub.d/15_uki "$HERE/backup/15_uki.orig"
    sudo install -m755 "$HERE/15_uki" /etc/grub.d/15_uki
    sudo rm -f /etc/grub.d/10_linux
    grep -qE '^NoExtract.*etc/grub.d/10_linux' /etc/pacman.conf ||
        sudo sed -i '/^\[options\]/a NoExtract   = etc/grub.d/10_linux' /etc/pacman.conf
    set_kv GRUB_DEFAULT 0
else
    echo "kernel + initramfs boot: keeping GRUB's normal Linux entries"
fi

if lsblk -rno FSTYPE 2>/dev/null | grep -qx ntfs; then
    echo "Windows partition found: keeping its BootNext entry"
else
    set_kv GRUB_DISABLE_BOOTNEXT true
fi

sudo grub-mkconfig -o /boot/grub/grub.cfg
echo; echo "menu entries now:"
sudo grep -oE "^\s*menuentry '[^']*'" /boot/grub/grub.cfg | sed "s/.*menuentry /  /"
