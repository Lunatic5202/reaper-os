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
base=(-machine q35 -m 6144 -smp 2 -no-reboot -bios "$ovmf" -display none -vga std
      -drive "file=$work/disk.qcow2,if=virtio,format=qcow2" -nic user,model=virtio-net-pci)
[[ -r /dev/kvm && -w /dev/kvm ]] && base+=(-enable-kvm -cpu host)
# 48 GiB: room enough that the installer sets up hibernate (4x the memory).
qemu-img create -f qcow2 "$work/disk.qcow2" 48G >/dev/null

# -- 1. the unattended install from the live medium --
uuid=$(blkid -p -s UUID -o value "$iso")
bsdtar -xf "$iso" -C "$work" arch/boot/x86_64/vmlinuz-linux-zen arch/boot/x86_64/initramfs-linux-zen.img
qemu-system-x86_64 "${base[@]}" -cdrom "$iso" \
  -kernel "$work/arch/boot/x86_64/vmlinuz-linux-zen" -initrd "$work/arch/boot/x86_64/initramfs-linux-zen.img" \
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
# The first boot also saves a snapshot and points the boot menu at it; the
# second boots that snapshot and keeps it; the third checks it's the system
# (snaptest.sh, which powers the VM off after each).
boot_disk() {   # log [picture]: waits for the login, then for the VM to power off
  local log=$1 shot=${2:-} n mon="$work/monitor.sock"
  result="timed out"
  rm -f "$mon"
  qemu-system-x86_64 "${base[@]}" -serial "file:$log" -monitor "unix:$mon,server,nowait" &
  vm=$!
  for n in $(seq 1 100); do
    sleep 3
    if grep -qaE 'Started .*([Gg]reetd|[Gg]reeter)|Reached target .*Graphical Interface' "$log"; then result="reached the login"; break; fi
    if grep -qaE 'emergency mode|Kernel panic|Failed to mount' "$log"; then result="failed"; break; fi
    kill -0 "$vm" 2>/dev/null || { result="stopped"; break; }
  done
  for n in $(seq 1 100); do
    kill -0 "$vm" 2>/dev/null || break
    # A picture of the sign-in once it's up (snaptest.sh says so).
    if [[ -n $shot && ! -e $shot.ppm ]] && grep -qa 'SNAPTEST: greeter: shows' "$log"; then
      printf 'screendump %s.ppm\n' "$shot" | python3 -c '
import socket, sys
s = socket.socket(socket.AF_UNIX); s.connect(sys.argv[1]); s.recv(4096)
s.sendall(sys.stdin.read().encode()); s.recv(4096); s.close()' "$mon" || true
    fi
    sleep 3
  done
  kill "$vm" 2>/dev/null; wait "$vm" 2>/dev/null
  if [[ -n $shot && -e $shot.ppm ]]; then
    python3 -c 'import sys; from PIL import Image; Image.open(sys.argv[1] + ".ppm").convert("RGB").save(sys.argv[1] + ".png", optimize=True)' "$shot" || true
  fi
}
boot_disk "$work/firstboot.log" "$work/signin"
echo "installed system: $result" | tee -a "$work/report.txt"
grep -aE 'FAILED|Failed to start' "$work/firstboot.log" | sed 's/\x1b\[[0-9;]*m//g' | sort -u | tee -a "$work/report.txt"
# The graveyard sign-in (snaptest.sh): it ran, turned a wrong password away
# and let the right one in.
greet=$(grep -a 'SNAPTEST: greeter:' "$work/firstboot.log" | sed 's/\x1b\[[0-9;]*m//g; s/^.*SNAPTEST: greeter: //' | awk '!seen[$0]++')
printf '%s\n' "$greet" | sed 's/^/greeter: /' | tee -a "$work/report.txt"
if ! grep -q 'wrong password: .*turned away 1' <<<"$greet" || grep -q 'wrong password: .*saying' <<<"$greet" \
   || ! grep -q 'signed in, the desktop started, remembered reaper' <<<"$greet"; then
  echo "::warning title=Sign-in::The graveyard sign-in didn't turn away a wrong password and let the right one in: $(printf '%s' "$greet" | tr '\n' ';' | cut -c1-300)"
