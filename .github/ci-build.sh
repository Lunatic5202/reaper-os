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
bash /src/.github/check-installer-packages.sh
sudo -u builder env DEATHREAPER_SRC=/home/builder/deathreaper REAPEROS_NO_COMPANION=$nc ./build.sh packages
sudo -u builder env REAPEROS_WORK=/tmp/reaperos-work REAPEROS_KEEP_WORK=1 ./build.sh iso
echo "companion=$companion" > out/build-info
# The packages, for the Reaper OS package repo (put up once the tests pass).
mkdir -p out/repo
cp -L repo/*.pkg.tar.zst repo/reaperos.db repo/reaperos.files out/repo/
# The desktop's moving parts at the versions this build carries. They reach
# the package repo only if the build boots and installs, and reaper-update
# holds newer ones back on Reaper OS until a build like this passes with them.
live=/tmp/reaperos-work/x86_64/airootfs
pacman --root "$live" --dbpath "$live/var/lib/pacman" -Q hyprland aquamarine hyprutils hyprlang hyprgraphics \
    hyprcursor hyprwayland-scanner hyprland-qtutils hyprland-guiutils xdg-desktop-portal-hyprland \
    hyprlock hypridle quickshell 2>/dev/null > out/repo/tested.txt || true
echo "== Tested with"; cat out/repo/tested.txt
# The faster kernel and its scheduler are on the live medium.
ls "$live"/usr/lib/modules | grep -q -- '-zen' || { echo "::error::No zen kernel on the live medium"; exit 1; }
# The library cache is built once here, not at every boot (zz-reaper-ldconfig.hook).
[[ -s $live/etc/ld.so.cache ]] || { echo "::error::No library cache on the live medium; check zz-reaper-ldconfig.hook"; exit 1; }
[[ ! -e $live/etc/pacman.d/hooks/zz-reaper-ldconfig.hook ]] || { echo "::error::The build-only ldconfig hook was left on the live medium"; exit 1; }
[[ -x $live/usr/bin/scx_lavd ]] || { echo "::error::scx_lavd is not on the live medium; check scx-scheds"; exit 1; }
grep -q '^hyprland ' out/repo/tested.txt || { echo "::error::No Hyprland on the live medium to list"; exit 1; }

# What takes the room on the live medium, biggest first, so the ISO stays lean.
# A report only: head closing its pipe early must not fail the build.
set +e +o pipefail
root=/tmp/reaperos-work/x86_64/airootfs
if [[ -d $root/var/lib/pacman/local ]]; then
    pacman --root "$root" --dbpath "$root/var/lib/pacman" -Qi 2>/dev/null \
        | awk -F': *' '/^Name/{n=$2} /^Installed Size/{split($2,a," "); m=a[1];
              if (a[2]=="KiB") m/=1024; else if (a[2]=="GiB") m*=1024; else if (a[2]=="B") m/=1048576;
              t+=m; printf "%8.1f MiB  %s\n", m, n} END{printf "%8.1f MiB  total installed\n", t}' \
        | sort -rn > out/sizes.txt || true
    { echo; echo "Biggest folders:"; du -xm --max-depth=4 "$root"/usr "$root"/opt 2>/dev/null | sort -rn | head -n 40 | sed "s#$root##"; } >> out/sizes.txt
    { echo; echo "Biggest firmware files (MiB):"
      find "$root/usr/lib/firmware" -type f -size +1M -printf '%s %P\n' 2>/dev/null | sort -rn | head -n 40 \
        | awk '{printf "%6.1f  %s\n", $1/1048576, $2}'
      echo; echo "Biggest kernel module folders (MiB):"
      du -xm --max-depth=4 "$root"/usr/lib/modules/*/kernel 2>/dev/null | sort -rn | head -n 30 | sed "s#$root##"; } >> out/sizes.txt
    echo "== Biggest packages on the live medium"
    head -n 40 out/sizes.txt
fi
{ echo; echo "On the ISO:"; bsdtar -tvf out/*.iso 2>/dev/null | sort -k5 -rn | head -n 15; } >> out/sizes.txt || true
ls -l out/*.iso
set -e -o pipefail
