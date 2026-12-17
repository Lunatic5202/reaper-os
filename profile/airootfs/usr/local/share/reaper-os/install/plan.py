"""Turn reaper-install's three answers into the archinstall config it runs.

  GPU=nvidia|nouveau|'' AMD=0|1 INTEL=0|1 USES="everyday coding ..." LOC=hi_IN UI=0|1 \
      python3 plan.py user_configuration.json /tmp/reaper-install.json

The installer window sends everything at once instead, as JSON in the file
REAPER_ANSWERS names (gpu, amd, intel, uses, loc, ui, disk, hostname, timezone,
keymap, username): then the disk layout (disk.py), the account's name, the
computer's name, the time zone and the keyboard are filled in too.

Everything picked is installed by pacman inside the new system after
archinstall's own packages, one run per pack, so a pack that fails (a mirror
hiccup, a renamed package) leaves the rest of the install alone and says how
to try it again.
"""
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
ZONEINFO = "/usr/share/zoneinfo"

LOG = "/var/log/reaper-os-install.log"
# Turn on multilib whatever shape pacman.conf's commented-out section is in.
MULTILIB = ("grep -q '^\\[multilib\\]' /etc/pacman.conf || printf '\\n[multilib]\\nInclude = "
            "/etc/pacman.d/mirrorlist\\n' >> /etc/pacman.conf; pacman -Sy --noconfirm")

PACKS = {
    "everyday": ["firefox", "libreoffice-fresh", "mpv", "imv", "mousepad", "thunar", "gvfs", "gvfs-mtp", "tumbler", "ffmpegthumbnailer", "thunar-volman",
                 "thunar-archive-plugin", "xarchiver", "unzip", "7zip", "wf-recorder", "tesseract", "tesseract-data-eng", "zbar",
                 # USB drives formatted on Windows or a camera, and shared folders on the network.
                 "ntfs-3g", "exfatprogs", "gvfs-smb",
                 # OpenVPN files a VPN service gives you, added from Settings > Wi-Fi.
                 "networkmanager-openvpn",
                 # Printers and scanners on the network or USB, found by themselves;
                 # ipp-usb lets a USB one print and scan with no driver too.
                 "cups", "cups-pdf", "system-config-printer", "avahi", "nss-mdns", "sane-airscan", "simple-scan", "ipp-usb",
                 # Apps Arch doesn't carry (Spotify, Zoom, Slack), from Flathub through "+".
                 "flatpak"],
    "coding": ["base-devel", "git", "github-cli", "code", "neovim", "nodejs", "npm", "python-pipx"],
    "gaming": ["steam", "gamemode", "lib32-gamemode", "mangohud", "lib32-mangohud"],
    "creative": ["gimp", "krita", "inkscape", "blender", "obs-studio", "audacity", "wf-recorder"],
    "accessibility": ["orca", "espeak-ng"],
    # KDE Connect: your phone's notifications, clipboard and files on the desktop.
    "phone": ["kdeconnect"],
}
# Input methods by locale; the Indic languages and the rest use m17n's keyboards.
IME = {"ja_JP": ["fcitx5-mozc"], "zh_CN": ["fcitx5-chinese-addons"], "ko_KR": ["fcitx5-hangul"]}
LOCALES = {"en_US", "hi_IN", "bn_IN", "mr_IN", "ta_IN", "te_IN", "gu_IN", "kn_IN", "ml_IN", "pa_IN",
           "ur_IN", "es_ES", "fr_FR", "de_DE", "pt_BR", "ru_RU", "ar_EG", "ja_JP", "zh_CN", "ko_KR"}


