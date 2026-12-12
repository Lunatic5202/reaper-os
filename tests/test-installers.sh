#!/usr/bin/env bash
# Walk both installers through their paths with every system command stubbed:
# nothing is built, mounted or installed. Each stub logs its arguments, and
# the log is checked against what each path should do.
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
t="$(mktemp -d)"
trap 'rm -rf "$t"' EXIT
mkdir -p "$t/bin" "$t/home" "$t/etc"
log="$t/log"
: > "$log"
stub() {   # stub name [body]
    printf '#!/bin/sh\necho "%s $*" >> "%s"\n%s\n' "$1" "$log" "${2:-exit 0}" > "$t/bin/$1"
    chmod +x "$t/bin/$1"
}
fail=0
want() { grep -qF -- "$1" "$log" || { echo "missing: $1"; fail=1; }; }
wont() { if grep -qF -- "$1" "$log"; then echo "unexpected: $1"; fail=1; fi; }

# --- install-rice.sh ---------------------------------------------------------
sed -e "s#/etc/arch-release#$t/etc/arch-release#" -e 's#\[\[ \$EUID -eq 0 \]\]#false#' \
    -e "s#/etc/mkinitcpio.conf#$t/etc/mkinitcpio.conf#g" \
    "$here/install-rice.sh" > "$here/.test-install-rice.sh"
trap 'rm -rf "$t" "$here/.test-install-rice.sh"' EXIT
touch "$t/etc/arch-release"
echo 'HOOKS=(base udev plymouth autodetect)' > "$t/etc/mkinitcpio.conf"
for c in sudo; do printf '#!/bin/sh\necho "sudo $*" >> "%s"\n"$@"\n' "$log" > "$t/bin/sudo"; chmod +x "$t/bin/sudo"; done
stub pacman 'case "$1" in -Qq) exit 0 ;; esac; exit 0'
stub makepkg 'mkdir -p "$PKGDEST"; touch "$PKGDEST/$(basename "$PWD")-1-1-any.pkg.tar.zst"'
stub systemctl 'exit 1'
stub plymouth-set-default-theme '[ $# -eq 0 ] && echo spinner; exit 0'
mkdir -p "$t/home/deathreaper/.git"
run_rice() { HOME="$t/home" XDG_STATE_HOME="$t/state" DEATHREAPER_SRC="$t/home/deathreaper" \
             PATH="$t/bin:$PATH" bash "$here/.test-install-rice.sh" "$@" </dev/null >/dev/null; }

run_rice --yes
want "makepkg --syncdeps"                       # the companion was built
want "pacman -U --needed"
want "deathreaper-1-1-any.pkg.tar.zst"
want "reaper-os-desktop-1-1-any.pkg.tar.zst"
wont "reaper-os-plymouth-1-1-any"               # no splash unless asked
wont "systemctl enable"
grep -qx "package=reaper-os-desktop" "$t/state/reaper-os/rice-installed" || { echo "no record"; fail=1; }

: > "$log"
run_rice --yes --splash
want "reaper-os-plymouth-1-1-any.pkg.tar.zst"
want "plymouth-set-default-theme -R reaper"
grep -qx "plymouth_before=spinner" "$t/state/reaper-os/rice-installed" || { echo "splash not noted"; fail=1; }

: > "$log"
run_rice --remove
want "pacman -Rns deathreaper reaper-os-desktop reaper-os-plymouth"
want "plymouth-set-default-theme -R spinner"
[[ ! -f $t/state/reaper-os/rice-installed ]] || { echo "record left behind"; fail=1; }

# --- reaper-install on the live ISO: just the rice ----------------------------
rm -f "$t/bin/"*
: > "$log"
live="$t/live"
mkdir -p "$live/opt/reaper-os/repo" "$live/share"
touch "$live/opt/reaper-os/repo/reaperos.db" \
      "$live/opt/reaper-os/repo/reaper-os-desktop-0.10.0-1-any.pkg.tar.zst" \
      "$live/opt/reaper-os/repo/deathreaper-0.1.0.r5.abc-1-any.pkg.tar.zst"
sed -e "s#^repo=/opt/reaper-os/repo#repo=$live/opt/reaper-os/repo#" \
    -e "s#^target=/mnt/reaper-target#target=$live/target#" \
    -e "s#^banner=.*#banner=/nonexistent#" \
    -e 's#\[\[ \$EUID -ne 0 \]\]#false#' \
    "$here/profile/airootfs/usr/local/bin/reaper-install" > "$t/reaper-install"
stub ping
stub lsblk 'case "$*" in *NAME,FSTYPE*) printf "/dev/sda1 vfat\n/dev/sda2 ext4\n/dev/sdb1 btrfs\n" ;; *) echo "100G";; esac'
stub findmnt 'exit 1'
# /dev/sdb1 holds Arch in its @ subvolume; /dev/sda2 holds something else.
stub mount 'for a; do d=$a; done; case "$*" in *subvol=@*sdb1*) mkdir -p "$d/etc" "$d/usr/bin"; touch "$d/etc/arch-release"; printf "#!/bin/sh\n" > "$d/usr/bin/pacman"; chmod +x "$d/usr/bin/pacman" ;; esac'
stub umount 'for a; do d=$a; done; [ -d "$d" ] && case "$d" in *tmp*) rm -rf "$d"/* ;; esac; exit 0'
stub arch-chroot
printf '2\n1\ny\n' | PATH="$t/bin:$PATH" bash "$t/reaper-install" >/dev/null 2>&1 || { echo "live rice path failed"; fail=1; }
want "mount -o subvol=@ /dev/sdb1"
want "arch-chroot $live/target mount -a"
want "arch-chroot $live/target pacman -Syu"
want "arch-chroot $live/target pacman -U --needed /var/cache/reaper-os/reaper-os-desktop-0.10.0-1-any.pkg.tar.zst /var/cache/reaper-os/deathreaper-0.1.0.r5.abc-1-any.pkg.tar.zst"
wont "mount -o subvol=@ /dev/sda2"

[[ $fail == 0 ]] && echo "installers walk through: rice, splash, remove, live rice" || exit 1
