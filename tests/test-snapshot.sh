#!/usr/bin/env bash
# reaper-snapshot against a pretend Btrfs disk: directories stand in for
# subvolumes and stubs for btrfs, findmnt, mount and umount.
set -uo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
tool=$here/packages/reaper-os-desktop/snapshot/reaper-snapshot
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
fails=0
ok() { echo "ok: $1"; }
bad() { echo "FAIL: $1"; fails=$((fails + 1)); }
check() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }

top=$t/top; boot=$t/boot; stubs=$t/stubs
mkdir -p "$top/@/etc" "$top/@snapshots" "$boot/loader/entries" "$stubs" "$t/etc/mkinitcpio.conf.d"
echo old > "$top/@/etc/version"
# As archinstall leaves it: bootctl's template with the timeout turned on, no default.
printf 'timeout 3\n#console-mode keep\n' > "$boot/loader/loader.conf"
printf '# Created by: archinstall\ntitle\tReaper OS\nlinux\t/vmlinuz-linux\ninitrd\t/initramfs-linux.img\noptions root=PARTUUID=abc rootflags=subvol=@ rw rootfstype=btrfs\n' \
  > "$boot/loader/entries/2026-12-12_18-43-36_linux.conf"
echo kernel-1 > "$boot/vmlinuz-linux"; echo initrd-1 > "$boot/initramfs-linux.img"; echo fb-1 > "$boot/initramfs-linux-fallback.img"
printf 'HOOKS=(base udev autodetect microcode modconf kms keyboard keymap consolefont block filesystems fsck)\n' > "$t/etc/mkinitcpio.conf"
echo "BOOT_IMAGE=/vmlinuz-linux rw" > "$t/cmdline"

cat > "$stubs/findmnt" <<STUB
#!/bin/bash
what=\${@: -2:1}; path=\${@: -1}
case "\$what:\$path" in
  FSTYPE:*) echo "\${FAKE_FS:-btrfs}" ;;
  OPTIONS:$top/@) echo "rw,noatime,compress=zstd:3,subvol=/@" ;;
  OPTIONS:$top/@snapshots) echo "rw,noatime,subvol=/@snapshots" ;;
  SOURCE:*) echo "/dev/vda2[/@snapshots]" ;;
esac
STUB
cat > "$stubs/btrfs" <<'STUB'
#!/bin/bash
[[ $1 == -q ]] && shift
case "$1 $2" in
  "subvolume snapshot") shift 2; ro=0; [[ $1 == -r ]] && { ro=1; shift; }; cp -a "$1" "$2"; if ((ro)); then touch "$2/.ro"; else rm -f "$2/.ro"; fi ;;
  "subvolume delete") rm -rf "$3" ;;
esac
STUB
cat > "$stubs/mount" <<STUB
#!/bin/bash
echo "mount \$*" >> "$t/mounts"; d=\${@: -1}; rmdir "\$d" && ln -s "$top" "\$d"
STUB
cat > "$stubs/umount" <<'STUB'
#!/bin/bash
rm "$1" && mkdir "$1"
STUB
chmod +x "$stubs"/*
export PATH="$stubs:$PATH" REAPER_SNAP_TEST=1 REAPER_SNAP_ROOT=$top/@ REAPER_SNAP_DIR=$top/@snapshots \
  REAPER_SNAP_RUN=$t REAPER_SNAP_BOOT=$boot REAPER_SNAP_CMDLINE=$t/cmdline REAPER_SNAP_INITCPIO=$t/etc/mkinitcpio.conf REAPER_SNAP_CONF=$t/none
run() { "$tool" "$@" 2>&1; }

out=$(run take "test")
check "no hook yet: saved without a boot entry" '[[ -d $top/@snapshots/1 && ! -f $boot/loader/entries/reaper-snapshot-1.conf && $out == *"hook isn"* ]]'
echo 'HOOKS+=(reaper-snapshot)' > "$t/etc/mkinitcpio.conf.d/reaper-snapshot.conf"
out=$(run pacman)
check "update right after a snapshot: skipped" '[[ ! -d $top/@snapshots/2 && -z $out ]]'
sed -i 's/^date=.*/date=2026-01-01T00:00:00+00:00/' "$top/@snapshots/1.info"
out=$(run pacman)
e=$boot/loader/entries/reaper-snapshot-2.conf
check "update: snapshot 2, read-only, with info" '[[ -f $top/@snapshots/2/.ro && $(sed -n s/^why=//p $top/@snapshots/2.info) == update && $(sed -n s/^root=//p $top/@snapshots/2.info) == @ ]]'
check "boot entry points at the snapshot and its kernel copy" 'grep -q "^options.*rootflags=subvol=/@snapshots/2 rw.* reaper_snapshot=2$" $e && grep -q "^linux	/reaper-snapshots/2/vmlinuz-linux" $e && grep -q "^initrd	/reaper-snapshots/2/initramfs-linux.img" $e && [[ $(cat $boot/reaper-snapshots/2/vmlinuz-linux) == kernel-1 ]]'
check "the main entry becomes the default, so the menu doesn't start on a snapshot" '[[ $(grep -c "^default" $boot/loader/loader.conf) == 1 ]] && grep -qx "default 2026-12-12_18-43-36_linux.conf" $boot/loader/loader.conf'
check "entry title" 'grep -q "^title	Reaper OS before the update of " $e'
check "the main entry is untouched" 'grep -q "rootflags=subvol=@ rw" $boot/loader/entries/2026-12-12_18-43-36_linux.conf'
check "message names the boot menu" '[[ $out == *"boot menu"* ]]'
for i in 3 4 5; do sed -i 's/^date=.*/date=2026-01-01T00:00:00+00:00/' "$top/@snapshots/$((i-1)).info"; run take "n$i" >/dev/null; done
check "the default is written once" '[[ $(grep -c "^default" $boot/loader/loader.conf) == 1 ]]'
check "keeps the newest three" '[[ $(ls -d $top/@snapshots/*/ | wc -l) == 3 && ! -d $top/@snapshots/2 && ! -e $e && ! -d $boot/reaper-snapshots/2 && -d $top/@snapshots/5 ]]'
check "list" '[[ $(run list | wc -l) == 3 && $(run list | tail -n1 | cut -f1,3,4) == "5	n5	yes" ]]'
check "status on the newest system" '[[ $(run status) == current ]]'