def plan(c, gpu, amd, intel, uses, loc, ui):
    cmds = c["custom_commands"]

    def pack(name, pkgs):
        p = " ".join(pkgs)
        cmds.append(f"pacman -S --noconfirm --needed {p} || echo 'Reaper OS: the {name} pack did not "
                    f"install. Later, run: sudo pacman -S --needed {p}' | tee -a {LOG}")

    cmds.append("pacman -Sy --noconfirm || true")
    # Graphics: only the drivers this computer needs.
    c["packages"] = [p for p in c["packages"] if p not in ("vulkan-intel", "vulkan-radeon")]
    drv, drv32 = [], ["lib32-mesa"]
    if intel:
        drv += ["vulkan-intel", "intel-media-driver"]
        drv32 += ["lib32-vulkan-intel"]
    if amd:
        drv += ["vulkan-radeon"]
        drv32 += ["lib32-vulkan-radeon"]
    if gpu == "nvidia":
        # The zen kernel has no prebuilt NVIDIA module: DKMS builds it at
        # install time and again on each kernel update.
        drv += ["linux-zen-headers", "nvidia-open-dkms", "nvidia-utils", "libva-nvidia-driver"]
        drv32 += ["lib32-nvidia-utils"]
    elif gpu == "nouveau":
        drv += ["vulkan-nouveau"]
        drv32 += ["lib32-vulkan-nouveau"]
    if not drv:
        drv, drv32 = ["vulkan-swrast"], ["lib32-mesa", "lib32-vulkan-swrast"]
    pack("graphics driver", drv)
    # Firmware from the makers (laptops, docks, SSDs, mice): fwupd, and a timer
    # that fetches its update lists, so `> update` can offer them.
    pack("firmware updates", ["fwupd"])
    cmds.append("systemctl enable fwupd-refresh.timer 2>/dev/null || true")
    if gpu == "nvidia":
        # Waking from sleep to a black screen is the common NVIDIA complaint:
        # the card keeps its memory across sleep, with NVIDIA's own sleep
        # services, and the display driver is set up for Wayland.
        cmds.append("printf '%s\\n' '# Reaper OS: keep the screen through sleep, and Wayland ready.' "
                    "'options nvidia NVreg_PreserveVideoMemoryAllocations=1' 'options nvidia_drm modeset=1 fbdev=1' "
                    "> /etc/modprobe.d/reaper-nvidia.conf && systemctl enable nvidia-suspend.service "
                    "nvidia-hibernate.service nvidia-resume.service || true")
        # Keep nouveau out of the early boot so NVIDIA's driver gets the card.
        cmds.append("sed -i -E '/^HOOKS=/ s/ kms( |\\))/\\1/' /etc/mkinitcpio.conf && mkinitcpio -P")

    for use in ("everyday", "coding", "gaming", "creative", "accessibility", "phone"):
        if use not in uses:
            continue
        if use == "gaming":
            # Steam and the 32-bit drivers live in multilib.
            cmds.append(MULTILIB)
            pack("Gaming", drv32 + PACKS["gaming"])
        else:
            pack(use.capitalize(), PACKS[use])
        if use == "everyday":
            # Most printers today print with no driver once CUPS can find them
            # on the network: Avahi finds them, and .local names resolve.
            cmds.append("systemctl enable cups.socket avahi-daemon.service && sed -i -E "
                        "'/^hosts:/ { /mdns_minimal/! s/ (resolve|dns)/ mdns_minimal [NOTFOUND=return] \\1/ }' "
                        "/etc/nsswitch.conf || true")
            cmds.append("command -v flatpak >/dev/null && flatpak remote-add --if-not-exists flathub "
                        "https://dl.flathub.org/repo/flathub.flatpakrepo || echo 'Reaper OS: Flathub was not added. "
                        f"Later, run: flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo' | tee -a {LOG}")
        if use == "accessibility":
            cmds.append("install -d /etc/reaper-os && : > /etc/reaper-os/screen-reader")

    # Language: emoji and every script's fonts, a way to type it, and its locale.
    fonts = ["noto-fonts-emoji"] + (["noto-fonts-cjk"] if loc in IME else [])
    typing = []
    if loc != "en_US":
        typing = ["fcitx5", "fcitx5-gtk", "fcitx5-qt", "fcitx5-configtool"] + IME.get(loc, ["fcitx5-m17n"])
    pack("language", fonts + typing)
    if loc != "en_US":
        cmd = f"sed -i -E 's/^#({loc}(\\.UTF-8)? UTF-8)[[:space:]]*$/\\1/' /etc/locale.gen && locale-gen"
        if ui:
            cmd += f" && echo LANG=$(grep -m1 -oE '^{loc}(\\.UTF-8)?' /etc/locale.gen) > /etc/locale.conf"
        cmds.append(cmd)

    # Hibernate, where the disk has room: a swap file in its own subvolume and
    # the boot entries told where it is (reaper-hibernate). The snapshot step
    # below makes the initramfs again, with the resume hook in it.
    cmds.append(f"reaper-hibernate setup --later 2>&1 | sed 's/^/hibernate: /' | tee -a {LOG} || true")
    # Undo for updates: the initramfs learns to boot a snapshot, and the boot
    # menu's entry says Reaper OS.
    cmds.append("install -d /etc/mkinitcpio.conf.d && printf 'HOOKS+=(reaper-snapshot)\\n' "
                "> /etc/mkinitcpio.conf.d/reaper-snapshot.conf && mkinitcpio -P")
    cmds.append("sed -i -E 's/^title[[:space:]]+Arch Linux \\((.*)\\)$/title\\tReaper OS/' "
                "/boot/loader/entries/*.conf || true")

    choices = (("graphics", gpu or "open-source"), ("uses", ",".join(u for u in uses) or "none"),
               ("language", loc), ("apps_in_language", int(ui)))
    cmds.append("install -d /etc/reaper-os && printf '%s\\n' "
                + " ".join(f"'{k}={v}'" for k, v in choices) + " > /etc/reaper-os/install-choices")
    return c


