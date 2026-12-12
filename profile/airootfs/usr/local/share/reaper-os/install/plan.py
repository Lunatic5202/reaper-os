"""Turn reaper-install's three answers into the archinstall config it runs.

  GPU=nvidia|nouveau|'' AMD=0|1 INTEL=0|1 USES="everyday coding ..." LOC=hi_IN UI=0|1 \
      python3 plan.py user_configuration.json /tmp/reaper-install.json

Everything picked is installed by pacman inside the new system after
archinstall's own packages, one run per pack, so a pack that fails (a mirror
hiccup, a renamed package) leaves the rest of the install alone and says how
to try it again.
"""
import json
import os
import sys

LOG = "/var/log/reaper-os-install.log"
# Turn on multilib whatever shape pacman.conf's commented-out section is in.
MULTILIB = ("grep -q '^\\[multilib\\]' /etc/pacman.conf || printf '\\n[multilib]\\nInclude = "
            "/etc/pacman.d/mirrorlist\\n' >> /etc/pacman.conf; pacman -Sy --noconfirm")

PACKS = {
    "everyday": ["firefox", "libreoffice-fresh", "mpv", "thunar", "gvfs"],
    "coding": ["base-devel", "git", "github-cli", "code", "neovim", "nodejs", "npm", "python-pipx"],
    "gaming": ["steam", "gamemode", "lib32-gamemode", "mangohud", "lib32-mangohud"],
    "creative": ["gimp", "krita", "inkscape", "blender", "obs-studio", "audacity"],
    "accessibility": ["orca", "espeak-ng"],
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
        drv += ["nvidia-open", "nvidia-utils", "libva-nvidia-driver"]
        drv32 += ["lib32-nvidia-utils"]
    elif gpu == "nouveau":
        drv += ["vulkan-nouveau"]
        drv32 += ["lib32-vulkan-nouveau"]
    if not drv:
        drv, drv32 = ["vulkan-swrast"], ["lib32-mesa", "lib32-vulkan-swrast"]
    pack("graphics driver", drv)
    if gpu == "nvidia":
        # Keep nouveau out of the early boot so NVIDIA's driver gets the card.
        cmds.append("sed -i -E '/^HOOKS=/ s/ kms( |\\))/\\1/' /etc/mkinitcpio.conf && mkinitcpio -P")

    for use in ("everyday", "coding", "gaming", "creative", "accessibility"):
        if use not in uses:
            continue
        if use == "gaming":
            # Steam and the 32-bit drivers live in multilib.
            cmds.append(MULTILIB)
            pack("Gaming", drv32 + PACKS["gaming"])
        else:
            pack(use.capitalize(), PACKS[use])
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

    choices = (("graphics", gpu or "open-source"), ("uses", ",".join(u for u in uses) or "none"),
               ("language", loc), ("apps_in_language", int(ui)))
    cmds.append("install -d /etc/reaper-os && printf '%s\\n' "
                + " ".join(f"'{k}={v}'" for k, v in choices) + " > /etc/reaper-os/install-choices")
    return c


def main():
    c = json.load(open(sys.argv[1]))
    uses = [u for u in os.environ.get("USES", "").split() if u in PACKS]
    loc = os.environ.get("LOC", "en_US")
    if loc not in LOCALES:
        loc = "en_US"
    gpu = os.environ.get("GPU", "")
    if gpu not in ("nvidia", "nouveau"):
        gpu = ""
    plan(c, gpu, os.environ.get("AMD") == "1", os.environ.get("INTEL") == "1", uses, loc,
         os.environ.get("UI") == "1")
    # GitHub's unattended install test adds the disk layout this way.
    extra = os.environ.get("REAPER_INSTALL_EXTRA")
    if extra and os.path.isfile(extra):
        c.update(json.load(open(extra)))
    with open(sys.argv[2], "w") as f:
        json.dump(c, f, indent=2)


if __name__ == "__main__":
    main()
