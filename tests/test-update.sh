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
printf 'ID=arch\n' > "$t/etc/os-release"
sed -e "s#^conf=/etc/reaper-os/update.conf#conf=$t/etc/update.conf#" -e "s#^os_release=/etc/os-release#os_release=$t/etc/os-release#" -e "s#\[\[ \$EUID -ne 0 \]\]#true#" \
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

# Reaper OS, and a Hyprland newer than the one the last passing build tested:
# it waits, and everything else updates.
printf 'ID=reaperos\n' > "$t/etc/os-release"
stub curl 'out=""; url=""; while [ $# -gt 0 ]; do [ "$1" = -o ] && out="$2"; url="$1"; shift; done
case "$url" in *tested.txt) printf "hyprland 0.57.1-1\nhyprutils 0.11.0-1\nquickshell 0.3.0-1\nhyprlock 0.9.0-1\n" > "$out";; *) echo db > "$out";; esac'
cat > "$t/bin/pacman" <<PAC
#!/bin/sh
echo "pacman \$*" >> "$log"
[ "\$1" = --config ] && shift 2
case "\$1" in
    -Q) case "\$2" in reaper-os-desktop) echo "reaper-os-desktop 0.11.0-1";; hyprland|hyprutils|quickshell) echo "\$2 1";; *) exit 1;; esac;;
    -Si) case "\$2" in hyprland) printf "Name : hyprland\nVersion : \${NEW_HYPR:-0.58.0-1}\n";; hyprutils) printf "Version : 0.11.0-1\n";; quickshell) printf "Version : 0.3.0-1\n";; esac;;
    -Sup) exit \${SUP:-0};;
esac
exit 0
PAC
chmod +x "$t/bin/pacman"
: > "$log"; run --yes || { echo "held update failed"; cat "$t/out"; fail=1; }
want "-Sy"
want "-Su --ignore hyprland,hyprutils,quickshell"
wont "-Syu"
grep -q "Waiting until it passes the Reaper OS test: hyprland 0.58.0-1" "$t/out" || { echo "didn't say Hyprland waits"; cat "$t/out"; fail=1; }
# The rest needs the new Hyprland: then it all comes along, with a word.
: > "$log"; SUP=1 run --yes
want "-Su"; wont "-Su --ignore"
grep -q "needs the newer hyprland" "$t/out" || { echo "didn't say why Hyprland came along"; fail=1; }
# Nothing newer than tested: a plain update.
: > "$log"; NEW_HYPR=0.57.1-1 run --yes
wont "--ignore"; want "-Su"
# Turned off, or on Arch with the rice: a plain -Syu.
printf 'REPO_URL=%s\nBRANCH=main\nPKG_URL=https://example.invalid/repo\nHOLD_HYPRLAND=0\n' "$t/up" > "$t/etc/update.conf"
: > "$log"; run --yes; want "-Syu"; wont "--ignore"

# Reaper OS current, but Arch has moved on and a device has new firmware: the
# weekly notice, then > update takes Arch's updates and only offers the firmware.
stub bsdtar 'printf "%%NAME%%\nreaper-os-desktop\n\n%%VERSION%%\n0.11.0-1\n"'
stub checkupdates 'printf "linux-zen 6.18.1-1 -> 6.18.2-1\nfirefox 146.0-1 -> 146.0.1-1\n"'
stub fwupdmgr 'printf "{\n  \"Devices\" : [\n    {\n      \"Name\" : \"Dock\",\n      \"Releases\" : [ {} ]\n    }\n  ]\n}\n"'
stub flatpak
rm -rf "$t/state"
: > "$log"; run --notify
want "notify-send --app-name Reaper OS --category reaper.system-update --icon reaper-os Updates are ready 2 updates from Arch and a firmware update."
: > "$log"; run --notify; wont "notify-send"                        # once a week
: > "$log"; run --yes || { echo "Arch-only update failed"; cat "$t/out"; fail=1; }
want "-Syu"; wont "fwupdmgr update"; wont "makepkg"; want "flatpak update -y --noninteractive"
grep -q "Arch has 2 updates" "$t/out" && grep -q "linux-zen  6.18.1-1 -> 6.18.2-1" "$t/out" \
    && grep -q "Firmware: one device has an update" "$t/out" || { echo "didn't list Arch's updates and the firmware"; cat "$t/out"; fail=1; }
[[ ! -e $t/state/reaper-os/system-notified ]] || { echo "notice not reset after updating"; fail=1; }
# Settings > About asks the same, as counts.
run --others; grep -qx "arch 2" "$t/out" && grep -qx "firmware 1" "$t/out" || { echo "--others miscounted"; cat "$t/out"; fail=1; }
# Nothing at all: no notice, and nothing runs.
stub checkupdates 'exit 2'
stub fwupdmgr 'printf "{\n  \"Devices\" : [ ]\n}\n"; exit 2'
: > "$log"; run --notify; wont "notify-send"
: > "$log"; run --yes; wont "-Syu"; grep -q "You're up to date" "$t/out" || { echo "didn't say up to date"; fail=1; }

[[ $fail == 0 ]] && echo "reaper-update walks through: check, notify once, update, from the package repo, Hyprland held back until tested, and Arch's own updates and firmware" || exit 1