USER_RX = re.compile(r"^[a-z_][a-z0-9_-]{0,31}$")
HOST_RX = re.compile(r"^[A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?$")
KEYMAP_RX = re.compile(r"^[A-Za-z0-9_.-]{1,40}$")


def guided(c, a):
    """The installer window's answers: everything archinstall's menu would ask."""
    import disk
    if not USER_RX.match(a.get("username", "")):
        raise SystemExit("That user name won't work: lower-case letters, digits, - and _.")
    host = a.get("hostname") or "reaper"
    if not HOST_RX.match(host):
        raise SystemExit("That computer name won't work: letters, digits and - only.")
    c["hostname"] = host
    tz = a.get("timezone") or "UTC"
    if ".." in tz or not os.path.isfile(os.path.join(ZONEINFO, tz)):
        tz = "UTC"
    c["timezone"] = tz
    km = a.get("keymap") or "us"
    c["locale_config"]["kb_layout"] = km if KEYMAP_RX.match(km) else "us"
    dev = a.get("disk", "")
    if not dev.startswith("/dev/") or not os.path.exists(dev):
        raise SystemExit(f"The disk {dev or '(none)'} isn't there any more.")
    c.update(disk.layout(dev, *disk.probe(dev)) if "mib" not in a else disk.layout(dev, int(a["mib"])))
    return c


def main():
    c = json.load(open(sys.argv[1]))
    answers = {}
    if os.environ.get("REAPER_ANSWERS"):
        answers = json.load(open(os.environ["REAPER_ANSWERS"]))
    env = {k: str(answers.get(k.lower(), os.environ.get(k, ""))) for k in ("GPU", "AMD", "INTEL", "LOC", "UI")}
    raw_uses = answers.get("uses", os.environ.get("USES", "").split())
    uses = [u for u in raw_uses if u in PACKS]
    loc = env["LOC"] if env["LOC"] in LOCALES else "en_US"
    gpu = env["GPU"] if env["GPU"] in ("nvidia", "nouveau") else ""
    plan(c, gpu, env["AMD"] in ("1", "True", "true"), env["INTEL"] in ("1", "True", "true"), uses, loc,
         env["UI"] in ("1", "True", "true"))
    if answers:
        guided(c, answers)
    # GitHub's unattended install test adds the disk layout this way.
    extra = os.environ.get("REAPER_INSTALL_EXTRA")
    if extra and os.path.isfile(extra):
        c.update(json.load(open(extra)))
    with open(sys.argv[2], "w") as f:
        json.dump(c, f, indent=2)


if __name__ == "__main__":
    main()