fi
print=$(grep -a 'SNAPTEST: printing:' "$work/firstboot.log" | sed 's/\x1b\[[0-9;]*m//g; s/^.*SNAPTEST: //' | tail -n 1)
[[ $print == "printing: on, avahi active, .local names yes, its page asks for a password" ]] || echo "::warning title=Printing::${print:-no printing line}"
tail -n 30 "$work/firstboot.log" | sed 's/\x1b\[[0-9;]*m//g'
first=$result
snap="not tried"
if grep -qa 'SNAPTEST: next boot is snapshot 1' "$work/firstboot.log"; then
  boot_disk "$work/snapboot.log"; echo "snapshot boot: $result" | tee -a "$work/report.txt"
  grep -aE 'FAILED|Failed to start|reaper-snapshot:' "$work/snapboot.log" | sed 's/\x1b\[[0-9;]*m//g' | sort -u | tee -a "$work/report.txt"
  if [[ $result == "reached the login" ]] && grep -qa 'SNAPTEST: kept' "$work/snapboot.log"; then
    boot_disk "$work/keptboot.log"; echo "after keeping it: $result" | tee -a "$work/report.txt"
    grep -aE 'FAILED|Failed to start' "$work/keptboot.log" | sed 's/\x1b\[[0-9;]*m//g' | sort -u | tee -a "$work/report.txt"
    if ! grep -qa 'SNAPTEST: boot 2: status booted 1, root overlay, marker A' "$work/snapboot.log"; then
      snap="the second boot wasn't the snapshot"
    elif ! grep -qa 'SNAPTEST: boot 3: status current, root btrfs, marker A' "$work/keptboot.log"; then
      snap="keeping the snapshot didn't make it the system"
    elif grep -qa 'RAM layer LEAKED' "$work/keptboot.log"; then
      snap="a change made in the snapshot stayed"
    else
      grep -qa 'SNAPTEST: done' "$work/keptboot.log" && snap=ok || snap="the third boot didn't finish"
    fi
  else
    snap="the snapshot boot didn't finish"
  fi
else
  snap="no snapshot saved on the first boot"
fi
# The third boot then hibernates, where the installer set it up; the fourth
# switches on again and should resume (snaptest.sh).
hib="not tried"
if grep -qa 'SNAPTEST: hibernating' "$work/keptboot.log" 2>/dev/null; then
  boot_disk "$work/resumeboot.log"
  if grep -qa 'SNAPTEST: resumed: mark kept' "$work/resumeboot.log"; then hib=ok
  elif grep -qa 'SNAPTEST: resumed' "$work/resumeboot.log"; then hib="resumed, but what was in memory was lost"
  elif grep -qa 'SNAPTEST: boot 4' "$work/resumeboot.log"; then hib="it started afresh instead of resuming"
  else hib="switching on again didn't finish ($result)"; fi
elif grep -qa 'SNAPTEST: hibernate' "$work/keptboot.log" 2>/dev/null; then
  hib=$(grep -a 'SNAPTEST: hibernate' "$work/keptboot.log" | tail -n 1 | sed 's/\x1b\[[0-9;]*m//g; s/^.*SNAPTEST: hibernate: //')
fi
cat "$work"/firstboot.log "$work"/snapboot.log "$work"/keptboot.log "$work"/resumeboot.log 2>/dev/null | grep -a 'SNAPTEST:' \
  | sed 's/\x1b\[[0-9;]*m//g; s/^.*SNAPTEST: /SNAPTEST: /' | awk '!seen[$0]++' | tee -a "$work/report.txt"
echo "undo for updates: $snap" | tee -a "$work/report.txt"
[[ $snap == ok ]] || echo "::warning::Undo for updates: $snap; see install-report.txt"
echo "hibernate: $hib" | tee -a "$work/report.txt"
[[ $hib == ok ]] || echo "::warning::Hibernate: $hib; see install-report.txt"
grep -q 'MISSING\|LEAKED\|did not install' "$work/report.txt" && echo "::warning::The install test found something missing; see install-report.txt"
[[ $first == "reached the login" ]]
