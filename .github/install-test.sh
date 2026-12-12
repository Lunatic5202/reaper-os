#!/usr/bin/env bash
# Installs the ISO that was just built onto an empty virtual disk with nobody
# at the keyboard (reaper.selftest=1 starts reaper-selftest on the live
# system, which answers reaper-install's questions: coding, gaming,
# accessibility, Hindi), then boots the installed disk and checks that it
# reaches the login. The report goes to install-test/report.txt.
set -uo pipefail
iso=$(ls out/*.iso | head -1)
work=install-test
rm -rf "$work"; mkdir -p "$work"
ovmf=""
for f in /usr/share/ovmf/OVMF.fd /usr/share/OVMF/OVMF_CODE.fd /usr/share/qemu/OVMF.fd; do
  [[ -f $f ]] && { ovmf=$f; break; }
done
[[ -n $ovmf ]] || { echo "no UEFI firmware" > "$work/report.txt"; echo "::error::No UEFI firmware for the install test"; exit 1; }
base=(-machine q35 -m 6144 -smp 4 -no-reboot -bios "$ovmf" -display none -vga std
      -drive "file=$work/disk.qcow2,if=virtio,format=qcow2" -nic user,model=virtio-net-pci)
[[ -r /dev/kvm && -w /dev/kvm ]] && base+=(-enable-kvm -cpu host)
qemu-img create -f qcow2 "$work/disk.qcow2" 30G >/dev/null

# -- 1. the unattended install from the live medium --
uuid=$(blkid -p -s UUID -o value "$iso")
bsdtar -xf "$iso" -C "$work" arch/boot/x86_64/vmlinuz-linux arch/boot/x86_64/initramfs-linux.img
qemu-system-x86_64 "${base[@]}" -cdrom "$iso" \
  -kernel "$work/arch/boot/x86_64/vmlinuz-linux" -initrd "$work/arch/boot/x86_64/initramfs-linux.img" \
  -append "archisobasedir=arch archisosearchuuid=$uuid console=ttyS0,115200 plymouth.enable=0 reaper.selftest=1" \
  -serial "file:$work/install.log" &
vm=$!
for _ in $(seq 1 1100); do   # up to 55 minutes
  sleep 3
  kill -0 "$vm" 2>/dev/null || break
  grep -qa 'SELFTEST: done' "$work/install.log" && { sleep 20; break; }
done
kill "$vm" 2>/dev/null; wait "$vm" 2>/dev/null
sed 's/\x1b\[[0-9;]*[A-Za-z]//g' "$work/install.log" > "$work/install.txt"
grep -a 'SELFTEST:' "$work/install.txt" | tee "$work/report.txt"
grep -aiE 'error|traceback|failed' "$work/install.txt" | grep -av 'SELFTEST' | tail -n 30 > "$work/errors.txt"
if ! grep -qa 'SELFTEST: done rc=0' "$work/install.txt"; then
  echo "install: did not finish" >> "$work/report.txt"
  echo "::error::The unattended install did not finish; see install-test/errors.txt"
  cat "$work/errors.txt"; tail -n 60 "$work/install.txt"
  exit 1
fi

# -- 2. boot the installed disk --
qemu-system-x86_64 "${base[@]}" -serial "file:$work/firstboot.log" &
vm=$!
result="timed out"
for _ in $(seq 1 100); do
  sleep 3
  if grep -qaE 'Started .*([Gg]reetd|[Gg]reeter)|Reached target .*Graphical Interface' "$work/firstboot.log"; then result="reached the login"; break; fi
  if grep -qaE 'emergency mode|Kernel panic|Failed to mount' "$work/firstboot.log"; then result="failed"; break; fi
  kill -0 "$vm" 2>/dev/null || { result="stopped"; break; }
done
kill "$vm" 2>/dev/null; wait "$vm" 2>/dev/null
echo "installed system: $result" | tee -a "$work/report.txt"
grep -aE 'FAILED|Failed to start' "$work/firstboot.log" | sed 's/\x1b\[[0-9;]*m//g' | sort -u | tee -a "$work/report.txt"
tail -n 30 "$work/firstboot.log" | sed 's/\x1b\[[0-9;]*m//g'
grep -q 'MISSING\|LEAKED\|did not install' "$work/report.txt" && echo "::warning::The install test found something missing; see install-report.txt"
[[ $result == "reached the login" ]]
