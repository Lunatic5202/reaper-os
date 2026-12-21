#!/usr/bin/env bash
# Boots the ISO that was just built, in QEMU on the runner, twice:
#   1. With a serial console, to check that it gets all the way to the login.
#      This one decides whether the test passes.
#   2. The way a person would see it (UEFI, the boot menu, the splash, the
#      desktop if the virtual GPU can carry Hyprland), with a picture every
#      two seconds, and Super+I near the end to open the installer window. Those go in boot-test/shots and boot-test/boot-sheet.png.
# A virtual machine is not a laptop: it says nothing about real GPUs, Wi-Fi
# or sleep. It does catch a medium that can't find itself, an initramfs that
# panics, or a service that keeps the login from starting.
set -uo pipefail

iso=$(ls out/*.iso | head -1)
work=boot-test
rm -rf "$work"; mkdir -p "$work/shots"

base=(-machine q35 -m 4096 -smp 2 -no-reboot)
if [[ -r /dev/kvm && -w /dev/kvm ]]; then
  base+=(-enable-kvm -cpu host)
else
  echo "::warning::No KVM on this runner, so the VM runs slowly."
fi

# -- 1. serial: does it reach the login? --
uuid=$(blkid -p -s UUID -o value "$iso")
echo "medium: $iso ($uuid)"
bsdtar -xf "$iso" -C "$work" arch/boot/x86_64/vmlinuz-linux-zen arch/boot/x86_64/initramfs-linux-zen.img
qemu-system-x86_64 "${base[@]}" -cdrom "$iso" \
  -kernel "$work/arch/boot/x86_64/vmlinuz-linux-zen" -initrd "$work/arch/boot/x86_64/initramfs-linux-zen.img" \
  -append "archisobasedir=arch archisosearchuuid=$uuid console=ttyS0,115200 plymouth.enable=0 systemd.show_status=1 systemd.journald.forward_to_console=1" \
  -display none -vga std -serial "file:$work/serial.log" &
vm=$!
result="timed out"
for _ in $(seq 1 160); do
  sleep 3
  if grep -qaE 'Started .*([Gg]reetd|[Gg]reeter)|Reached target .*Graphical Interface' "$work/serial.log"; then result="reached the login"; break; fi
  if grep -qaE 'emergency mode|Kernel panic|Failed to mount|ERROR: .*not found' "$work/serial.log"; then result="failed"; break; fi
  kill -0 "$vm" 2>/dev/null || { result="stopped"; break; }
done
# Give the session a few seconds to start before the VM goes.
# Give the session time to start, and the live medium's desktop report
# (reaper-vmreport, about 130 s in) time to arrive.
if [[ $result == "reached the login" ]]; then
  # The speed lines come last, about 25 s after the rest.
  for _ in $(seq 1 75); do grep -qa 'VMREPORT: speed: waited for' "$work/serial.log" && { sleep 3; break; }; sleep 3; done
fi
kill "$vm" 2>/dev/null; wait "$vm" 2>/dev/null
echo "serial boot: $result"
# How light it is, with nothing open: shown on the run's summary page too.
grep -a 'VMREPORT: speed:' "$work/serial.log" | sed 's/\x1b\[[0-9;]*m//g; s/^.*VMREPORT: speed: //' | awk '!seen[$0]++' \
  | while read -r line; do echo "::notice title=Speed::$line"; done
# Limits from the first zen build (Dec 13: 1169 MiB used, Hyprland 226 MiB in a
# VM without a GPU). Going past one is a warning on the build, not a failure:
# a VM's numbers move from run to run.
speed=$(grep -a 'VMREPORT: speed:' "$work/serial.log" | sed 's/\x1b\[[0-9;]*m//g')
over() { echo "::warning title=Heavier than before::$1"; }
mem=$(sed -n 's/.*memory used \([0-9]*\) MiB.*/\1/p' <<<"$speed" | head -n1)
[[ -n $mem && $mem -gt 1400 ]] && over "memory used at the desktop is ${mem} MiB, over the 1400 MiB limit"
# Limits sit a little above the first measured build in a VM without a GPU, where
# both draw in software (quickshell 483 MiB, Hyprland 223 MiB on 0.3 at da5e829).
for p in quickshell:550 Hyprland:300; do
    rss=$(sed -n "s/.*speed: ${p%%:*} rss \([0-9]*\) MiB.*/\1/p" <<<"$speed" | head -n1)
    [[ -n $rss && $rss -gt ${p##*:} ]] && over "${p%%:*} uses ${rss} MiB, over the ${p##*:} MiB limit"
done
if grep -q 'speed: kernel' <<<"$speed" && ! grep -q 'scheduler enabled lavd' <<<"$speed"; then
    over "the scx_lavd scheduler isn't running"
fi
# The report's own pkexec is ended unanswered on purpose; polkitd logs that as
# a failed sign-in, and the report says whether the prompt came up.
grep -aE 'FAILED|Failed to start' "$work/serial.log" | grep -av 'polkitd.*FAILED to authenticate.*org\.freedesktop\.policykit\.exec' \
  | sed 's/\x1b\[[0-9;]*m//g' | sort -u | while read -r line; do
  echo "::warning::$line"
done
grep -av 'VMREPORT' "$work/serial.log" | tail -n 40 | sed 's/\x1b\[[0-9;]*m//g'
if grep -qa 'VMREPORT:' "$work/serial.log"; then
  echo "desktop report (serial run):"
  grep -a 'VMREPORT:' "$work/serial.log" | sed 's/\x1b\[[0-9;]*m//g; s/^.*VMREPORT: //' | awk '!seen[$0]++'
fi
echo "$result" > "$work/result"

# -- 2. pictures: what a person sees --
ovmf=""
for f in /usr/share/ovmf/OVMF.fd /usr/share/OVMF/OVMF_CODE.fd /usr/share/qemu/OVMF.fd; do
  [[ -f $f ]] && { ovmf=$f; break; }
done
if [[ -z $ovmf ]]; then
  echo "::warning::No UEFI firmware found; skipped the pictures."
else
  mon="$work/monitor.sock"
  # A virtual GPU with 3D (virgl, drawn by the runner's Mesa) gives Hyprland a
  # chance; if QEMU can't do that here, plain virtio graphics still shows the
  # boot menu and the splash.
  start_vm() {
    rm -f "$mon"
    qemu-system-x86_64 "${base[@]}" -bios "$ovmf" -cdrom "$iso" "$@" \
      -serial "file:$work/desktop-serial.log" \
      -monitor "unix:$mon,server,nowait" &
    vm=$!
    sleep 4
    kill -0 "$vm" 2>/dev/null
  }
  if start_vm -device virtio-vga-gl -display egl-headless,gl=on; then
    echo "pictures: virtio GPU with 3D"
  else
    start_vm -vga virtio -display none && echo "pictures: virtio GPU without 3D"
  fi
  monitor() {
    printf '%s\n' "$1" | python3 -c '
import socket, sys
s = socket.socket(socket.AF_UNIX); s.connect(sys.argv[1]); s.recv(4096)
s.sendall(sys.stdin.read().encode()); s.recv(4096); s.close()' "$mon" || true
  }
  t=4
  while (( t <= 174 )) && kill -0 "$vm" 2>/dev/null; do
    monitor "$(printf 'screendump %s/shots/%03d.ppm' "$work" "$t")"
    # Late on, press keys the way a person would. Esc closes the welcome, then
    # a tour, each pictured two seconds after it opens and closed with Esc:
    # the launcher (72 s), the key sheet (78), quick settings (84), the power
    # menu (90), the dashboard (96), the window overview (102), clipboard
    # history (108), the emoji picker (114) and the capture panel (120). Then
    # Super+comma and Tab twice for the Settings window's screens page (136 s),
    # Esc, and Super+I, so the last pictures show the installer window.
    (( t == 66 )) && monitor "sendkey esc"
    (( t == 70 )) && monitor "sendkey meta_l-spc"
    (( t == 76 )) && monitor "sendkey meta_l-slash"
    (( t == 82 )) && monitor "sendkey meta_l-a"
    (( t == 88 )) && monitor "sendkey meta_l-esc"
    (( t == 94 )) && monitor "sendkey meta_l-d"
    (( t == 100 )) && monitor "sendkey meta_l-tab"
    (( t == 106 )) && monitor "sendkey meta_l-v"
    (( t == 112 )) && monitor "sendkey meta_l-dot"
    (( t == 118 )) && monitor "sendkey meta_l-shift-s"
    (( t == 74 || t == 80 || t == 86 || t == 92 || t == 98 || t == 104 || t == 110 || t == 116 || t == 122 )) && monitor "sendkey esc"
    (( t == 124 )) && monitor "sendkey meta_l-comma"
    (( t == 128 || t == 130 )) && monitor "sendkey tab"
    (( t == 138 )) && monitor "sendkey esc"
    (( t == 144 )) && monitor "sendkey meta_l-i"
    sleep 2; t=$((t + 2))
  done

  kill "$vm" 2>/dev/null; wait "$vm" 2>/dev/null
  # What the desktop shell said in this run (reaper-vmreport on the live medium).
  if grep -qa 'VMREPORT:' "$work/desktop-serial.log" 2>/dev/null; then
    echo "desktop report:"
    grep -a 'VMREPORT:' "$work/desktop-serial.log" | sed 's/\x1b\[[0-9;]*m//g; s/^.*VMREPORT: //'
  fi
  python3 .github/boot-shots.py "$work" || true
fi

# The report from either run, read for what's wrong: the serial run usually
# lasts long enough to carry it, the pictures run sometimes.
cat "$work/serial.log" "$work/desktop-serial.log" 2>/dev/null | grep -a 'VMREPORT:' > "$work/reports.log" || true
if [[ -s $work/reports.log ]]; then
  # The scripts that read Hyprland's screens, and the launcher's way of
  # starting apps, checked against the real Hyprland in the VM.
  if grep -a 'VMREPORT: hyprland: screens as the scripts read them:' "$work/reports.log" | tr -d '\r' | grep -q 'them: *$'; then
    echo "::warning title=Screens unread::Super+P and the lid found no screen in Hyprland's real list."
  fi
  if grep -aq "VMREPORT: polkit: pkexec didn't bring up" "$work/reports.log"; then
    echo "::warning title=Admin prompt::pkexec in the session didn't bring up the shell's password prompt."
  fi
  if grep -aq 'VMREPORT: polkit: nothing asks' "$work/reports.log"; then
    echo "::warning title=Admin prompt::Nothing on the desktop asks for the admin password, so pkexec and updates can't."
  fi
  if grep -aq 'VMREPORT: hyprland: config errors:' "$work/reports.log"; then
    echo "::warning title=Config errors::Hyprland couldn't read part of the desktop's config: $(grep -a 'VMREPORT: hyprland: config errors:' "$work/reports.log" | tr -d '\r' | head -n1 | cut -c1-400)"
  fi
  if grep -aq 'VMREPORT: settings: password change:' "$work/reports.log" \
     && ! grep -a 'VMREPORT: settings: password change:' "$work/reports.log" | tr -d '\r' \
          | grep -q "change: ok; a wrong current one: fail the current password isn't right; the same one again: fail "; then
    echo "::warning title=Password::Settings > About couldn't change a password the way it should: $(grep -a 'VMREPORT: settings: password change:' "$work/reports.log" | tr -d '\r' | head -n1 | sed 's/^.*password change: //' | cut -c1-300)"
  fi
  if grep -aq "VMREPORT: hyprland: an app didn't start the launcher's way" "$work/reports.log"; then
    echo "::warning title=Launcher::An app sent to Hyprland the launcher's way didn't start."
  fi
  # Arch updated Qt and hasn't rebuilt quickshell against it yet: the shell
  # may crash (reaper-desktop starts it again) until the rebuild lands.
  if grep -aq 'VMREPORT: .*Quickshell was built against Qt' "$work/reports.log"; then
    echo "::warning title=Quickshell needs a rebuild::$(grep -a 'VMREPORT: .*Quickshell was built against Qt' "$work/reports.log" | tr -d '\r' | sed 's/^.*\(Quickshell was built against Qt [0-9.]* but the system has updated to Qt [0-9.]*\).*$/\1/' | head -n1)"
  fi
  # A script error in the shell (a call to something that isn't there) keeps
  # the desktop up but quietly breaks what it was for, so name each one.
  grep -a 'VMREPORT: .*\(TypeError\|ReferenceError\|Unable to assign \[undefined\]\)' "$work/reports.log" \
    | sed 's/\x1b\[[0-9;]*m//g; s/^.*VMREPORT: *//; s/^ *WARN scene: //' | sort -u | head -n 20 \
    | while read -r line; do echo "::warning title=Shell script error::$line"; done
  # A shell that failed to load falls back to a still wallpaper and looks
  # almost fine in the pictures, so fail the step on it.
  if grep -aqE 'VMREPORT: .*(caused by @|is not a type|Type [A-Za-z]+ unavailable)' "$work/reports.log"; then
    echo "::error::The desktop shell didn't load; see the shell.log lines above."
    shell_failed=1
  fi
else
  echo "::warning::No desktop report on the serial line."
fi

[[ $result == "reached the login" && -z ${shell_failed:-} ]]
