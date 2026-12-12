# Reaper OS

Arch Linux, built with archiso, running Hyprland, where deathreaper's reaper is
the desktop's own character. It sits in a corner in Ember form and reacts to
the machine: brighter under CPU load, flickering when hot, dimmer as the
battery drains, and it speaks (from a fixed phrasebook) only when something
needs you.

This repo holds everything OS-specific. Deathreaper stays the companion; its
`reaperd` system feed and the Quickshell overlay live in the deathreaper repo
(branch `reaper/system-feed`) and are packaged from there.

## Status

| Phase | What | State |
| --- | --- | --- |
| 0 | reaperd system feed, overlay reactions | In deathreaper `reaper/system-feed`; try it on your laptop |
| 1 | First live ISO: Hyprland, reaper in Ember, autologin | Drafted here; not yet built or booted |
| 2 | Reactions: failed services, network, kernel reboot, updates | In deathreaper `reaper/system-feed`, tested there |
| 2 | Installable: `reaper-install` (archinstall), tuigreet login, repo on the ISO | Drafted here; not yet run |
| 3 | Branding: boot menu art and colours, Plymouth splash, wallpaper, greeter text | Drafted here; not yet seen on a screen |
| 3 | Branding still to do: lock screen, os-release, splash on the live ISO | Not started |
| 4 | GLB models in the renderer, spoken lines, Calamares | Not started |

## Layout

    profile/                 archiso profile, copied from archiso v92 releng (see profile/UPSTREAM)
      packages.x86_64        releng's list plus the Reaper OS block at the end
      pacman.conf            adds the local [reaperos] repo (path filled in by build.sh)
      airootfs/etc/          live user (sysusers), greetd autologin, sudo for the live user
      airootfs/usr/local/    reaper-install and its archinstall config; the live Super+I key
    packages/
      deathreaper/           PKGBUILD: Python core + reaperd + Quickshell overlay + user unit
      reaper-os-desktop/     PKGBUILD: reaper-session, reaper-overlay, Hyprland config and theme,
                             wallpaper, and a reaperd drop-in that turns on the update check
      reaper-os-plymouth/    PKGBUILD: the boot splash (installed system only)
    art/make-art.py          draws the boot menu background, wallpaper and splash images (Pillow)
    build.sh                 packages | iso | all
    run-vm.sh                QEMU with virtio-vga-gl (UEFI by default, 'bios' for BIOS)
    check.sh                 offline sanity checks (no root, no network)

Changes from releng: ISO name and label, zstd squashfs, boot menu titles,
the [reaperos] repo, greetd on tty1 instead of root autologin, a `reaper`
live user with passwordless sudo, and the extra packages.

## Build

On an Arch machine with about 15 GB free:

    sudo pacman -S --needed base-devel archiso git qemu-desktop edk2-ovmf
    git clone <this repo> ~/reaper-os && cd ~/reaper-os
    # deathreaper checkout with the reaper/system-feed branch fetched:
    export DEATHREAPER_SRC=~/deathreaper
    ./check.sh
    ./build.sh all          # packages as you, then mkarchiso with sudo
    ./run-vm.sh             # or: ./run-vm.sh bios

`./build.sh packages` installs deathreaper's build tools (python-build,
python-installer, python-setuptools, python-wheel) with pacman.

## Install to disk

Boot the ISO, connect to the internet, then press Super+I in the desktop (or
run `reaper-install` in a terminal). It opens archinstall with Reaper OS
settings filled in: systemd-boot, PipeWire, NetworkManager, zram swap,
Asia/Kolkata, the Reaper packages from the repo on the ISO, and greetd with
tuigreet starting `reaper-session`. You still pick the disk, create your user
(give it sudo) and set passwords. Nothing touches the disk until you choose
Install.

The base system comes from the Arch mirrors; deathreaper and
reaper-os-desktop come from the copy of the [reaperos] repo on the ISO. The
installed system doesn't keep that repo in its pacman.conf (the path only
exists on the ISO), so until there's a hosted repo, update those two by
rebuilding the packages and running `sudo pacman -U` on them.

## Art

The hooded reaper with ember eyes is drawn from code: `python3 art/make-art.py`
redraws `profile/syslinux/splash.png`, the wallpaper and the splash images.
Colours are the Reaper palette at the top of the script.

The installed system boots with the Reaper splash: the reaper's eyes slowly
brighten and dim, and a disk password box appears under it if you encrypt
the disk. archinstall sets Plymouth up with its spinner theme and the last
install step switches it to `reaper`.

## Unchecked

Written without access to Arch's package repos, so check on first build:

- Every name in the Reaper OS block of packages.x86_64 and in the PKGBUILD
  depends exists (quickshell, hyprpolkitagent, xdg-desktop-portal-hyprland in
  particular). makepkg or mkarchiso will name any that don't.
- Newer Hyprland releases may prefer being started through `start-hyprland`;
  reaper-session calls `Hyprland --config` directly.
- Hyprland config syntax in packages/reaper-os-desktop/hyprland.conf against
  the Hyprland version the ISO pulls in.
- `reaper-install`: the archinstall config was written against archinstall's
  current source (field names and values checked there), but it hasn't been
  run. `greetd-tuigreet` should be in [extra].
- `checkupdates` (pacman-contrib) inside the reaperd user unit, with the
  drop-in's network and memory allowances.
- The Plymouth script theme and the archinstall `plymouth` setting (newer
  archinstall); the BIOS menu colours over the new splash; swaybg for the
  wallpaper.

## Licences

`profile/` is derived from archiso's releng profile, which is GPL-3.0-or-later.
Pick a licence for the rest before publishing this repo.
