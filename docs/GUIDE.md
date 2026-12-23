# Reaper OS: the full guide

The short version is the [README](../README.md). Everything else is here.

Arch Linux, built with archiso, running Hyprland, where deathreaper's reaper is
the desktop's own character. He lives on a living pixel-art hill, reacts to the
machine (brighter under load, flickering when hot, dimmer as the battery
drains), gets to know you over the weeks, and speaks from a fixed phrasebook
only when something needs you.

<p align="center">
  <img src="moods.gif" width="756" alt="The reaper's nine moods: idle, curious, working, excited, concerned, alert, asleep, in the rain and in the snow">
</p>

- **A living wallpaper:** fourteen parallax layers at 12 fps on one fixed
  palette. Dawn, day, dusk and night follow your clock; snow falls in December.
  It holds still behind a tiled window or a game.
- **A reaper who remembers:** the day you met, the hours you keep, a candle on
  the hill for every hourglass you finish.
- **Out of your way:** type `focus` in the launcher and notifications wait
  while a lantern burns down in the bar; start a game and the effects switch
  off, GameMode switches on and the reaper wishes you good hunting.
- **Light:** a 1.1 GB ISO, the zen kernel with the scx_lavd scheduler, and
  compressed swap so a full memory slows down instead of freezing.
- **Updates that don't break:** a Btrfs snapshot before every upgrade, and
  Hyprland held back until the desktop has been tested against it.
- **Your way in:** the whole OS from the ISO, or [just the rice](#just-the-rice)
  on an Arch you already have, with a way back out.

| | |
| --- | --- |
| ![The desktop at night](../site/shots/desktop-gothic-night.png) | ![The desktop by day](../site/shots/desktop-day.png) |
| ![The launcher](../site/shots/desktop-launcher.png) | ![The lock screen](../site/shots/lock-night.png) |
| ![The dashboard](../site/shots/dashboard-dec13.png) | ![Quick settings](../site/shots/quick-settings-dec13.png) |

There's a website too, in [`site/`](../site): the hill itself, with the reaper
following you down the page. See [Website](#website).

This repo holds everything OS-specific. Deathreaper stays the companion; its
`reaperd` system feed and the Quickshell overlay live in the deathreaper repo
(branch `reaper/system-feed`) and are packaged from there.


## Status

| Phase | What | State |
| --- | --- | --- |
| 0 | reaperd system feed, overlay reactions | In deathreaper `reaper/system-feed`; try it on your laptop |
| 1 | First live ISO: Hyprland, reaper in Ember, autologin | Built and booted in a VM on GitHub on every push; not yet on hardware |
| 2 | Reactions: failed services, network, kernel reboot, updates | In deathreaper `reaper/system-feed`, tested there |
| 2 | Installable: `reaper-install` (archinstall), the graveyard sign-in, repo on the ISO | GitHub's install test installs to an empty VM disk and boots it to the login; not yet on hardware |
| 2 | Two ways in: the whole OS, or just the rice on an Arch you already have (`install-rice.sh`, with an undo) | Drafted here; both paths walked through with stubbed commands |
| 3 | Branding: boot menu art, animated Plymouth splash, living wallpaper, login slash, icons, greeter text | Drafted here; slash shader tested in Qt, the rest not yet seen on a screen |
| 3 | Day and night: a daylight graveyard, switching by the clock or by hand, day lock screen | Drafted here; rendered through Qt offscreen |
| 3 | From other Hyprland setups: launcher actions and sums, power menu, volume and brightness popup | Drafted here; panels rendered offscreen |
| 3 | Motion pass: panels dither in and out, gliding selection, storm cloud, grave candles, embers | Drafted here; reel rendered through Qt offscreen |
| 3 | Quick settings, dusk and dawn, a reaper who reacts, a living lock screen, a gothic boot splash | Drafted here; panels, scenes and the lock tested through Qt offscreen |
| 3 | First-boot welcome, Super+/ key sheet, sound (off until chosen) | Drafted here; welcome and key sheet clicked through offscreen, sounds made |
| 3 | The name and the splash everywhere: Reaper OS in os-release (live and installed, not the rice), the reaper splash on the live medium too | Booted in the VM test, pictured in its boot sheet |
| 2 | Build check on GitHub: checks and the ISO on every push, posted as "Latest build" | Working; ISOs build on GitHub (without the companion until the token is added) |
| 2 | Updates: `reaper-update`, a daily look, the reaper glad at the news | Drafted here; walked through against a throwaway repo |
| 2 | A light live USB: rescue tools, servers and VM agents out, xz, NetworkManager live | Built and booted in a VM on GitHub |
| 2 | Installer questions: graphics driver (NVIDIA, AMD, Intel), what it's for (everyday, coding, gaming, creative, accessibility), language (20, ten of them Indian) | Drafted here; the plan it writes is checked, the packs not yet installed on hardware |
| 2 | Accessibility: the speech boot entry with a console screen reader; Orca on Super+Alt+S in the desktop | Drafted here; not yet heard |
| 2 | Undo for updates: a Btrfs snapshot before each `pacman` upgrade, bootable from the boot menu, kept with one click | Drafted here; walked through with stubs, and GitHub's install test saves, boots and keeps one |
| 4 | GLB models in the renderer, spoken lines, Calamares | Not started |

## Layout

    profile/                 archiso profile, copied from archiso v92 releng (see profile/UPSTREAM)
      packages.x86_64        releng's list plus the Reaper OS block at the end
      pacman.conf            adds the local [reaperos] repo (path filled in by build.sh)
      airootfs/etc/          live user (sysusers), greetd autologin, sudo for the live user
      airootfs/usr/local/    reaper-install (whole OS or just the rice), its archinstall config, its banner;
                             the live Super+I key
    packages/
      deathreaper/           PKGBUILD: Python core + reaperd + Quickshell overlay + user unit
      reaper-os-desktop/     PKGBUILD: reaper-session, -overlay, -desktop, -terminal, -lock, -idle, Hyprland
                             hyprlock, hypridle, foot and kitty configs, the parallax wallpaper, icons, and a reaperd
                             drop-in that turns on the update check
        quickshell/          the desktop shell: wallpaper, day and night (Mode, DayNight + dither shader,
                             DitherEffect), Motion (timings, reduced motion),
                             top bar, launcher, power menu, volume popup, notifications, login slash
                             (QML + GLSL shaders)
        reaper-mode          day, night, auto or toggle; the shell and lock screen follow it
        reaper-brightness    brightness keys: brightnessctl plus the popup
        bar/                 the top bar's candles, torn hem and status glyphs
        scene/               the night graveyard, cut into parallax layers (PNG + scene.json)
        scene-day/           the same graveyard by day, with a sun and crows
        session/             the power menu's gravestones
        companion/           the reaper's sprite sheets, one per mood (PNG + reaper.json)
        notify/              the reaper's portraits for notifications and the launcher
        sound/               the clicks and the two ambience loops (WAV, made by art/sound_art.py)
        reaper-update        updates from the source repo; reaper-update-check.timer looks daily
        reaper-disk          says so when the disk is nearly full; reaper-disk-check.timer looks every 3 hours
      reaper-os-plymouth/    PKGBUILD: the animated boot splash (live medium and installed system)
    art/pixkit.py            the palette, ordered dither and drawing helpers every script shares
    art/reaper_sprite.py     the reaper, seven moods, as sprite sheets
    art/graveyard.py         the graveyard scene and its parallax layers; stills and frames for previews
    art/boot_art.py          the boot splash: an ember that burns up into the reaper
    art/os_art.py            boot menu, login cover, lock screen, icons, portraits, bar sprites
    art/lock_art.py          the living lock's pixel clock, font, password box and shade
    art/installer_art.py     the installer's terminal banner
    install-rice.sh          just the rice, onto an Arch you already have (--remove to undo)
    tests/                   installers and reaper-update walked through with stubbed commands
    .github/                 the GitHub build: checks, then the ISO in an Arch container (ci-build.sh)
    art/sound_art.py         every sound, synthesised from scratch
    art/preview-scene.py     renders Scene.qml through real Qt, for previews
    art/preview-slash.py     renders the login slash through real Qt, for previews
    art/preview-desktop.py   renders the desktop by day or night, with the launcher, power menu or popup
    art/preview-motion.py    renders the desktop in motion, frame by frame, for a reel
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
Without a deathreaper checkout, `REAPEROS_NO_COMPANION=1 ./build.sh all`
builds the rest; the ISO and its installer leave the companion out.

### On GitHub

Every push to main runs `check.sh` (offscreen panel, lock and welcome tests
included), then builds the packages and the ISO in an Arch container and
puts the ISO and its checksum up as the **Latest build** pre-release,
replacing the last one. Pushes that only change docs skip the ISO. Run it by
hand from the Actions tab (build, Run workflow).

Before the ISO is made, the real Hyprland checks the session config and the
live medium's (`Hyprland --verify-config`). After it's made, the ISO is
booted in a virtual machine on the runner: once with a serial console, which
must reach the login, and once over UEFI with a picture every two seconds,
made into `boot-sheet.png` on the release (boot menu, splash, desktop). A
virtual machine has no real GPU, so the desktop there is drawn in software.

Every package the installer can download is looked up in the Arch repos
first, so a renamed one fails the build instead of someone's install. Then the
ISO installs itself onto an empty virtual disk with nobody at the keyboard:
`reaper.selftest=1` on the kernel line starts `reaper-selftest`, which answers
the installer window's questions the same way the window does (coding,
gaming, accessibility, Hindi, the whole virtual disk as Btrfs), and the
installed disk is booted to its login. The boot pictures end with Super+I
pressed on the live desktop, so `live-installer.png` on the release shows the
window as a person would see it. What landed is in `install-report.txt`
on the release. Without that kernel option the test never runs.

deathreaper is private, so that build can't see it by itself. To put the
companion in the ISO, make a fine-grained GitHub token with read-only
Contents access to just the deathreaper repo, and add it to this repo's
secrets as `DEATHREAPER_TOKEN` (Settings, Secrets and variables, Actions).
Without it the build still runs and says so in the release notes.

Actions minutes are free on a public repo. A private one gets 2,000 a month,
and one ISO build takes roughly 20 to 35 of them with the boot test.

## Releases

Each release has a number and a name from the reaper's graveyard; the first
is **0.1 Ashfall**. `release.conf` holds the next one, and `CHANGELOG.md`
says what is in it. The first build of a release that boots and installs in
the VM test on GitHub becomes that release, tagged `v0.1` with its ISO and
its changelog section; later builds of it stay as the latest-build
pre-release. To start the next one, run `./bump-release.sh 0.2 Gravebloom`
and fill in its changelog section. It renames the live medium, the installed
system's os-release and the ISO file together, and `check.sh` fails if they
ever disagree.

## Updates

    reaper-update            # what's new, then update (asks first)
    reaper-update --check    # just say whether there's a new version

or type `> update` in the launcher. It brings its copy of this repo up to
date (the checkout install-rice.sh was run from, otherwise
`~/.local/share/reaper-os/src`, cloned from the URL in
`/etc/reaper-os/update.conf`), runs a full `pacman -Syu`, rebuilds the Reaper
packages you have installed and installs them. With a deathreaper checkout at
`$DEATHREAPER_SRC` it updates the companion too. A new version means a higher
`pkgver` in a package's PKGBUILD.

Once a day (`reaper-update-check.timer`, started by the session) it looks,
and the first time it sees a new version it sends a notification. The reaper
perks up at that one instead of looking worried. If you build from a private
fork, git on your machine has to be able to sign in to it (an SSH key or `gh
auth setup-git`), or the daily look quietly finds nothing.

**Arch's own updates and firmware come too.** When Reaper OS is already
current, `> update` still lists what Arch has moved on (`checkupdates`, no
root needed) and takes it the same way. After any update it looks at
firmware from your computer's makers (laptops, docks, SSDs, mice, through
`fwupd`, which the installer adds with a timer that keeps its lists fresh)
and offers it; `fwupd` says what each one is and asks before it changes
anything, and `--yes` never installs firmware. With no new Reaper OS, the
daily look mentions Arch's updates and firmware at most once a week, and
Settings > About counts them when Reaper OS itself is current.

