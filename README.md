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
| 3 | Branding: boot menu art, animated Plymouth splash, living wallpaper, login slash, icons, greeter text | Drafted here; slash shader tested in Qt, the rest not yet seen on a screen |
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
      reaper-os-desktop/     PKGBUILD: reaper-session, -overlay, -desktop, -terminal, -lock, -idle, Hyprland
                             hyprlock, hypridle and kitty configs, the living wallpaper, icons, and a reaperd
                             drop-in that turns on the update check
        quickshell/          the wallpaper layer and the login slash (QML + GLSL shader)
      reaper-os-plymouth/    PKGBUILD: the animated boot splash (installed system only)
    art/pixel_scene.py       draws every picture and animation as pixel art (numpy + Pillow + ffmpeg)
    art/preview-slash.py     renders the login slash through real Qt, for previews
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

Everything is pixel art, drawn from code by `art/pixel_scene.py`: a hooded
reaper with a scythe floating in front of a huge moon over a misty graveyard.
The scene is drawn at 480x270 with a fixed palette of about 50 colours and
ordered dithering, then scaled up by whole numbers so every pixel stays crisp.
`python3 art/pixel_scene.py all` redraws it all in under a minute;
`wallpaper`, `splash`, `bootmenu`, `logo` and `slash` redo one part, and
`still N` writes frame N to /tmp for a look.

- **Living wallpaper**: a 16 second seamless loop at 12 frames a second
  (H.264, 1080p, about 0.6 MB) with a still underneath. The reaper bobs and
  breathes, its cloak sways and its tattered hem dissolves into the fog, its
  eyes flare, a glint runs along the blade, three lost souls circle it, embers
  rise from glowing cracks in the ground, fog wisps drift and stars twinkle.
  Over the eyes sits a pixel glow that follows the machine through reaperd's
  feed: brighter with CPU load, red when a service has failed, ash grey
  offline. The video pauses under 20% battery when unplugged, or always with
  `REAPER_STILL_WALLPAPER=1`. If Quickshell can't run it, `reaper-desktop`
  falls back to swaybg with the still.
- **Login slash**: when Hyprland starts, a scythe cut crosses the screen, it
  flashes and the screen shakes in whole pixels, and the cover burns away from
  the cut in chunky pixels with hard palette bands of fire, scorch and sparks,
  showing the desktop. It's a GPU shader (`quickshell/slash.frag`, compiled to
  `slash.frag.qsb` with `qsb`; check.sh says if the two drift apart) that
  snaps every calculation to the art's pixel grid. It never takes input, plays
  once per login, and is skipped with `REAPER_NO_SLASH=1`.
- **Boot splash** (installed system): 64 frames of the reaper on black, about
  6 a second, with a pixel line of fire under it that fills as the system
  starts and a pixel password box if you encrypt the disk. archinstall sets
  Plymouth up with its spinner theme and the last install step switches it
  to `reaper`.
- **Icons**: `reaper-os` in hicolor, hand-placed pixel sprites at 16 and 32
  px, scaled by whole numbers up to 512.
- **Boot menu**: the moon and the reaper above the BIOS menu, at 2x.
- **Lock screen** (`Super+L`, and after 10 minutes idle or before sleep; the
  screen turns off at 15): hyprlock over the scene with the eyes at full
  flare, a clock over the sky and the password box low in the dark ground.
  No idle lock on the live ISO. Your own `~/.config/hypr/hyprlock.conf` or
  `hypridle.conf` wins.
- **Terminal** (`Super+Enter`): kitty in the same palette, unless you have a
  kitty.conf of your own; `include /usr/share/reaper-os/kitty/reaper-os.conf`
  at its top keeps the theme.
- **Windows**: square corners, ember and gold borders on the focused window.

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
- The Plymouth script theme (frame cycling, `%` and the boot progress
  callback) and the archinstall `plymouth` setting (newer archinstall); the
  BIOS menu colours over the new splash.
- The living wallpaper: Quickshell with QtMultimedia's `Video` (the package
  names `qt6-multimedia` and `qt6-multimedia-ffmpeg`), the eye glow lining up
  on screens that aren't 16:9, and how it looks on a real GPU.
- hyprlock and hypridle: `--config` on both, and the label and input-field
  options in hyprlock.conf, against the versions the ISO pulls in.
- The slash: tested only offscreen in Qt 6.12 with Mesa's software OpenGL,
  not inside Quickshell on Hyprland. Whether the desktop draws under it in
  time on a real login.

## Licences

`profile/` is derived from archiso's releng profile, which is GPL-3.0-or-later.
Pick a licence for the rest before publishing this repo.
