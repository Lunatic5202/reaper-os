#!/usr/bin/env bash
# Runs inside an archlinux container on GitHub's runner (see workflows/build.yml):
# builds the packages and the ISO exactly as ./build.sh does on a laptop.
# The repo is mounted at /src; the ISO ends up in /src/out.
set -euo pipefail
pacman -Syu --noconfirm --needed base-devel git archiso sudo

# makepkg won't run as root, so build as a plain user with sudo for pacman and mkarchiso.
useradd -m builder
echo 'builder ALL=(ALL) NOPASSWD: ALL' > /etc/sudoers.d/builder
chown -R builder:builder /src

companion=0
if [[ -n ${DEATHREAPER_TOKEN:-} ]]; then
    # deathreaper is private: a read-only token in the repo's secrets lets the build fetch it.
    if sudo -u builder git clone --quiet --branch reaper/system-feed \
        "https://x-access-token:${DEATHREAPER_TOKEN}@github.com/${DEATHREAPER_REPO:-Lunatic5202/deathreaper}.git" \
        /home/builder/deathreaper; then
        sudo -u builder git -C /home/builder/deathreaper remote set-url origin \
            "https://github.com/${DEATHREAPER_REPO:-Lunatic5202/deathreaper}.git"
        companion=1
    else
        echo "::warning::Couldn't fetch deathreaper with DEATHREAPER_TOKEN; building without the companion."
    fi
else
    echo "::notice::No DEATHREAPER_TOKEN secret; this ISO leaves the companion out."
fi

nc=$((1 - companion))
cd /src

# Hyprland reads Lua since 0.55 and nothing else since 0.57. Check the session's
# config, and the live medium's on top of it, with Hyprland itself before
# building an ISO around them.
pacman -S --noconfirm --needed hyprland
Hyprland --version | head -2
install -Dm644 packages/reaper-os-desktop/hyprland.lua /usr/share/reaper-os/hypr/hyprland.lua
install -d -o builder -m 700 /tmp/xdg-builder
for c in packages/reaper-os-desktop/hyprland.lua profile/airootfs/usr/local/share/reaper-os/live/hyprland.lua; do
    echo "== Hyprland --verify-config $c"
    status=0
    sudo -u builder env XDG_RUNTIME_DIR=/tmp/xdg-builder Hyprland --verify-config --config "/src/$c" \
        > /tmp/verify.log 2>&1 || status=$?
    grep -v '^\[' /tmp/verify.log | tail -n 40 || true
    grep -iE 'error|warn' /tmp/verify.log | tail -n 40 || true
    if (( status != 0 )); then
        echo "::error::Hyprland rejects $c"
        exit 1
    fi
done
rm -rf /usr/share/reaper-os
sudo -u builder env DEATHREAPER_SRC=/home/builder/deathreaper REAPEROS_NO_COMPANION=$nc ./build.sh packages
sudo -u builder env REAPEROS_WORK=/tmp/reaperos-work ./build.sh iso
echo "companion=$companion" > out/build-info