**Hyprland waits until it's tested.** A new Hyprland can break configs, so
on Reaper OS `reaper-update` holds back Hyprland, its own libraries,
Quickshell, hyprlock and hypridle when Arch has a version newer than the
last Reaper OS build that booted and installed in the VM test (the package
repo lists those versions in `tested.txt`); everything else updates. It only
holds them when pacman says the rest of the update doesn't need them, so it
never leaves a broken partial update, and it says what it's waiting on. Set
`HOLD_HYPRLAND=0` in `/etc/reaper-os/update.conf` to take every update at
once. The rice on your own Arch is never held back. A plain `sudo pacman
-Syu` still takes everything.

### Going back after an update

On the whole OS, before `pacman` upgrades anything, `reaper-snapshot` saves a
read-only Btrfs snapshot of `/` in `/.snapshots`, copies the kernel it boots
with to `/boot/reaper-snapshots/N`, and adds a boot menu entry, "Reaper OS
before the update of ...". One per update; the newest three are kept
(`KEEP=` in `/etc/reaper-os/snapshots.conf`). `/home` isn't in it, so your
files stay as they are either way.

If an update breaks something, restart and pick that entry. The old system
starts with a RAM layer on top (the `reaper-snapshot` initramfs hook), so
nothing on disk changes, and the reaper asks whether to keep it. Keeping it
makes it `@` from the next boot, puts its kernel back as the main one, and
sets the newer system aside as `@-before-N-...` until the next time.

    reaper-snapshot list          # number, date, why, bootable
    sudo reaper-snapshot take     # save one now
    sudo reaper-snapshot keep 2   # make snapshot 2 the system

It needs the installer's layout (`@` and `@snapshots`) and the busybox
initramfs hooks; anywhere else, such as the rice on ext4, it does nothing.

## Welcome, keys and sound

The first time you log in, after the slash, the reaper greets you: who he is,
day or night (applied as you pick), the five keys that matter, and whether you
want sound. Esc skips it; `> welcome` brings it back. It leaves
`~/.local/state/reaper-os/welcomed` behind. `REAPER_NO_WELCOME=1` turns it off.

