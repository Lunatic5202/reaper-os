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
| 2 | Installable: archinstall config, greetd login, pacman hooks, failed services, updates | Not started |
| 3 | Branding: Plymouth splash, boot menu art, greeter, lock screen, os-release | Not started |
| 4 | GLB models in the renderer, spoken lines, Calamares | Not started |

## Layout

    profile/                 archiso profile, copied from archiso v92 releng (see profile/UPSTREAM)
      packages.x86_64        releng's list plus the Reaper OS block at the end
      pacman.conf            adds the local [reaperos] repo (path filled in by build.sh)
      airootfs/etc/          live user (sysusers), greetd autologin, sudo for the live user
    packages/
      deathreaper/           PKGBUILD: Python core + reaperd + Quickshell overlay + user unit
      reaper-os-desktop/     PKGBUILD: reaper-session, reaper-overlay, Hyprland config and theme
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

## Unchecked

Written without access to Arch's package repos, so check on first build:

- Every name in the Reaper OS block of packages.x86_64 and in the PKGBUILD
  depends exists (quickshell, hyprpolkitagent, xdg-desktop-portal-hyprland in
  particular). makepkg or mkarchiso will name any that don't.
- Newer Hyprland releases may prefer being started through `start-hyprland`;
  reaper-session calls `Hyprland --config` directly.
- Hyprland config syntax in packages/reaper-os-desktop/hyprland.conf against
  the Hyprland version the ISO pulls in.

## Licences

`profile/` is derived from archiso's releng profile, which is GPL-3.0-or-later.
Pick a licence for the rest before publishing this repo.