# Booted into snapshot 4: nothing is saved, and keep makes it the system.
echo "BOOT_IMAGE=/reaper-snapshots/4/vmlinuz-linux rootflags=subvol=/@snapshots/4 reaper_snapshot=4" > "$t/cmdline"
check "status on a snapshot" '[[ $(run status) == "booted 4" ]]'
check "no snapshot of a snapshot" '[[ -z $(run pacman) && ! -d $top/@snapshots/6 ]]'
echo new > "$top/@/etc/version"; echo kernel-2 > "$boot/vmlinuz-linux"; echo fb-2 > "$boot/initramfs-linux-fallback.img"
echo kernel-old > "$boot/reaper-snapshots/4/vmlinuz-linux"; echo initrd-old > "$boot/reaper-snapshots/4/initramfs-linux.img"
echo old4 > "$top/@snapshots/4/etc/version"
out=$(run keep 4)
check "keep: @ is now snapshot 4, writable" '[[ $(cat $top/@/etc/version) == old4 && ! -f $top/@/.ro ]]'
check "keep: the newer system kept aside" '[[ $(cat $top/@-before-4-*/etc/version) == new ]]'
check "keep: its kernel is the main one again" '[[ $(cat $boot/vmlinuz-linux) == kernel-old && $(cat $boot/initramfs-linux.img) == initrd-old && $(cat $boot/initramfs-linux-fallback.img) == initrd-old ]]'
check "keep: the Btrfs top level was opened" 'grep -q "subvolid=5 /dev/vda2 " $t/mounts'
check "keep: snapshot 4 itself is still there" '[[ -f $top/@snapshots/4/.ro ]]'
out=$(run keep 5)
check "a second keep replaces the set-aside system" '[[ $(ls -d $top/@-before-* | wc -l) == 1 && -d $(ls -d $top/@-before-5-*) ]]'
check "keep refuses a missing snapshot" '! run keep 9 >/dev/null && ! run keep "../x" >/dev/null'

# Not the Reaper layout: the hook stays quiet, by hand says why.
echo "rw" > "$t/cmdline"
check "ext4: quiet from pacman" '[[ -z $(FAKE_FS=ext4 run pacman) ]]'
check "ext4: by hand says why" '[[ $(FAKE_FS=ext4 run take x) == *"Btrfs layout"* ]]'
# systemd initramfs: no boot entry.
sed -i 's/ udev / systemd /' "$t/etc/mkinitcpio.conf"
out=$(run take sd)
check "systemd initramfs: no boot entry" '[[ $out == *"hook isn"* ]]'

# The initramfs hook: runs only with reaper_snapshot set, drops the / line.
hook=$here/packages/reaper-os-desktop/snapshot/initcpio-hook
check "hook is plain sh" 'sh -n $hook'
check "hook does nothing on a normal boot" '( . $hook; unset reaper_snapshot; run_latehook ) && true'
f=$t/fstab; printf 'UUID=x / btrfs subvol=/@ 0 0\nUUID=x /home btrfs subvol=/@home 0 0\n' > $f
check "the fstab filter keeps everything but /" '[[ $(awk '\''$2 != "/"'\'' $f) == "UUID=x /home btrfs subvol=/@home 0 0" ]]'

(( fails == 0 )) && echo "all snapshot tests passed" || { echo "$fails failed"; exit 1; }
