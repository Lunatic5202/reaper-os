<p align="center">
  <img src="docs/banner.gif" width="960" alt="Reaper OS: the reaper on his hill at night, with candles, snow and the moon behind the ruins">
</p>

<p align="center">
  <img src="https://img.shields.io/badge/base-Arch_Linux-c7582e?style=flat-square&labelColor=131217" alt="Arch Linux">
  <img src="https://img.shields.io/badge/desktop-Hyprland_+_Quickshell-bd8e59?style=flat-square&labelColor=131217" alt="Hyprland and Quickshell">
  <img src="https://img.shields.io/badge/next-0.3_Lanternwake-e8803f?style=flat-square&labelColor=131217" alt="Next release 0.3 Lanternwake">
  <img src="https://img.shields.io/badge/ISO-1.04_GB-7a7c81?style=flat-square&labelColor=131217" alt="ISO 1.04 GB">
  <a href="../../actions/workflows/build.yml"><img src="../../actions/workflows/build.yml/badge.svg" alt="Build"></a>
</p>

# Reaper OS

An Arch Linux desktop on Hyprland with a pixel-art reaper who lives on your
screen. He keeps your days, reacts to the machine and stays out of the way.

- **A living wallpaper:** a parallax graveyard that follows your clock, the seasons and the weather outside, a different one on each screen if you like.
- **A reaper who remembers:** eight hand-drawn moods, nodding along when music plays, and a candle on the hill for every focus session.
- **Out of your way:** game mode, a focus timer, your phone's notifications on the desktop.
- **Yours to set:** pixel, blackletter or easy-to-read fonts, text and pointer size, less movement, apps in the same colours, and add-ons you write yourself.
- **Light:** a 1.04 GB ISO, the zen kernel and compressed swap.
- **Updates that don't break:** a Btrfs snapshot before every upgrade.

| | |
| --- | --- |
| ![The desktop at night](site/shots/desktop-gothic-night.png) | ![The launcher](site/shots/desktop-launcher.png) |
| ![The dashboard](site/shots/dashboard-dec13.png) | ![The lock screen](site/shots/lock-night.png) |

## Get it

**The whole OS:** download the ISO from [Releases](../../releases), boot it and press **Super I** to install.

**Just the rice**, on an Arch you already have:

```sh
git clone https://github.com/Lunatic5202/reaper-os && cd reaper-os
./install-rice.sh            # ./install-rice.sh --remove to undo
```

Pick **Reaper OS** at your login screen. Your own Hyprland setup isn't touched.

## Keys

| Key | Does |
| --- | --- |
| Super Space | launcher (`>` actions, `/` files, `focus` timer) |
| Super Enter | terminal |
| Super A | quick settings |
| Super D | dashboard |
| Super / | every other key |

## More

The [full guide](docs/GUIDE.md) covers building the ISO, the installer, updates,
game mode, the phone link, the art and the [website](site).

Built on Arch Linux, not affiliated with it. The art is our own, drawn pixel by pixel.
