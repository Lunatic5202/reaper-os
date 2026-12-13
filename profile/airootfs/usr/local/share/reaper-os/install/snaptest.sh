#!/bin/bash
# Test only. reaper-selftest copies this into the system it just installed,
# where it runs on each of the next three boots (GitHub's install test):
#   1. normal boot: save a snapshot, change the system, boot the snapshot next
#   2. the snapshot: check it's the old system on a RAM layer, then keep it
#   3. normal boot again: check the kept snapshot is now the system
# State lives on the boot partition, which every boot shares. Powers off after
# each stage so the test can boot the next one.
state=/boot/reaper-snaptest
say() { echo "SNAPTEST: $*" >/dev/console; echo "SNAPTEST: $*"; }
stage=$(cat "$state" 2>/dev/null || echo 1)
sleep 8   # let the login start first, so the test sees it
case $stage in
1)
    echo A > /etc/reaper-snaptest
    say "boot 1: root $(findmnt -no FSTYPE,OPTIONS / | grep -o '^[a-z]*\|subvol=[^,]*' | tr '\n' ' ')"
    say "take: $(reaper-snapshot take test 2>&1)"
    say "list: $(reaper-snapshot list | tr '\t\n' ' ;')"
    say "entry: $(grep -h '^options' /boot/loader/entries/reaper-snapshot-1.conf 2>&1 | grep -o 'rootflags=[^ ]*\|reaper_snapshot=[^ ]*' | tr '\n' ' ')"
    say "initramfs hook: $(lsinitcpio /boot/initramfs-linux-zen.img 2>/dev/null | grep -c 'hooks/reaper-snapshot\|overlay.ko') files"
    say "loader.conf: $(grep -v '^#' /boot/loader/loader.conf | tr '\n' ';')"
    echo B > /etc/reaper-snaptest
    sed -n 's/^default[[:space:]]*//p' /boot/loader/loader.conf > /boot/reaper-snaptest-default
    sed -i '/^default/d' /boot/loader/loader.conf
    echo 'default reaper-snapshot-1.conf' >> /boot/loader/loader.conf
    echo 2 > "$state"
    say "next boot is snapshot 1"
    ;;
2)
    say "boot 2: status $(reaper-snapshot status), root $(findmnt -no FSTYPE /), marker $(cat /etc/reaper-snaptest)"
    touch /etc/reaper-snaptest-write && say "writable: yes" || say "writable: NO"
    sed -i '/^default/d' /boot/loader/loader.conf
    [[ -s /boot/reaper-snaptest-default ]] && echo "default $(cat /boot/reaper-snaptest-default)" >> /boot/loader/loader.conf
    say "keep: $(reaper-snapshot keep 1 2>&1)"
    echo 3 > "$state"
    say "kept"
    ;;
3)
    top=$(mktemp -d)
    mount -o subvolid=5 "$(findmnt -no SOURCE /.snapshots | sed 's/\[.*//')" "$top"
    say "boot 3: status $(reaper-snapshot status), root $(findmnt -no FSTYPE /), marker $(cat /etc/reaper-snaptest), set aside: $(cd "$top" && ls -d @-before-* 2>/dev/null | tr '\n' ' ')"
    umount "$top"; rmdir "$top"
    [[ -e /etc/reaper-snaptest-write ]] && say "RAM layer LEAKED" || say "RAM layer gone"
    echo done > "$state"
    say "done"
    ;;
*) exit 0 ;;
esac
systemctl poweroff
