#!/usr/bin/env bash
# Walk reaper-update through its paths against a throwaway "upstream" git repo,
# with pacman, makepkg, sudo and notify-send stubbed: nothing is installed.
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
t="$(mktemp -d)"
trap 'rm -rf "$t"' EXIT
mkdir -p "$t/bin" "$t/home" "$t/up/packages/reaper-os-desktop" "$t/etc"
log="$t/log"; : > "$log"
fail=0
want() { grep -qF -- "$1" "$log" || { echo "missing: $1"; fail=1; }; }
wont() { if grep -qF -- "$1" "$log"; then echo "unexpected: $1"; fail=1; fi; }
stub() { printf '#!/bin/sh\necho "%s $*" >> "%s"\n%s\n' "$1" "$log" "${2:-exit 0}" > "$t/bin/$1"; chmod +x "$t/bin/$1"; }

# Upstream at 0.11.0, the same as what's "installed".
git -C "$t/up" init -q -b main
printf 'pkgname=reaper-os-desktop\npkgver=0.11.0\n' > "$t/up/packages/reaper-os-desktop/PKGBUILD"
git -C "$t/up" -c user.name=t -c user.email=t@t add -A
git -C "$t/up" -c user.name=t -c user.email=t@t commit -qm "start"
printf 'REPO_URL=%s\nBRANCH=main\nPKG_URL=\n' "$t/up" > "$t/etc/update.conf"

stub pacman 'case "$1" in -Q) [ "$2" = reaper-os-desktop ] && echo "reaper-os-desktop 0.11.0-1" && exit 0; exit 1;; esac; exit 0'
stub vercmp 'if [ "$1" = "$2" ]; then echo 0; elif [ "$(printf "%s\n%s\n" "$1" "$2" | sort -V | tail -n1)" = "$1" ]; then echo 1; else echo -1; fi'
stub makepkg 'mkdir -p "$PKGDEST"; touch "$PKGDEST/$(basename "$PWD")-x-1-any.pkg.tar.zst"'
stub notify-send
printf '#!/bin/sh\necho "sudo $*" >> "%s"\n"$@"\n' "$log" > "$t/bin/sudo"; chmod +x "$t/bin/sudo"
sed -e "s#^conf=/etc/reaper-os/update.conf#conf=$t/etc/update.conf#" -e "s#\[\[ \$EUID -ne 0 \]\]#true#" \
    "$here/packages/reaper-os-desktop/reaper-update" > "$t/reaper-update"
run() { HOME="$t/home" XDG_STATE_HOME="$t/state" XDG_DATA_HOME="$t/data" PATH="$t/bin:$PATH" \
        bash "$t/reaper-update" "$@" </dev/null >"$t/out" 2>&1; }

set +e
run --check; [[ $? == 1 ]] || { echo "up to date should exit 1"; fail=1; }
[[ -d $t/data/reaper-os/src/.git ]] || { echo "no clone made"; fail=1; }
run --notify; wont "notify-send"

# A new version upstream.
sed -i 's/0.11.0/0.12.0/' "$t/up/packages/reaper-os-desktop/PKGBUILD"
git -C "$t/up" -c user.name=t -c user.email=t@t commit -qam "Graveyard owls"
run --check; [[ $? == 0 ]] && grep -q "reaper-os-desktop 0.11.0 0.12.0" "$t/out" || { echo "--check missed 0.12.0"; fail=1; }
run --notify; want "notify-send --app-name Reaper OS --category reaper.update"
: > "$log"; run --notify; wont "notify-send"                       # once per version
run --yes; code=$?
set -e
[[ $code == 0 ]] || { echo "update failed:"; cat "$t/out"; fail=1; }
want "sudo pacman -Syu"
want "pacman -U --needed"
want "reaper-os-desktop-x-1-any.pkg.tar.zst"
grep -q "Graveyard owls" "$t/out" || { echo "didn't show what changed"; fail=1; }
grep -q "pkgver=0.12.0" "$t/data/reaper-os/src/packages/reaper-os-desktop/PKGBUILD" || { echo "checkout not moved on"; fail=1; }

# The package repo answers: ready-built 0.13.0, no git needed, pacman does it.
printf 'REPO_URL=%s\nBRANCH=main\nPKG_URL=https://example.invalid/repo\n' "$t/up" > "$t/etc/update.conf"
stub curl 'out=""; while [ $# -gt 0 ]; do [ "$1" = -o ] && out="$2"; shift; done; echo db > "$out"'
stub bsdtar 'printf "%%NAME%%\nreaper-os-desktop\n\n%%VERSION%%\n0.13.0-1\n\n%%NAME%%\nreaper-os-plymouth\n\n%%VERSION%%\n0.2.0-1\n"'
: > "$log"
set +e
run --check; code=$?
grep -q "reaper-os-desktop 0.11.0 0.13.0" "$t/out" && [[ $code == 0 ]] || { echo "--check missed the repo's 0.13.0"; cat "$t/out"; fail=1; }
: > "$log"; run --yes; code=$?
set -e
[[ $code == 0 ]] || { echo "repo update failed:"; cat "$t/out"; fail=1; }
want "pacman --config"
want "-Syu"
wont "makepkg"
grep -q "package repo" "$t/out" || { echo "didn't say it came from the repo"; fail=1; }

[[ $fail == 0 ]] && echo "reaper-update walks through: check, notify once, update, and from the package repo" || exit 1