**Super+/** (or `> keys`) shows every shortcut on one sheet. check.sh fails if
the sheet lists a key hyprland.lua doesn't bind.

Super+F makes a window fullscreen, and Super+Shift+F fills the screen with
it but keeps the bar. Windows move from the keyboard too: Super+Shift and an
arrow moves the window that way, Super+Ctrl and an arrow makes it wider,
narrower, taller or shorter (hold it to keep going), and Super with the mouse
wheel steps through the workspaces that have windows. The **pocket** keeps a window out of the way until you want it:
Super+Shift+` puts the window there, and Super+` shows it over whatever is
open and hides it again (a terminal or a music player is the usual one).
Super+K keeps a window on top, over every workspace, floating it first: a
video, a calculator, notes you're copying from. Super+K again lets it go.

Apps you set to start when you sign in, like Discord, Steam or a sync client,
start with the desktop (the ones with a tray icon show it in the bar). They
are the `.desktop` files in `~/.config/autostart`, started through systemd's
`xdg-desktop-autostart.target`. One made only for another desktop (GNOME's
keyring, KDE's own helpers) stays off. To stop one, turn off its "start on
login" setting or delete its file.

**Sound** is off until you choose it in the welcome, on the Sounds and
Ambience tiles in quick settings, or with `> sound` and
`> ambience`. The clicks are soft and low: a small bell as a panel opens, two
notes for a notification, a bell tolled twice for a critical one (even in
quiet hours), a gravestone settling when you lock and a rising note when you
come back. The ambience is wind with candle crackle at night and a breeze with
the odd bird by day, very quiet, and it stops while you're locked, away or in
quiet hours. Every sound is synthesised by art/sound_art.py, nothing sampled,
and played with `pw-play`, so the shell decodes and holds nothing. The choice
lives in `~/.config/reaper-os/sound.json`, with a `volume` you can lower.

Settings > Sound picks the speakers and the microphone, and under **Playing
now** lists each app that's making sound with its own volume and mute, so
the browser can be quieter than the game without touching the speakers.
Picking an app never moves where the sound goes.
A Bluetooth headset shows whether it's set **for music** (its best sound,
microphone off) or **for calls** (microphone on, thinner sound), and its row
switches between them. A call app turns the microphone on by itself; switch
back to music afterwards if the sound stays thin.
**Clean up my voice**, under the microphones, takes keyboard clicks, fans
and echo out of what apps hear (PipeWire's WebRTC echo cancelling). It adds
a microphone called "Your voice, cleaned up" and makes it the one apps use;
the sound stops for a moment while it switches.

## Install to disk

Boot the ISO, connect to the internet, then press Super+I in the desktop (or
pick "Install Reaper OS" from the launcher's `>` actions). The installer
window asks everything with the mouse, in the desktop's pixel look, with the
reaper beside it reacting:

- the whole OS or just the rice;
- the disk (the USB itself and disks in use aren't offered; under 20 GB is
  greyed out), which is wiped and laid out as a 1 GiB `/boot` plus Btrfs with
  zstd and the subvolumes `@`, `@home`, `@log`, `@pkg` and `@snapshots`, so a
  snapshot of the system leaves your files out;
- your user name, password and the computer's name (the password goes to
  `reaper-install` over a pipe and only its hash reaches archinstall);
- the NVIDIA driver, only when there's an NVIDIA card;
- what it's for, the language, the keyboard and the time zone (guessed from
  the language, or type a city);
- then a summary and a button you hold for a second and a half, so nobody
  erases a disk with one click.

While it installs, the window shows the stages (disk, base system, boot menu,
your account, the desktop, your picks one by one, finishing) read from
archinstall's own output, and Esc hides it while it carries on. If it stops,
it says where and offers the log. "keep other systems or split the disk
myself" on the disk page opens the terminal installer below, for dual boot,
encryption or your own partitions.

The terminal installer is `reaper-install` (also what Super+I falls back to
if the desktop shell isn't running). It asks which you want:

1. **The whole OS**: a fresh Arch install with everything set up, below.
2. **Just the rice**: Reaper OS's desktop added to an Arch you already have
   on this machine. It looks for Arch installs on the disks (read-only, btrfs
   `@` subvolumes included), you pick one, and it installs the packages into
   it from the ISO after a full `pacman -Syu` there. Your files, users and
   bootloader stay as they are. Encrypted disks need `cryptsetup open` first.

`reaper-install whole` or `reaper-install rice` skips the question.

The boot menu's "with speech" entry starts a screen reader (speakup with
espeakup, braille through brltty) on the text console instead of the desktop:
log in as `root`, no password, and run `reaper-install` there.

The whole OS first asks three things, then opens archinstall:

1. **Graphics**: it lists the cards it finds. AMD and Intel get their
   open-source drivers (Intel with video decoding); for NVIDIA you pick
   NVIDIA's own driver (`nvidia-open-dkms`, RTX and GTX 16 series or newer,
   built for the zen kernel during the install) or the open-source one for
   older cards.
2. **What it's for**, any of: Everyday (Firefox, LibreOffice, mpv, Thunar with NTFS, exFAT
   and network shares),
   Coding (Code - OSS, Neovim, base-devel, git, GitHub CLI, Node, pipx),
   Gaming (multilib, Steam, the 32-bit drivers for your card, GameMode,
   MangoHud), Creative (GIMP, Krita, Inkscape, Blender, OBS, Audacity) and
   Accessibility (Orca, on from the first login). Accessibility is picked for
   you when the USB was started with speech.
3. **Language**: English, Hindi, Bengali, Marathi, Tamil, Telugu, Gujarati,
   Kannada, Malayalam, Punjabi, Urdu, Spanish, French, German, Portuguese,
   Russian, Arabic, Japanese, Chinese or Korean. You get its fonts, fcitx5
   to type it (Ctrl+Space switches), its locale, and if you say so, apps
   like Firefox in it. Reaper's own screens stay in English.

None of that is on the USB: `plan.py` turns the answers into pacman runs
inside the new system, one per pack, so one that fails leaves the rest and
says how to retry it (also in /var/log/reaper-os-install.log). The answers
are kept in /etc/reaper-os/install-choices.

Some fixes for what people most often hit on a new Arch with Hyprland are
built in. The file picker (`xdg-desktop-portal-gtk`) is there, so picking a
file in Chrome, a Flatpak or OBS works, and those apps go dark with the
desktop. A keyring (`gnome-keyring`) unlocks with your login, so browsers, VS
Code and chat apps keep their sign-ins without asking for a second password.
The same keyring runs an SSH agent (`gcr-ssh-agent`), so a key's passphrase
is asked once per login and git, terminals and VS Code all use it. A
Bluetooth headset's own play, pause and skip buttons control the music
(`mpris-proxy` from bluez).
The SSD is trimmed weekly and pacman's cache keeps the last three versions of
each package (`fstrim.timer`, `paccache.timer`). Everyday makes Thunar
whole: picture and video thumbnails, phones over USB, USB drives that open
when plugged in (Thunar waits in the background with `thunar --daemon` and
hands a new drive to thunar-volman, set by Reaper OS's defaults (in `/usr/share/reaper-os/xdg`, read only in this
session) to mount it and open it; `thunar-volman-settings`
changes that), and zips to open and extract. Before you pull a drive out,
the launcher has "Safely remove" and its name for each one that's plugged
in (`> remove`): it unmounts every part of the drive, powers it off and
says when it can come out, or that something still has it open. Everything has an app to open it: links and
PDFs in Firefox, folders in Thunar, pictures in imv, songs and videos in mpv,
text in Mousepad, zips in Xarchiver and AppImages run (`reaper-appimage`:
the first time, a notice asks before it marks the file runnable; FUSE 2 is
in every install, and without it the AppImage unpacks itself to run).
Reaper OS's `mimeapps.list` in `/usr/share/reaper-os/xdg` sets these;
"Open with" or your own `~/.config/mimeapps.list` wins. Settings > Apps changes them: for the web, mail, folders, pictures,
music, video, text and PDFs, Left and Right step through the installed apps
that open that kind, and the choice goes into your own `mimeapps.list`
(`reaper-settings app-default`), every type of that kind at once, with the
rest of the file left as it was. The page's other half, "what starts
when you sign in", lists every app that starts by itself (the XDG autostart
entries that systemd starts at sign-in, leaving out ones meant for another
desktop): a switch for each, "remove" for one you added, and a box to find an
installed app and start it too (`reaper-settings startup`); the launcher's
"Apps that start when you sign in" opens it there. One that came
with the system is switched off by a copy of it in `~/.config/autostart`
marked hidden, and switching it back on takes that copy away again, so an
update to the system's own still reaches you. A change counts from the next
sign-in. Everyday also brings printing: CUPS
with Avahi finds a printer on the network or USB, and most print with no
driver at all; `system-config-printer` (Print Settings) adds one by hand and
Document Scanner (`simple-scan` with `sane-airscan`) scans over the network.
Terminal apps (htop, Neovim)
opened from Thunar or "Open with" start in foot (`xdg-terminal-exec`), where
before nothing happened. With NVIDIA's driver, the card keeps its memory
through sleep (`NVreg_PreserveVideoMemoryAllocations=1` and NVIDIA's sleep
services), so waking doesn't come back to a black screen, and the session
sets NVIDIA's video and GL variables when it's the only card (never beside
Intel or AMD, where they break the other one). In the session, apps made for
X stay sharp at 125% and 150% (they draw at their own size), Qt apps without
Wayland support start through X instead of not at all, and sleep waits for
the lock screen to be up, so waking never shows the desktop first.

Hibernate, where the disk has room for it (at least 40 GiB, and four times
the memory): the installer runs `reaper-hibernate setup`, which makes a swap
file as big as the memory in a Btrfs subvolume of its own (`@swap` at
`/swap`, so snapshots leave it out, and a low priority, so zram stays the
swap used day to day), adds `resume=` and `resume_offset=` to every boot
entry, snapshots' included, and puts mkinitcpio's `resume` hook before
`filesystems`. The power menu then shows a hibernate stone. On a laptop,
sleeping on battery (the lid, the idle timer or the sleep stone) becomes
suspend-then-hibernate, so systemd hibernates it before the battery runs
out; where hibernate isn't set up, logind says no at once and it sleeps as
always. After a kernel update and before a restart, the hibernate stone
steps aside and idle sleep stays plain sleep, since the new kernel can't
take back memory the old one saved. On a system installed before this, or a disk that was too small then
and has grown, run `sudo reaper-hibernate setup` and restart;
`reaper-hibernate` alone says whether it's on.

archinstall then has Reaper OS settings filled in: systemd-boot, PipeWire, NetworkManager, zram swap,
Asia/Kolkata, the Reaper packages from the repo on the ISO, and greetd with
the graveyard sign-in starting `reaper-session`. You still pick the disk, create your user
(give it sudo) and set passwords. Nothing touches the disk until you choose
Install.

**The sign-in.** greetd runs `reaper-greeter` as its `greeter` user: cage (a
one-window Wayland compositor, on the last screen plugged in) running
`qs -p /usr/share/reaper-os/quickshell/greeter.qml`, which is the lock
screen's graveyard (LockView) asking greetd instead of PAM directly. It
lists the accounts with uid 1000 and up and a real shell, the last one to
sign in first (`/var/lib/reaper-greeter/last-user`); Up and Down, or the
arrows beside the name, step through them. A right password plays an unlock
cut-in and greetd starts `reaper-session`; a wrong one gets "not you". If
PAM asks for anything besides the password, it says what and starts over.
With a touchscreen a tap brings keys on the screen. If cage or Quickshell
can't start, or the sign-in falls over within 15 seconds, `reaper-greeter`
hands over to tuigreet, so there's always a way in (`REAPER_GREETER_TEXT=1`
in greetd's environment forces tuigreet). The install test signs in through
it over `qs ... ipc call greeter login`, once wrong and once right.

The base system comes from the Arch mirrors; deathreaper and
reaper-os-desktop come from the copy of the [reaperos] repo on the ISO. The
installed system doesn't keep that repo in its pacman.conf (the path only
exists on the ISO), so until there's a hosted repo, update those two by
rebuilding the packages and running `sudo pacman -U` on them.

## Speed

Reaper OS boots Arch's `linux-zen` kernel, live and installed, and runs the
`scx_lavd` CPU scheduler from `scx-scheds` through sched_ext
(`reaper-scx.service`), so the desktop and games stay smooth while every core
is busy; if the scheduler stops, the kernel goes back to its own. Memory has
compressed swap in RAM (zram, zstd) with `vm.swappiness = 180` and
`vm.page-cluster = 0` (`/etc/sysctl.d/99-reaper-os.conf`), so a full memory
slows down instead of freezing. When memory is nearly gone anyway (under 7%
left, counting half the free swap, or everything waiting on memory a fifth of
the time), a notice says which app holds the most and how much, counting a
browser's tabs together, with a button that asks that app's windows to close
the way Super+Q does, so it can still ask about unsaved work. Nothing closes
without that press, and it says so again only once memory has come back and
ten minutes have passed (`Memory.qml`, reading `/proc/meminfo` and
`/proc/pressure/memory` every 5 seconds). An app that stopped answering
won't close from Super+Q, because it never replies: Super+Shift+Q ends the
focused window without asking, and "Force close a window" in the launcher
lets you click the stuck one (`hyprctl kill`; Esc cancels). The wallpaper stops moving under a
fullscreen window, a tiled one or two windows. Each GitHub build's boot test
writes the boot time, memory used, the shell's and Hyprland's idle use and
the scheduler on the run's summary page, and warns when one gets heavier than
the first zen build (1169 MiB used at the desktop, the shell 483 MiB and Hyprland 226 MiB in a VM
without a GPU). The rice on your own Arch changes none of this: the
scheduler's unit is shipped but left off.

### Battery

On a laptop running on battery, power saver comes on by itself at 20% and
says so, and a warning comes at 10% that gets through Focus and Quiet.
Plugging in puts the power mode back to what it was, unless you changed it
in the meantime. `REAPER_BATTERY_SAVER=0` in your environment turns this off.

With another screen plugged in, shutting the lid turns the laptop's own
screen off (`reaper-lid`), so its windows move to the other screen instead of
staying under the lid, and the laptop doesn't sleep. Opening the lid brings
the screen back as you last set it in Settings > Screens, or left off if you
turned it off there. With no other screen, the lid sleeps the laptop as
always. The mic mute key mutes the microphone, the keyboard light keys step
its backlight and show how bright it is on the popup, and a calculator or
search key opens the launcher. Caps Lock and Num Lock say on the popup
which way they went, for the many laptops with no light for them.

Super+P (or the laptop's screen key, or "second screen" in the launcher)
steps through what a second screen shows: side by side, the same picture on
both, only the other screen, only the laptop's. A notice says which. It
lasts until you log out; Settings > Screens keeps a layout for good. With
the lid shut it always picks the other screen alone (`reaper-project`).

### The disk

Every few hours (`reaper-disk-check.timer`, started by the session) it looks
at how full the system disk is, and your home when it has a disk of its own.
Under 10% and under 5 GB free, a notice says how much is left, with a "Make
room" button. It says so again only once the space left has halved, or three
days later. Make room (also `> make room` in the launcher, or `reaper-disk
--tidy`) opens a terminal that clears pacman's downloads of packages you no
longer have and all but the newest of the rest (sudo asks for your password),
and picture thumbnails older than a month, then says how much came back.
Nothing of yours is touched: Downloads and the Trash are yours to empty.

When something is in the Trash, the launcher offers "Empty the trash" with
how many things and how much room they take (`> trash`). Pressing it only
asks: a notification says again that they can't come back, and its Empty it
button empties every Trash the file manager knows (`gio trash --empty`),
then says how much is free again.

### Finding files

Start with `/` in the launcher (Super+Space) to find files in your home
folder by name: `/thesis` lists up to eight, the most recently changed
first, with the folder each one is in; Enter opens it in its app. Hidden
folders and `node_modules` are skipped. It uses `fd` when installed, which
is quicker on a big home folder, and plain `find` otherwise.

### Getting apps

Start with `+` in the launcher to look in Arch's own packages, the ones
pacman already uses: `+gimp`, or `+photo editor` for what it does. The
closest names come first, and ones already installed say so (Enter on one
finds it among your apps). Enter on another opens a terminal that runs
`sudo pacman -S --needed` for it: sudo asks for your password, pacman lists
everything that comes with it and asks before installing, and then it says
what the app is called in the launcher. When a search finds no app on the
computer, "Look for it to install" does the same with what you typed, and
`> get an app` starts one. Nothing comes from the AUR. On the live USB,
or before the first update, pacman has no package lists yet, and the
launcher says so (`reaper-get`).

Apps Arch doesn't carry, like Spotify, Zoom or Slack, come from Flathub
when Flatpak is set up with it (the installer's Everyday pack adds both).
They show by their own names, marked "Flathub", a little below Arch's own
when both have one; Enter runs `flatpak install flathub` for it, which
lists what comes with it and asks first. `> update` updates them with
everything else, and the session puts their entries in the launcher even
if nothing else did.

Start with `-` to remove one: `-gimp` lists your apps by that name, and
Enter opens a terminal that finds the package the app came from and runs
`sudo pacman -Rns` for it, which takes away what only it needed and asks
first; pacman refuses if something else still needs it, and Reaper OS's own
parts always stay. Your files in your home folder stay too. An app that
didn't come from pacman says where it came from instead, and a Flatpak goes
through `flatpak uninstall`, which asks first. `> remove an app` starts one.

### Focus

`focus` in the launcher (Super+Space) turns the hourglass for 25 minutes of
focus, `focus 50` or `focus 1h` for longer, and `> focus` does the same.
While it runs, the bar shows a lantern burning down instead of sand,
notifications and desktop sounds wait (critical ones still come), and the
reaper works beside you. When it runs out, a notification says how many came
in meanwhile; they are all in the dashboard. A click on the lantern stops it.

`quiet 1h`, `quiet 45` or `dnd 2h` in the launcher turns on quiet mode for
that long, and notifications come back by themselves after; the quick
settings tile shows when. `quiet` alone turns it on until you turn it off.
While it's on, a bell sits in the bar with how many it held (or when it
ends), and a click on it ends quiet mode. Settings > Time can make every
night quiet, 23:00 to 07:00; in the morning a notification says how many
came in overnight, and a click on the bell ends tonight's early.

A chat app that takes quick replies (KDE Connect's texts, Telegram, Signal
and others that ask for it) gets "reply" on its notification: type, Enter
sends it, Esc puts the line away, and the card waits while you type.

One app too chatty? Hover its notification and press "hush". Its pop-ups
and chimes stop for good, while its notifications still land in the
dashboard's list and its critical ones still come through. "Let ... notify
you again" in the launcher (type `hush`) undoes it. The list is
`~/.config/reaper-os/hushed`, one app a line.

### Game mode

When the focused window goes fullscreen and is a game (a Steam game, gamescope,
a Windows `.exe` under Wine, Proton, Lutris, Heroic or Bottles, or a window
class you list in `~/.config/reaper-os/games`, one per line), `reaper-game`
turns Hyprland's blur and window animations off and asks GameMode to work for
the game when it's installed (the Gaming choice). The shell holds desktop
sounds and all but critical notifications, which stay in the dashboard's list,
and the reaper sleeps. Once, as it starts, a plate in the top right corner
plays the reaper snuffing out his lantern (`art/gamemode_art.py`); it takes no
clicks or keys and is gone in under three seconds. Leaving the game, or
leaving fullscreen, puts blur and animations back as they were.
`REAPER_GAME_MODE=0` turns it off, `REAPER_GAME_MODE=all` counts every
fullscreen window, and `REAPER_GAME_CUTIN=0` keeps the plate away.

Adaptive sync (FreeSync, G-Sync compatible) is on while a game or a video
fills the screen (`misc.vrr = 3`) and off on the desktop, where some screens
flicker with it. If a screen still flickers in a game, turn "smooth games"
off in Settings > Access. "Lowest latency in games" there lets the game's
window tear while game mode is on: the frame shows the moment it's ready, at the cost of a tear line, and
the desktop never tears. Both are kept as `sync` and `tearing` in
`~/.config/reaper-os/look`.

Steam's small windows (the friends list, settings, a game's properties, an
install) float over the library instead of each taking half the screen, and
its toasts ("a friend is now online") sit in the bottom right corner without
taking the keyboard from what you're playing.

### The admin password

When an app asks to do something only the admin can (an update, the
battery limit in Settings > Power, a disk tool), it asks through Polkit,
and the desktop puts the question in the middle of a dimmed screen: what
the app wants, whose password allows it, and a box for the password. Enter
or Allow hands it straight to Polkit and empties the box; a wrong one says
"That wasn't it. Try again."; Esc or Refuse says no.

The prompt is the shell's own when Arch's quickshell was built with Polkit.
Once it's registered it leaves `$XDG_RUNTIME_DIR/reaper-polkit`; if that
isn't there twelve seconds into the session, Hyprland starts
hyprpolkitagent instead, so something always asks.

**Keys on the screen.** With a touchscreen, quick settings has a "Keys on
screen" tile, and the launcher has the same (`qs ipc call osk toggle` too).
It's a keyboard along the bottom of the screen you're on (Osk.qml,
OskPanel.qml), reserving its height so windows move up rather than hide
behind it. It never takes the keyboard focus: each key runs `wtype`, which
types into the focused window through Wayland's virtual keyboard. Shift once
is one capital, twice is caps lock; Ctrl applies to the next key; `?123`
swaps in digits and symbols with Tab, Esc and the arrows; del repeats while
held. It doesn't show by itself when a 2-in-1 folds over yet. The lock
screen can't show other windows, so with a touchscreen a tap on it brings
the same keys inside the lock itself, typing straight into the entry (Enter
unlocks); the entry moves up above them.

**What's busy.** Ctrl+Shift+Esc (or `busy` in the launcher) lists the apps
you're running, busiest first, with each one's share of the whole computer
and the memory it holds; Left and Right sort by CPU or memory. Every one of
your processes counts toward the nearest one above it with a window, so a
browser's tabs add up to the browser and a build to the terminal it runs in.
Enter asks "End Firefox?", and Enter again sends it SIGTERM, then SIGKILL to
what's left of it four seconds later. Hyprland, the desktop shell, sound and
the session's own services are listed but never offered. It reads nothing
while it's closed; open, it looks every two seconds (busy.js does the
counting, tested in art/test-busy.py).

**Changing your password.** Settings > About, "change your password": the
current one, then the new one twice. `reaper-settings password` takes the
two on stdin and runs `passwd` itself, inside `script` because passwd only
reads from a terminal, answering each prompt as it comes (it throws away
anything typed ahead). Its "unchanged", "too short" and "wrong current
password" come back in plain words. Sign in, the lock screen and the admin
prompt take the new one at once. On a Reaper OS install, `/etc/pam.d/passwd`
also has `pam_gnome_keyring`, so the keyring that apps keep their saved
passwords in changes with it and still opens when you sign in; with just
the rice, add that line yourself if your keyring opens at login. The VM
test changes a password this way against Arch's own PAM.

### Phone

Pick Phone in the installer (or `sudo pacman -S kdeconnect`), install the KDE
Connect app on your phone, be on the same network, and pair once from `phone`
in the launcher. After that the phone's notifications arrive as desktop
notifications, the clipboard is shared both ways, and the bar shows its battery
next to a small phone (rust when it runs low). A click on it opens KDE Connect
for files and settings; `ring` in the launcher makes the phone ring when it is
lost in the sofa. From a terminal: `reaper-phone send FILE`.

### Printing

An installed Reaper OS prints with no driver to find. A printer on the same
network shows up by itself (Avahi finds it, CUPS makes it a queue the first
time an app prints to it), and so does a USB one that speaks IPP over USB,
which is most made since about 2015 (ipp-usb). Settings > Printers lists them:
which one apps print to first, a test page, clearing a queue that's stuck,
and the printer's own page for its ink and paper. One it can't find by
itself, say on another part of an office network, goes in from "add one by
its address", which opens CUPS's own page and asks for your password. An older USB printer that
needs its maker's driver wants that driver from the AUR, then
`sudo lpadmin` or CUPS's page at http://localhost:631. From a terminal:
`reaper-settings printers`.

### Screenshots and marking them up

Print takes a region, Shift+Print the whole screen, and Super+Shift+S opens
the capture panel (region, window, screen, or record). Each screenshot is
copied and kept in Pictures/Screenshots. To catch a menu that closes when you
press a key, type `screenshot 5` in the launcher: the whole screen is taken
5 seconds later (2 to 60). Its notice has a Mark up button, and
Super+Shift+M marks up the last one: a quill, boxes, arrows, words, a crop,
and the veil, which turns what's under it into coarse blocks so a password or
an address can't be read back. Enter copies it and saves it beside the
original as `-marked.png`; the original is never changed. Ctrl+Z takes a mark
back, 1 to 6 pick the tools and C the colour.

Super+Shift+R records the screen, and pressing it again stops (the red dot
in the bar stops it too). A recording hears the computer's own sound, so a
game, a video or a call comes through; "Record the screen and your voice" in
the launcher mixes in your microphone too, for a game review or a
walkthrough (headphones keep the speakers out of the mic). Recordings are
kept in Videos/Recordings. From a terminal: `reaper-shot record screen
[sound|mic|both|quiet]`.

Super+Shift+C picks a colour off the screen (also the last tile on the
capture panel): click any pixel and its hex, like `#c7582e`, is copied, with
a notice that shows the colour and its rgb. Esc picks nothing.

Super+Shift+T copies the words in a region: drag over text in a picture, a
video or a window that won't let you select, and it's read and copied, with
a notice showing the first line. It needs tesseract and a language for it
(`sudo pacman -S tesseract tesseract-data-eng`; the Everyday pack has them),
and reads up to three installed languages, English first. All of it happens
on your computer.

Super+Shift+B reads a QR code or barcode: drag over it, on a web page, a
photo or a video call. A link is copied and its notice has **Open**. A Wi-Fi
code names the network and offers **Join**, and its password never goes into
the clipboard. Anything else is copied as text. It needs zbar (`sudo pacman
-S zbar`; the Everyday pack has it).

The launcher's `>` actions reach these too: `> text`, `> scan`, `> colour`,
`> mark up` and `> notes`.

### Pick up where you left off

While you work, the shell keeps a short list of the apps you have open and
the workspace each is on, in `~/.local/state/reaper-os/windows`, one
`WORKSPACE APP` a line. It's kept once a minute, and again when you log
out, restart or power off from the power menu. Only app names go in, never
what was open in them, and at most 12.

When a session starts and nothing is open after ten seconds, a notification
asks "Pick up where you left off?" and names the apps. Open them starts each
one on its own workspace, quietly, then takes you to the first. Ignore it
and it goes after a minute. Settings > Power has the switch that stops the
offer, and the file can be deleted any time.

### Who's listening

While an app uses the microphone or a camera, or your screen is being shared,
the bar shows a small mic, eye or screen next to the clock; hovering it names
the apps. It reads PipeWire's streams, so it covers browsers, Discord, OBS
and anything else that records through it. A browser's "Stop sharing" bar
floats small at the top of every workspace instead of taking half the
screen.

While the screen is shared, notifications are held as in quiet mode (only
critical ones pop up), so nothing private shows in a call or a
presentation. When the sharing stops, one notice says how many came in;
they're all in the dashboard.

### While the screen is locked

Notifications that come in while it's locked are counted on the lock screen
under the date, a line for each app ("3 from Discord"), urgent ones in rust.
Only who they're from and how many: what they say waits for the desktop.

What's playing shows just above the entry, in the lock's own letters, with
back, play or pause, and next; the pointer shows over those three though
it's hidden elsewhere, and the media keys work too. Accents come off
(Beyoncé reads BEYONCE); a title in a script the letters can't draw reads
"music playing" instead of blanks.

On a laptop the battery sits top right: the charge and a pixel cell that
empties, ember while it's plugged in, rust at 20% and under.

It never leaves you stuck at the password, the usual trouble after sleep on
other rices. A check that hangs (a sign-in module waiting on a device that
went away in sleep) gives up after twenty seconds and the box takes a
password again. A wrong password says "caps lock is on", or names the
keyboard layout when you have more than one and another is in use. And if
the desktop shell falls over while locked, `reaper-desktop` starts it again
and it locks at once (from a marker in `$XDG_RUNTIME_DIR/reaper-os`), rather
than leaving Hyprland's "lock screen died" page; three falls inside a minute
and hyprlock takes over the lock. Sleep also waits for the lock to be up
first (`inhibit_sleep = 3`), so waking never shows the desktop.

### Quick notes

Super+N opens one page of notes that's always there, kept in Documents as
`reaper-notes.md` so any editor can open it. It's written as you type. Start
a line with `- ` and Enter carries the dash on (Enter on an empty dash ends
the list); Ctrl+Enter turns a line into a task, `- [ ]`, and ticks or
unticks it, and the top of the page counts how many are done. Ctrl+D puts in
the date. `qs ipc call notes add "buy candles"` adds a line from a script.

### The clipboard

Super+V opens what you've copied, text and pictures, the last 200 (kept by
cliphist); pick one to copy it again. On Wayland the app you copy from holds
what you copied, so closing it used to leave nothing to paste. Now, when the
clipboard empties that way, the newest copy goes back on it
(`reaper-clip-keep`, run by `wl-paste --watch`). A clear on purpose, such as a
password manager wiping a password, stays cleared, and copies an app marks
as secret never go into the history.

### The weather in the graveyard

Name your town on the dashboard and the graveyard takes the weather from
outside: rain in three depths that splashes on the ridge, storms with
forked pixel bolts striking the hills behind the ruins, fog rolling low over the graves,
snow in any season it actually snows, and an overcast that hides the moon and
the sun. The crows keep to the trees in the rain. Lightning is off when motion
is turned down in Settings > Access, and it never flashes more than twice in
a second.

With a town named the weather is looked up every 30 minutes, one small request
to Open-Meteo with the place rounded to about a kilometre and no account. If
it can't be reached for three hours the graveyard goes back to clear rather
than raining forever. Without a town nothing is asked and winter snow follows
the season as before. Settings > Look, "the real weather in the graveyard",
turns it off (the line `weather off` in `~/.config/reaper-os/look`).

### Your own colours and screens

Settings > Look sets the season on the hill (by the month, or one you pick)
and whether apps wear the graveyard palette. That is `reaper-apptheme on|off`:
it points `~/.config/gtk-3.0/gtk.css` and `gtk-4.0/gtk.css` at the palette in
`/usr/share/reaper-os/gtk`, switches the GTK theme to adw-gtk3-dark only if
it was still the default, and Qt apps follow through Qt's GTK platform theme
(with `gtk3` installed). A `gtk.css` or theme of your own is left alone, and
`off` undoes only what it did.

Settings > Screens has, for the picked screen, a bar switch, a reaper switch
(off, he keeps to your other screens; the lock screen still has him), the hour its
graveyard keeps (follows the clock, or always night, dawn, day or dusk) and
its season. They are saved as soon as you change them, as lines in
`~/.config/reaper-os/look`:

```
screen HDMI-A-1 bar off
screen HDMI-A-1 reaper off
screen HDMI-A-1 time dusk
screen HDMI-A-1 season winter
```

### Add-ons

An add-on is a folder in `~/.config/reaper-os/addons` with a `bar.qml` (a
widget in the top bar, left of the tray), a `panel.qml` (shown over the
desktop when its bar widget is clicked) or both, and an optional one-line
`about`. Each is a plain QML `Item`; declare any of `fontFamily`,
`titleFamily`, `fontScale`, `fontBold`, `pixel`, `barHeight`, `colors` and
`animate` as properties and the desktop fills them in, so the add-on follows
Settings > Look. `pixel` is the size of one art pixel; declare it `real`,
since with fractional scaling it isn't a whole number (2.4 at 125%). A bar widget can have `signal panelRequested()` and a panel
`signal closeRequested()`.

```
reaper-addon new clock2     # start one from the moon example and open it
reaper-addon list           # name, bar, panel, on or off, about
reaper-addon off clock2     # or on; Settings > Add-ons has the same switch
reaper-addon reload         # after you edit one
reaper-addon open clock2    # show or hide its panel
```

An add-on that fails to load is skipped and the rest carry on; the error is
in `~/.local/state/reaper-os/shell.log`. Add-ons run inside the desktop with
your rights, like any program, so add only ones you wrote or trust.

## Coming from another rice

Switching rices often leaves the old one half there: its bar or idle daemon
started by systemd at every login, its notification daemon taking the slot,
a portal setting that breaks the file picker, links into a dotfiles folder
you deleted, a GTK theme, icons or pointer you uninstalled, a `GTK_THEME` in
`~/.config/environment.d`, a `gtk.css` loading a colour file that's gone.
Two idle daemons is how a lock screen from an old rice turns up after sleep
and won't take your password.

`reaper-clean` finds those and says what each one breaks, changing nothing.
`reaper-clean --fix` (or `>clean` in the launcher, which asks first) clears
them without deleting anything: files are moved to
`~/.local/state/reaper-os/clean/<time>/`, services are disabled, only the
theme lines of an environment file are commented out, a missing theme setting
goes back to its default, and the notification daemon gets a stand-in that
starts nothing. `reaper-clean --undo` puts the last run back. A notice comes
once at login when something new turns up, and `install-rice.sh` lists them
and asks before going on (say no if you still use that rice).

## Just the rice

Already on Arch with your own setup? Clone this repo and run

    ./install-rice.sh

as your normal user (it uses sudo when it needs to). It builds
reaper-os-desktop from this checkout and installs it, after a full system
upgrade so nothing is left half updated. It asks two things, both off unless
you say yes: the boot splash (it only switches Plymouth to the reaper theme if
`plymouth` is already in your mkinitcpio HOOKS, and tells you how otherwise)
and turning on Bluetooth. If a deathreaper checkout is at `$DEATHREAPER_SRC`
it offers the companion too; without it you get the whole desktop, minus the
reaper in the corner.

Nothing of yours is touched. Reaper OS is its own session: pick **Reaper OS**
at your login screen and your usual Hyprland session is still there beside
it. Your `~/.config/hypr` is never read or written. To change the Reaper
session itself, put your own files in `~/.config/reaper-os/`:
`hyprland.lua`, `hyprlock.conf` or `hypridle.conf` replaces the shipped one.
Hyprland 0.57 reads Lua only, so the session config is `hyprland.lua`; yours
can start with `require("/usr/share/reaper-os/hypr/hyprland")` and add to it.
An old `~/.config/reaper-os/hyprland.conf` is no longer read.

    ./install-rice.sh --remove

takes off every package it installed (it keeps a note in
`~/.local/state/reaper-os/rice-installed`) and puts your old Plymouth theme
back. `--yes` skips the questions, `--splash` / `--no-splash` answer that one
up front.

## Art

Everything is pixel art drawn from code, after the moodboard: a small hooded
reaper with a tattered cape and a wooden scythe on a grassy graveyard slope,
a huge moon and a ruined cathedral behind him, mist and pines below, an old
tree dropping rust-red leaves. One 32-colour palette taken from the moodboard
(ink, slate, taupe, cream, ochre, rust; no purple), Bayer ordered dithering,
rim light on the moon side, and whole-number scaling only so every pixel
stays crisp. With fractional scaling (125%, 150%) the graveyard is drawn in
the screen's real pixels and shrunk back, so an art pixel is still a whole
number of them instead of alternating 4 and 5; the bar, the panels and the
lock screen's clock pick the nearest whole number of real pixels the same way
(3 at 125%) (art/test-scaling.py), and so do mark up, add-on panels and the
game mode cut-in. A marked-up screenshot is saved at its own pixels whatever
the scaling (art/test-markup.py at 125% and 150%).
The graveyard's layers are drawn one texel per art pixel into one picture,
lined up on the art's grid, and that picture is blown up to the screen with no
smoothing: the same pixels as drawing every layer at screen size, for about
half the CPU when there's no graphics card (art/test-wallpaper-cost.py).
Regenerate with:

    python3 art/reaper_sprite.py      # companion sprite sheets
    python3 art/graveyard.py layers   # both scenes' parallax layers, wallpaper.png and wallpaper-day.png
    python3 art/boot_art.py splash    # Plymouth frames
    python3 art/os_art.py             # boot menu, cover, locks, icons, portraits, bar, gravestones
    python3 art/lock_art.py           # the living lock's clock, font, password box
    python3 art/installer_art.py      # the installer's terminal banner
    python3 art/sound_art.py          # the sounds

- **The reaper** has ten moods, told by his cape, eyes and scythe with no
  text: idle (breathes, cape stirs, blinks), sleeping (sits hunched, scythe in
  the grass), curious (tilts his hood one way then the other), working (sweeps
  the scythe), excited (hops, cape flaring), concerned (wrapped tight, eyes
  drooping, a small tremble), alert (stands tall, cape snapping up, eyes
  wide), rain (hunched, hood drooping, cloak soaked dark, drips off the brim,
  hem and blade) and snow (snow on his hood and scythe, his breath showing,
  and now and then he shakes it off) and listening (eyes shut, nodding on the
  beat, swaying, the scythe tapping along) while music plays. With nothing else on his mind he feels
  the weather on the hill, and the first strike of a storm makes him jump.
- **Wallpaper**: the scene drawn at 480x270 (with a 16 px margin each side),
  cut into 15 depth layers. When you switch workspace (1 to 5 span the whole
  range) the layers shift by whole art pixels, near ones more than far ones, so the scene has depth.
  Clouds and two banks of mist drift at different speeds, and a low, torn
  storm cloud races across the moon faster than anything else in the sky.
  The grass sways, stars sparkle and leaves fall. Candles burn on two graves
  (one cluster on the near slab), each flame flickering on its own, embers
  lift off them and cool from gold to rust, and firelight moves deep in the
  ruins behind three of the arches at night. The reaper in the scene sleeps between 1 and
  6 at night. It's cheap: about 270 KB of PNGs drawn by Qt Quick at 12 frames
  a second, no video decoding, and all of it stops while two or more windows
  or a fullscreen window cover the desktop, and under 20% battery when
  unplugged. `REAPER_WALLPAPER_MOTION=always|never|auto` (default auto) or
  `REAPER_STILL_WALLPAPER=1` override that. If Quickshell can't run it,
  `reaper-desktop` falls back to swaybg with the still.
- **Day and night**: the graveyard has a daytime too. The same palette, one
  step lighter along each colour ramp, a pale sky, a flat sun low over the
  ruins, warm mist, and a few crows flapping across now and then (no moon,
  no stars, nothing glowing). By default it follows the clock (day from 06:00,
  night from 18:00; set `REAPER_DAY_START` and `REAPER_NIGHT_START` to move
  them). The sun or moon glyph in the bar cycles auto, day and night, with an
  ochre underline when you've pinned one; `reaper-mode day|night|auto|toggle`
  and the launcher do the same. The change sweeps across the screen as an
  ordered-dither dissolve over about three seconds, and both scenes share one
  12 fps clock, so it costs no more than one. The lock screen and the still
  fallback follow the mode too.
- **Dusk and dawn**: following the clock, the graveyard also passes through a
  rust dusk with the sun sinking behind the old bridge, the first stars and
  lit windows in the ruins, and a grey, misty dawn with a pale sun. Each lasts
  45 minutes either side of the change (`REAPER_TWILIGHT_MINUTES`, 0 to 180),
  and each dithers into the next. `reaper-mode phase` says which one it is.
- **The reaper on the hill** reacts to you: he looks up when a notification
  arrives (unless quiet mode is on), startles at a critical one, worries when
  the battery is under 20% and unplugged, perks up when you plug in, glances
  over when you open the launcher or quick settings, dozes after two minutes
  without input (hypridle tells him) and sleeps through the small hours.
- **Quick settings** (`Super+A`, or click the network or battery in the bar):
  a pixel panel with Wi-Fi, Bluetooth, day and night, quiet mode, sounds and
  ambience tiles, a VPN tile once you've added one (it switches off the one
  that's on, or on the first you added), a hotspot tile on a computer
  with Wi-Fi and an airplane mode tile
  (right-click Wi-Fi, Bluetooth or VPN for the Settings window), volume and
  brightness sliders of ember cells (drag, click or scroll), and whatever is
  playing, with previous, play and next. Quiet mode holds back everything but
  critical notifications and counts what it held. The media keys work through
  the same player. A connected headset, earbuds or mouse that reports its
  battery shows it on the Bluetooth tile ("80% · Bone Buds"), and one
  notification says so when it drops to 15% (it warns again only after a
  charge past 30%). That comes from quickshell's Bluetooth module, which
  follows BlueZ's own changes, so nothing is polled.
- **Settings** (`Super+,`, "> settings" in the launcher, or a right click on
  Wi-Fi or Bluetooth in quick settings): one pixel window, no terminal.
  Wi-Fi lists what's in reach with its strength; Enter joins, a locked one
  asks for its password in place (it goes to NetworkManager over a pipe, never
  on a command line), saved ones can be left or forgotten. "share" on a
  saved network shows it as a code: point a phone's camera at it and the
  phone joins without anyone typing the password ("share the hotspot" does
  the same while the hotspot is on; Esc goes back to the list). "Share this
  Wi-Fi as a code" in the launcher opens it for the network you're on. A network
  that needs a user name too can't be shared this way. On a hotel,
  airport or café network that shows a sign-in page first (NetworkManager's
  connectivity check, which Arch points at `ping.archlinux.org`, comes back
  "portal"), a notification offers Sign in, and "> sign in" stays in the
  launcher until you're through. It opens the page in your browser, looks
  again every few seconds for three minutes, and says once when you're
  online. Your VPNs are listed under the networks, to switch on, off or
  forget, and a WireGuard `.conf` or OpenVPN `.ovpn` file in Downloads (the
  one a VPN service lets you download) is offered with "add this VPN": it
  goes to NetworkManager switched off, named after the file, so it takes
  over your traffic only when you switch it on. While one is on, a key
  shows in the bar (hover for its name), and the launcher has "Switch on"
  or "Switch off" for each. "Share your internet over Wi-Fi" in the
  launcher turns the Wi-Fi adapter into a hotspot for your phone or a
  friend's laptop; a notification gives its name and password, which stay
  the same each time, and a small mast shows in the bar until "Stop sharing
  your internet". Most adapters can't join a network and share at once, so
  it suits a computer on a cable. Airplane mode switches every radio off
  at once: the laptop's airplane key, its quick settings tile or "Airplane
  mode on" in the launcher. A small plane shows in the bar and the popup
  says which way it went; switching it off brings the Wi-Fi back, and
  Bluetooth only if it was on before. Bluetooth lists your
  devices and finds new ones, then pairs, trusts and connects in one go.
  Screens are drawn as they sit; change the size, zoom, turn and place of
  each (place can also be "same picture as" another screen, for a projector
  or a TV), or switch one off, and it asks "keep these?" and goes back by itself
  after 15 seconds, so a black screen fixes itself. The keyboard takes up to
  four layouts (search to add one; Alt+Shift switches), and under them how
  soon and how fast a held key repeats, and whether Num Lock is on when you
  sign in (`reaper-settings keys`). Mouse sets the pointer's speed, the
  touchpad's natural scrolling and tap to click, and can hide the pointer
  while you type until the mouse moves again. On a touchpad, three fingers
  sideways move between workspaces as the fingers do, three fingers up open
  the overview (Super+Tab) and three down the launcher, and three fingers
  pinched apart or together work the magnifier. Four fingers are for the
  window: sideways to the next one or the one before, up to fill the screen
  and keep the bar (again to put it back), and down to close it, the window
  fading as the fingers go, so lifting them early keeps it. Two-finger
  pinches stay with the app. The key sheet (Super+/) lists them all. The
  laptop's touchpad key, the switch on the Mouse page or "Touchpad off" in
  the launcher turns the touchpad off while a mouse does the work, with a popup that says which
  way it went (`reaper-settings touchpad off`). It's never saved: the next
  sign-in brings it back, so a mouse that breaks can't leave you stuck.
  On a 2-in-1 laptop the screen turns as you turn it, folded into a
  tablet or stood on its side, and the touchscreen and a pen turn with it
  (`reaper-rotate`, through iio-sensor-proxy). The rotation lock button, the
  Rotation lock tile in quick settings, or "Lock the screen's rotation" in
  the launcher, holds it as it is. A
  computer with no accelerometer runs none of this.
  Power sets how full a laptop's battery
  charges: full, 80% or 60%, for a laptop that lives plugged in, and how
  worn the battery is: what it holds against new, and how many charges it
  has been through when the laptop counts them. It goes
  through `pkexec` to `/usr/lib/reaper-os/reaper-battery-limit`, which takes
  only those three numbers and writes only the battery's charge thresholds;
  polkit lets the person at the computer do it without a password, and it's
  set again at login where the laptop forgets it. Time moves the time zone
  (type part of a city's name; timedated may ask for your password), shows
  the clock as 21:30 or 9:30 PM in the bar, the dashboard, notes and on the
  lock screen, and keeps the computer's hardware clock in local time when
  Windows shares the computer, so neither shows the time hours off after the
  other (`reaper-settings time`). The reaper works while
  it waits and looks pleased or worried at the result. Everything goes
  through `reaper-settings`, which you can run yourself; screens and the
  keyboard are kept in `~/.config/reaper-os/settings.lua`, which the Hyprland
  config reads at login. Until you pick a layout, the desktop uses the one
  chosen at install.
- **Lock and idle**: with fprintd and an enrolled finger (`fprintd-enroll`), the
  lock screen also listens for a fingerprint through its own PAM service,
  `/etc/pam.d/reaper-lock-finger`, beside the password box. Idle rules
  (`hypridle.conf`, through `reaper-idle`): the reaper dozes at 2 minutes, on
  battery the panel dims at 5, the screen locks at 10 and goes dark at 15,
  and on battery the laptop sleeps at 20. Plugged in, it never sleeps by
  itself. Settings > Power changes each of these: lock after 1 minute to an
  hour or never, the screen off the same, sleep on battery and sleep plugged
  in (a desktop's one sleep). They're kept in `~/.config/reaper-os/idle`,
  and the panel dims a little before the first of them. Brightness keys use the laptop panel, or a monitor over DDC/CI
  with ddcutil.
- **Look and Access** (two pages of Settings): pick the font every panel
  uses (Pixel, Jersey 10, set on the same grid as the art; Blackletter,
  Jacquarda Bastarda 9; Clear, Atkinson Hyperlegible, made for low vision;
  Easy reading, Lexend; or your terminal's monospace), the text size from
  80% to 150%, and whether titles are set in Jacquard 12's old script. Access
  holds the text size again, the pointer size (24, 48, 64 or 96: the Reaper pointers are drawn on a
  16 pixel grid and scaled by whole pixels, by `art/cursor_art.py`), less movement
  (panels, the login slash and Hyprland's own animations just appear) and
  sound effects. Super+= magnifies the screen around the pointer (half again
  per press, up to eight times), Super+- steps back and Super+0 returns to
  normal size. Changes show everywhere at once and are kept as plain
  `key value` lines in `~/.config/reaper-os/look` (font, size, titles, motion,
  cursor), which Look.qml reads. The fonts are installed to
  `/usr/share/fonts/reaper-os`, all under the SIL Open Font License.
- **Companion**: deathreaper's corner overlay runs its pixel renderer, so the
  reaper on your desktop is the same sprite, and his mood follows the system
  through reaperd's feed: alert when a service has failed, concerned on heat,
  low battery, memory or disk pressure or lost network, excited for a few
  seconds when the charger or network comes back, working under load or while
  the assistant thinks, curious when updates or a reboot are waiting, asleep
  late at night. His lines appear on a small pixel plate.
- **Top bar**: a strip of the night sky with a torn hem like the reaper's
  cape. Left: the reaper's hood, which opens the launcher, then one candle per
  workspace, lit and flickering for the one you're on, smouldering where
  windows wait, cold where it's empty; click one to go there. A candle that
  lights and bobs on another workspace has a window asking for you, like a
  link you opened landing in the browser there. Middle: the day
  and the time. Right: waiting updates, sound (scroll to change it), network
  and battery, all drawn as pixel glyphs that turn rust when something's
  wrong. It reads reaperd's feed every 5 seconds and PipeWire's volume; the
  flame stops under a fullscreen window.
- **Launcher**: Super+Space or a tap on the hood. The reaper leans in, head
  tilted, and glances each time you type. Names that start with what you
  typed come first, then names that contain it, then generic names and
  keywords. Up and Down or Tab move the ember, Enter opens, Esc or a click
  outside closes. Start with `>` for actions (day, night, follow the clock,
  show or hide the reaper, lock, power). Type a sum like `12*7+3` and it
  answers; Enter copies the answer. `5 ft in cm`, `70 f to c`, `2 gb in mb`
  or `3 cups in ml` converts on the spot, worked out on your computer.
  Below the apps sits "Search the web", which opens DuckDuckGo with what you
  typed only when you pick it; nothing you type leaves the computer before.
- **Motion**: every panel the shell draws (launcher, power menu, volume
  popup) dithers in and out in the art's own Bayer pattern rather than
  fading see-through, and stays on screen until it has gone; keys and clicks
  go back to your windows the moment it starts closing. The launcher drops
  into place and its ember glides between rows; the power menu's stones rise
  out of the grass one after another and sink before acting; notifications
  slide out before they go and the rest glide up. The parallax uses the same
  length and curve as Hyprland's workspace slide, and Hyprland leaves the
  shell's layers to animate themselves. `REAPER_REDUCED_MOTION=1` makes all
  of it (and the login slash) happen at once.
- **Mouse**: scroll over the candles to walk workspaces, click the speaker to
  mute, scroll it for volume (once per notch, so touchpads don't race). In
  the launcher the wheel walks the list, the mouse only picks a row when it
  actually moves, and Ctrl+N/P, Ctrl+J/K, Page Up and Page Down work too.
- **Power menu**: `Super+Escape`, right-click the hood, or `>power` in the
  launcher. Gravestones rise out of the dark: lock, sleep, hibernate, log
  out, restart, shut down. Sleep stands where the computer can sleep and
  hibernate only where it can hibernate (logind's CanSuspend and
  CanHibernate, asked each time the menu opens). Sleep and hibernate lock
  the screen first, so waking always comes back to the lock. A candle sits
  on the chosen one; Left and Right move it, Enter picks, Esc closes.
- **Volume and brightness**: a small pixel plate of 16 embers at the bottom
  when the volume, mute or brightness changes, gone after a moment. The
  brightness keys run `reaper-brightness`, which needs `brightnessctl`.
  Muting the microphone (Super+M or the mic key) shows the same plate with
  "microphone muted" or "microphone on" in words.
- **Notifications**: the desktop shell is the notification server. Cards slide
  in at the top right as pixel panels with the reaper's portrait (calm, sleepy
  for low priority, eyes flaring for critical) and a line of fire along the
  bottom that burns down until the card goes. Hover to keep one, click to
  dismiss it. Critical ones stay until dismissed. Run no other notification
  daemon (mako, dunst, swaync) alongside it.
- **Login slash**: when Hyprland starts, a scythe cut crosses the screen and
  the cover burns away from the cut in chunky pixels, in hard rust bands with
  scorch and sparks, showing the desktop. It's a GPU shader
  (`quickshell/slash.frag`, compiled to `slash.frag.qsb` with `qsb`; check.sh
  says if the two drift apart) that snaps every calculation to the art's pixel
  grid. It never takes input, plays once per login, and is skipped with
  `REAPER_NO_SLASH=1`.
- **Its own name**: the live medium and a whole-OS install call themselves
  Reaper OS (`NAME`, `ID=reaperos`, `ID_LIKE=arch`), so fastfetch, the boot
  banner and anything that reads os-release say so. The filesystem package
  owns `/etc/os-release`, so a tmpfiles rule points it at Reaper's copy each
  boot; an update that restores the Arch name lasts only until the next boot.
  Just the rice never touches it.
- **Boot splash** (live medium and installed system): the moodboard's evolution row, set in
  the graveyard. Between a leaning headstone and grave candles, under a moon
  with storm scud tearing across it, an ember flickers on the grass, burns up
  into a small hooded wisp holding the flame, and the wisp burns up into the
  reaper, his cape snapping open as he arrives. That plays once; then he
  idles in an eight-second loop with no seam while a line of fire fills a
  pixel track under him. A pixel password box appears if you encrypt the disk.
- **Boot menu**: the reaper and the moon above the BIOS menu, at 2x.
- **Lock screen** (`Super+L`, after 10 minutes idle or before sleep; the
  screen turns off at 15): the living graveyard keeps moving (candles, embers,
  storm scud, grass) at whatever time of day it is, with the reaper asleep in
  the grass, a carved pixel clock and the date in the sky, and a notched
  password box low in the dark ground, all at the scene's own pixel size. He
  stirs as you type, works while your password is checked, worries and the
  box shakes when it's wrong, and wakes glad when it's right, as the clock
  and box dither away. It's the shell's own lock (Wayland session lock, PAM
  service `/etc/pam.d/reaper-lock`, which includes `login`); the wallpaper
  stops behind it. If the shell can't take the screens within four seconds,
  `reaper-lock` uses hyprlock with a still of the same scene instead, and
  `REAPER_LOCK=hyprlock` or a `~/.config/reaper-os/hyprlock.conf` always
  means hyprlock. If the shell ever dies while locked, Hyprland allows a new
  lock to take over: from a TTY, `hyprctl --instance 0 dispatch exec
  reaper-lock`. No idle lock on the live ISO. A `~/.config/reaper-os/hypridle.conf` wins.
- **Icons**: `reaper-os` in hicolor, the hooded head with ember eyes under a
  bone blade, at 16 and 32 px, scaled by whole numbers up to 512.
- **Terminal** (`Super+Enter`): foot in the moodboard palette. It is a small fraction of
  kitty's size and starts fast. If you have a foot.ini of your
  own, `include=/usr/share/reaper-os/foot/reaper-os.ini` at its top keeps the
  theme. If you have a kitty.conf and kitty installed, kitty opens instead
  (`include /usr/share/reaper-os/kitty/reaper-os.conf` keeps the theme there).
- **Windows**: square corners, rust and ochre borders on the focused window,
  slate on the rest, one light blur pass.

## Unchecked

Written without access to Arch's package repos, so check on first build:

- On hardware, the common-snag fixes: a file picked in Chrome and in a
  Flatpak reaches the app; the keyring unlocks at login (VS Code keeps its
  GitHub sign-in after a reboot); an NVIDIA desktop wakes from sleep with its
  screen; at 150%, an X app like Steam is sharp; closing a laptop lid and
  opening it shows the lock first, never the desktop (`inhibit_sleep = 3`).
- Super+P with a real projector: each step, and that a mirrored screen
  goes back side by side cleanly.
- VPNs with a real WireGuard and OpenVPN file: that the import names it after
  the file, that it ends up off, and that switching it on and off from
  Settings > Wi-Fi works; and the magnifier and Super+M with a real mic.
- A recording with your voice on real hardware: that the game and the mic
  both come through in step, and that your sound stays on your speakers
  afterwards.
- The touchpad key on real laptops: some send it with Super+Ctrl held,
  which is bound too, and a few switch the touchpad off in the firmware
  themselves, which this would undo.
- Screen rotation on a real 2-in-1: which way each accelerometer calls
  "left-up", since a few are mounted the other way round.
- The airplane key on real laptops: that it reaches Hyprland as
  XF86RFKill rather than being handled by the firmware too, which would
  switch the radios twice.
- The hotspot with a real adapter and a phone: that it starts, that the
  phone joins with the password in the notification and gets online, and
  that the next login doesn't start it by itself.
- The Wi-Fi code with real phones: that an iPhone's and an Android camera
  both read it off the screen and join, a WPA3 network included.
- The bar's mic, eye and screen with a real call (Discord, a browser on
  Meet) and a screen share through the portal; the sharing bar's title as
  Firefox and Chrome write it today; a notification sent during the share
  waits, and the notice after it counts it.
- Pick up where you left off: that a terminal, Firefox and Files come back
  on their workspaces after a reboot, and that an app whose window class
  differs from its desktop file (Chrome, Steam) is still found.
- Electron apps (VS Code, Discord) on Wayland with
  `ELECTRON_OZONE_PLATFORM_HINT=auto`, sharp at 150%; a Java app (IntelliJ)
  drawing its window rather than a grey box; the backtick key's name `grave`
  for the pocket on non-US layouts.
- In a session: a Save As dialog and the portal's file picker float, and
  Firefox's picture-in-picture sits pinned in the bottom right corner
  (`move` with `window_w`, `monitor_w`).
- The time zone changing on the clocks already showing, without signing in
  again; the polkit password prompt for it; Windows showing the right time
  after a dual boot with the Windows switch on.
- The disk notice on a real disk that fills up, and Make room's terminal
  opening from it.
- The three- and four-finger swipes on a real touchpad: how far a swipe has
  to go, whether sideways goes the way the fingers do, and whether the
  four-finger close feels too easy to start by accident.
- The three-finger pinch for the magnifier on a real touchpad, and how far
  the fingers have to spread before it zooms.
- Getting an app from the launcher on an installed system: pacman's prompt
  in the terminal, and the app showing in the launcher once it's in.
- Firmware on real hardware: whether `fwupdmgr get-updates --json` lists a
  laptop's pending firmware with a `Releases` entry per device as the count
  expects, and whether `fwupd-refresh.timer` has fetched the lists by the
  first weekly notice.
- Flathub in `+`: whether `flatpak search` answers within the 3 seconds the
  launcher waits, once its lists are fetched after the first install, and
  whether a system install asks for the password through the shell's prompt.
- The memory notice on a real machine that runs out: whether it comes before
  the desktop stalls, and whether the app it names is the one to close.
- The idle times from Settings > Power on a real session: hypridle starting
  again with the new rules, and a desktop sleeping plugged in.
- Apps set to start at sign-in, on a real login: which of the
  `/etc/xdg/autostart` entries Everyday's packages bring start too, and
  whether any of them opens a window nobody asked for.
- On a laptop: the charge limit taking (ThinkPads, ASUS, Dell and others
  that have `charge_control_end_threshold`), and pkexec running the helper
  at login with no password prompt.
- On hardware: a USB stick plugged in is mounted and opens in Thunar, which
  rests on xfconfd, started over D-Bus, seeing the session's
  `XDG_CONFIG_DIRS` and reading the defaults there.
- In a session: an app that copies and then quits (copy in a browser, close
  it, paste in the terminal) leaves its copy to paste; `wl-paste --watch`
  reporting the empty clipboard as `nil` when its owner leaves.
- On a laptop: the lid switch's name (`switch:on:Lid Switch`; some ARM
  laptops call it `gpio-keys`), and the laptop's screen going off and back on
  with a second screen plugged in.
- On hardware: a network printer shows up in Print Settings and in an app's
  print dialog with no driver; adaptive sync turns on for a fullscreen game
  (`hyprctl monitors` shows `vrr: true`); with lowest latency on, a game's
  window reports tearing in `hyprctl monitors`.
- `adw-gtk-theme` in the PKGBUILD depends (the name of adw-gtk3 in [extra]),
  and Qt's `gtk3` platform theme plugin picking up the palette.
- Every name in the Reaper OS block of packages.x86_64 and in the PKGBUILD
  depends exists (quickshell, hyprpolkitagent, xdg-desktop-portal-hyprland in
  particular). makepkg or mkarchiso will name any that don't.
- `reaper-install`: the archinstall config was written against archinstall's
  current source (field names and values checked there), but it hasn't been
  run. `greetd-tuigreet` should be in [extra].
- `checkupdates` (pacman-contrib) inside the reaperd user unit, with the
  drop-in's network and memory allowances.
- The Plymouth script theme (frame cycling, `%` and the boot progress
  callback) and the archinstall `plymouth` setting (newer archinstall); the
  BIOS menu colours over the new splash.
- The wallpaper's Hyprland hooks: `Hyprland.monitorFor`, a workspace's
  `toplevels` and `hasFullscreen` (used to pause when the desktop is covered).
  Scene.qml itself renders identically to the Python composer offscreen.
- Fractional scaling read from the window's `devicePixelRatio` under
  Hyprland's fractional-scale protocol (tested here with Qt's own scale
  factor). The game mode cut-in and add-on panels follow the same rule but
  run only inside Quickshell, so they're checked by reading, not by a test.
- The notification server (Quickshell.Services.Notifications) and the
  companion's pixel renderer inside Quickshell; both were previewed only as
  plain Qt Quick.
- The bar's and launcher's Quickshell halves (Bar.qml, Launcher.qml):
  `Hyprland.workspaces`, `Hyprland.dispatch`, `PwObjectTracker` and the
  default sink's volume, `GlobalShortcut` with `bind = $mod, SPACE, global,
  reaper:launcher`, `DesktopEntries` and `Quickshell.iconPath`, and the input
  mask that lets clicks through the bar's hem. BarContent.qml and
  LauncherPanel.qml themselves were rendered offscreen.
- Day and night: `Mode.qml` is a `pragma Singleton` found by its file name
  with no qmldir; `FileView` with `watchChanges` on the mode file;
  `layer.effect` with a `ShaderEffect` (dither.frag.qsb) inside Quickshell.
  The scenes and the sweep were rendered through Qt offscreen.
- The power menu's and popup's Quickshell halves: `GlobalShortcut` for
  `reaper:session`, `Hyprland.dispatch("hl.dsp.exit()")` (Lua dispatch since 0.57), `IpcHandler` for the
  brightness popup (`qs -p ... ipc call osd brightness N`), the default
  sink's `audio.volume` and `muted`, and `Quickshell.clipboardText` for the
  launcher's sums. SessionPanel.qml and OsdPanel.qml were rendered offscreen.
- Region masks that shrink to nothing while a panel closes.
- makepkg's `name::path` renames in the desktop PKGBUILD's sources, used so
  the day scene's files don't collide with the night ones.
- hyprlock and hypridle: `--config` on both, and the label and input-field
  options in hyprlock.conf, against the versions the ISO pulls in.
- Quick settings' Quickshell half: the parsing of `nmcli -t`, `bluetoothctl
  show` and `devices Connected`, and `brightnessctl -m`; `Quickshell.Services.Mpris`
  for the music section and the media keys; NetworkManager and bluez enabled
  by the installer. QuickPanel.qml was clicked through offscreen.
- The Settings window's system half: `nmcli --ask` taking a new network's
  password on stdin, `bluetoothctl pair` with devices that want a PIN typed,
  `hyprctl eval` with `hl.monitor` and `hl.config({ input = ... })` changing
  screens and the layout live (read from Hyprland 0.57's source), and
  `hyprctl -j devices` giving the layout. reaper-settings was run against
  stand-ins for nmcli, bluetoothctl and hyprctl, and SettingsPanel.qml was
  clicked through offscreen.
- The living lock: `WlSessionLock` and `WlSessionLockSurface`, `PamContext`
  with `config: "reaper-lock"`, what `qs ipc call lock secure` prints (the
  script expects `true`), and `misc:allow_session_lock_restore`. LockView.qml
  was typed into offscreen. Try `Super+L` once with a second TTY at hand.
- The lock's music line and battery from `Quickshell.Services.Mpris` and
  UPower inside the lock surface, and whether the pointer shows over the
  music buttons there; LockView.qml was clicked through offscreen.
- Settings > Sound's apps: PipeWire stream nodes with `media.class`
  `Stream/Output/Audio` and their own volume; the page was clicked through
  offscreen with stand-in streams.
- A real Bluetooth headset switching between music and calls
  (`reaper-settings bt-audio`, tested with a stand-in `pactl`), and whether
  `api.bluez5.address` is on its PipeWire node so the row finds it.
- How much noise Clean up my voice takes out on a real microphone, and
  whether it stays the default after a Bluetooth headset connects.
- hypridle's two-minute `ipc call reaper doze` and `wake` listener.
- The welcome, key sheet and sound inside Quickshell: `Process` exit codes
  for the welcome mark, `GlobalShortcut` `reaper:keys` with `bind = $mod,
  slash`, `pw-play --volume` and its loop restarts, `n.hints` for the
  update notification's category. WelcomePanel.qml and KeysPanel.qml were
  clicked through offscreen; the sounds were never heard on speakers.
- Snapshots on real hardware: a big update's snapshot and the boot
  partition's room for three kernel copies (1 GiB is plenty for the zen
  kernel, tighter with NVIDIA's initramfs), and the keep prompt's `pkexec`
  through the shell's admin prompt.
- Earbuds' battery with real headphones: most report it only with BlueZ's
  battery support (`Experimental = true` on older BlueZ); a Sony or AirPods
  pair as a test.
- Settings > Apps against a full desktop's apps: Chromium and Firefox both
  installed, and an app that hands the web to another (an Electron app's
  own links).
- Settings > Apps > what starts when you sign in, with Discord or Steam's
  own "start with the computer" switch: whether turning it off here and the
  app's switch agree.
- The Wi-Fi sign-in offer on a real captive portal, and whether
  `NetworkManager --print-config` gives the check address without root.
- The Steam rules with Steam itself: its titles were taken from what Steam
  shows, never checked on a running Steam here.
- Safely remove with real USB sticks and SD cards: two partitions, a
  locked (LUKS) stick, and one held open by a terminal in it.
- Empty the trash with a file manager's Trash on a second drive, and with
  files that aren't yours (a root-owned leftover gio can't remove).
- The admin prompt with a real `pkexec`: a wrong password and a second try,
  fingerprint as the first step (fprintd), and two admins to choose from.
- reaper-update against the real GitHub repo (sign-in for a private repo),
  and the user timer starting from `exec-once`.
- The GitHub build's first full run: mkarchiso inside a privileged Docker
  container on GitHub's runner, and the ISO fitting under the 2 GB release
  asset limit.
- The two installers were walked through with every command stubbed, never
  for real. Check: `pacman -U` on the live ISO's packages pulling their
  depends from the target's mirrors; `arch-chroot ... mount -a` putting
  `/boot` in place before `pacman -Syu` inside the chroot; the btrfs `@`
  probe; display managers listing `/usr/share/wayland-sessions/reaper-os.desktop`.
- The slash: tested only offscreen in Qt 6.12 with Mesa's software OpenGL,
  not inside Quickshell on Hyprland. Whether the desktop draws under it in
  time on a real login.

## Website

`site/` is the Reaper OS website: one static page, no build step. The opening is
the living hill itself, drawn from the same scene files as the desktop at 12
frames a second, picked by the visitor's clock (with snow in December). The
reaper's eyes follow the pointer; scroll and he leaves the hill to float beside
what you're reading, then walks sideways through the graveyard walk.

    cd site && python3 -m http.server 8000     # then open http://localhost:8000

To host it on Vercel, import the repo and set the root directory to `site`
(`site/vercel.json` sets the caching). Refresh its art after changing the scene
with `art/site-assets.sh`.

## Licences

`profile/` is derived from archiso's releng profile, which is GPL-3.0-or-later.
Pick a licence for the rest before publishing this repo.
