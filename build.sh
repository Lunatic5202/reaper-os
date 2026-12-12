#!/usr/bin/env bash
# Build Reaper OS on an Arch machine.
#   ./build.sh packages   build the local [reaperos] package repo (run as your user)
#   ./build.sh iso        build the ISO into out/ (asks for sudo; needs archiso)
#   ./build.sh all        both
# Needs: base-devel, archiso, git, and a deathreaper checkout at
# $DEATHREAPER_SRC (default ~/deathreaper) with the reaper/system-feed branch.
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo="$here/repo"
work="${REAPEROS_WORK:-$here/work}"
out="$here/out"

packages() {
    if [[ $EUID -eq 0 ]]; then
        echo "Run './build.sh packages' as your normal user; makepkg refuses root." >&2
        exit 1
    fi
    mkdir -p "$repo"
    # deathreaper first: --syncdeps installs its build tools with pacman (asks for sudo).
    (cd "$here/packages/deathreaper" && PKGDEST="$repo" makepkg --syncdeps --clean --cleanbuild --force --noconfirm)
    # The desktop and splash packages only copy files; their dependencies come from the repos at install time.
    for pkg in reaper-os-desktop reaper-os-plymouth; do
        (cd "$here/packages/$pkg" && PKGDEST="$repo" makepkg --nodeps --clean --cleanbuild --force --noconfirm)
    done
    rm -f "$repo"/reaperos.db* "$repo"/reaperos.files*
    repo-add --remove "$repo/reaperos.db.tar.zst" "$repo"/*.pkg.tar.zst
}

iso() {
    command -v mkarchiso >/dev/null || { echo "Install archiso first: sudo pacman -S archiso" >&2; exit 1; }
    [[ -f "$repo/reaperos.db.tar.zst" ]] || { echo "Build the packages first: ./build.sh packages" >&2; exit 1; }
    local profile
    profile="$(mktemp -d)/profile"
    cp -a "$here/profile" "$profile"
    sed -i "s|@REAPEROS_REPO@|$repo|" "$profile/pacman.conf"
    # Ship the package repo on the ISO so reaper-install can put it on disk.
    mkdir -p "$profile/airootfs/opt/reaper-os/repo"
    cp -L "$repo"/*.pkg.tar.zst "$repo"/reaperos.db* "$repo"/reaperos.files* \
        "$profile/airootfs/opt/reaper-os/repo/"
    sudo rm -rf "$work"
    sudo mkarchiso -v -w "$work" -o "$out" "$profile"
    sudo rm -rf "$work"
    rm -rf "$(dirname "$profile")"
    ls -lh "$out"
}

case "${1:-}" in
    packages) packages ;;
    iso) iso ;;
    all) packages; iso ;;
    *) sed -n '2,8p' "$0"; exit 2 ;;
esac
