#!/bin/bash
# reaper-hibernate: the swap file, boot entries, start-up image and lid set up
# for hibernate, with the disk tools standing in: bash tests/test-hibernate.sh
set -u
s="$(cd "$(dirname "$0")/.." && pwd)/packages/reaper-os-desktop/reaper-hibernate"
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
R=$t/root
mkdir -p "$t/bin" "$R/etc" "$R/proc" "$R/boot/loader/entries" "$R/usr/lib/initcpio/install" "$R/sys/class/power_supply/BAT0" "$t/top"
cat >"$t/bin/findmnt" <<S
#!/bin/sh
case "\$*" in
"-no FSTYPE /") cat "$t/fstype" ;;
"-no SOURCE /") echo "/dev/vda2[/@]" ;;
"-no UUID /") echo 1111-2222 ;;
esac
S
cat >"$t/bin/df" <<S
#!/bin/sh
printf ' 1G-blocks\n %sG\n' "\$(cat "$t/size")"
S
cat >"$t/bin/mount" <<S
#!/bin/sh
echo "mount \$*" >>"$t/log"
# subvolid=5 shows the top of the volume: here, a folder kept between runs.
rmdir "\$4" && ln -s "$t/top" "\$4"
S
cat >"$t/bin/umount" <<S
#!/bin/sh
echo "umount \$*" >>"$t/log"; rm -f "\$1"; mkdir "\$1"
S
cat >"$t/bin/btrfs" <<S
#!/bin/sh
echo "btrfs \$*" >>"$t/log"
case "\$1 \$2" in
"subvolume create") mkdir "\$3" ;;
"filesystem mkswapfile") echo "\$4" >"\$5" ;;
"inspect-internal map-swapfile") echo 533760 ;;
esac
S
cat >"$t/bin/mkinitcpio" <<S
#!/bin/sh
echo "mkinitcpio \$*" >>"$t/log"
S
chmod +x "$t"/bin/*
r() { REAPER_ROOT="$R" PATH="$t/bin:$PATH" bash "$s" "$@" 2>&1; }
n=0; fails=0
want() { n=$((n + 1)); [ "$1" = "$2" ] || { echo "FAIL $3: got [$1] want [$2]"; fails=$((fails + 1)); }; }

printf 'MemTotal:        6094848 kB\n' >"$R/proc/meminfo"
printf 'UUID=1111-2222\t/\tbtrfs\trw,noatime,compress=zstd,subvol=/@\t0 0\n' >"$R/etc/fstab"
printf 'HOOKS=(base udev autodetect microcode modconf kms keyboard keymap consolefont block filesystems fsck)\n' >"$R/etc/mkinitcpio.conf"
printf 'title\tReaper OS\nlinux\t/vmlinuz-linux-zen\noptions root=PARTUUID=abcd-01 zswap.enabled=0 rootflags=subvol=@ rw rootfstype=btrfs\n' >"$R/boot/loader/entries/2026_linux-zen.conf"
printf 'title\tReaper OS (fallback)\noptions root=PARTUUID=abcd-01 rootflags=subvol=@ rw\n' >"$R/boot/loader/entries/2026_linux-zen-fallback.conf"
echo Battery >"$R/sys/class/power_supply/BAT0/type"
echo ext4 >"$t/fstype"; echo 100 >"$t/size"

want "$(r)" "off, sudo reaper-hibernate setup sets it up" "off at first"
want "$(r setup; echo "rc $?")" "$(printf 'fail\tit needs the system on Btrfs, as Reaper OS installs it\nrc 3')" "not on ext4"
echo btrfs >"$t/fstype"; echo 30 >"$t/size"
want "$(r setup; echo "rc $?")" "$(printf 'fail\tthe disk is too small: 6 GiB of memory needs a 6 GiB swap file, on a disk of 40 GiB or more (this one is 30 GiB)\nrc 3')" "too small"
want "$(cat "$t/log" 2>/dev/null)" "" "and touched nothing"
echo 100 >"$t/size"
want "$(r setup; echo "rc $?")" "$(printf 'fail\tmkinitcpio has no resume hook\nrc 1')" "no resume hook"
touch "$R/usr/lib/initcpio/install/resume"
want "$(r setup)" "$(printf 'ok\t6 GiB')" "set up"
want "$(r)" on "then reads on"
want "$(cat "$t/top/@swap/swapfile")" 6g "a swap file as big as the memory, in @swap"
want "$(grep -c '' "$R/etc/fstab")" 5 "fstab grew by a comment, /swap and the swap file"
grep -qx "$(printf 'UUID=1111-2222\t/swap\tbtrfs\tsubvol=/@swap,noatime\t0 0')" "$R/etc/fstab" || { echo "FAIL /swap mount"; fails=$((fails + 1)); }
grep -qx "$(printf '/swap/swapfile\tnone\tswap\tdefaults,pri=-2,nofail\t0 0')" "$R/etc/fstab" || { echo "FAIL swap line"; fails=$((fails + 1)); }
want "$(sed -n 's/^options //p' "$R/boot/loader/entries/2026_linux-zen.conf")" \
    "root=PARTUUID=abcd-01 zswap.enabled=0 rootflags=subvol=@ rw rootfstype=btrfs resume=PARTUUID=abcd-01 resume_offset=533760" "the boot entry resumes"
want "$(sed -n 's/^options //p' "$R/boot/loader/entries/2026_linux-zen-fallback.conf")" \
    "root=PARTUUID=abcd-01 rootflags=subvol=@ rw resume=PARTUUID=abcd-01 resume_offset=533760" "and the fallback one"
want "$(grep '^HOOKS' "$R/etc/mkinitcpio.conf")" "HOOKS=(base udev autodetect microcode modconf kms keyboard keymap consolefont block resume filesystems fsck)" "resume hook before filesystems"
want "$(grep -c mkinitcpio "$t/log")" 1 "start-up image made again"
want "$(sed -n 's/^HandleLidSwitch=//p' "$R/etc/systemd/logind.conf.d/reaper-hibernate.conf")" suspend-then-hibernate "the lid sleeps then hibernates"
want "$(grep -c '^umount' "$t/log")" 1 "the top of the volume unmounted again"

# Twice changes nothing; a new offset replaces the old one; --later leaves mkinitcpio out.
cp "$R/etc/fstab" "$t/fstab1"; : >"$t/log"
want "$(r setup --later)" "$(printf 'ok\t6 GiB')" "again"
want "$(diff "$t/fstab1" "$R/etc/fstab" && echo same)" same "fstab unchanged"
want "$(grep -o 'resume[a-z_]*=' "$R/boot/loader/entries/2026_linux-zen.conf" | tr '\n' ' ')" "resume= resume_offset= " "one resume, not two"
want "$(grep -o ' resume ' "$R/etc/mkinitcpio.conf" | wc -l)" 1 "one resume hook"
want "$(grep -c 'mkinitcpio\|subvolume create\|mkswapfile' "$t/log")" 0 "nothing made twice, no mkinitcpio with --later"

# The systemd hooks need no resume hook; a desktop gets no lid rule.
rm -rf "$t/top/@swap" "$R/etc/systemd" "$R/sys/class/power_supply/BAT0"
printf 'HOOKS=(base systemd autodetect microcode modconf kms keyboard sd-vconsole block filesystems fsck)\n' >"$R/etc/mkinitcpio.conf"
want "$(r setup --later)" "$(printf 'ok\t6 GiB')" "systemd hooks"
want "$(grep '^HOOKS' "$R/etc/mkinitcpio.conf")" "HOOKS=(base systemd autodetect microcode modconf kms keyboard sd-vconsole block filesystems fsck)" "left as they were"
want "$(ls "$R/etc/systemd/logind.conf.d" 2>/dev/null)" "" "no lid rule on a desktop"

want "$(bash "$s" nonsense 2>&1 | head -n 1)" "Hibernate: everything open is written to the disk and the computer turns" "usage"
echo "$((n - fails))/$n hibernate checks passed"
[ "$fails" = 0 ]
