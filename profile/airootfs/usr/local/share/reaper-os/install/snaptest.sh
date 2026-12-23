#!/bin/bash
# Test only. reaper-selftest copies this into the system it just installed,
# where it runs on each of the next three boots (GitHub's install test):
#   1. normal boot: save a snapshot, change the system, boot the snapshot next
#   2. the snapshot: check it's the old system on a RAM layer, then keep it
#   3. normal boot again: check the kept snapshot is now the system, then
#      hibernate, where the installer set it up
#   4. switching on again resumes: a mark kept only in memory is still there
# State lives on the boot partition, which every boot shares. Powers off after
# each stage so the test can boot the next one.
state=/boot/reaper-snaptest
say() { echo "SNAPTEST: $*" >/dev/console; echo "SNAPTEST: $*"; }
stage=$(cat "$state" 2>/dev/null || echo 1)
sleep 8   # let the login start first, so the test sees it
case $stage in
1)
    # The graveyard sign-in, as greetd's greeter: a wrong password turned
    # away, then the right one ("reaper", reaper-selftest's) starts the desktop.
    # qs ipc only finds the shell on its own Wayland display: cage's.
    gq() {
        local run="/run/user/$(id -u greeter)"
        runuser -u greeter -- env XDG_RUNTIME_DIR="$run" WAYLAND_DISPLAY="$(ls "$run" 2>/dev/null | grep -m1 -x 'wayland-[0-9]*')" \
            qs -p /usr/share/reaper-os/quickshell/greeter.qml ipc call greeter "$@" 2>&1
    }
    for _ in $(seq 1 40); do pgrep -u greeter -f greeter.qml >/dev/null && break; sleep 2; done
    say "greeter: cage $(pgrep -u greeter -x cage >/dev/null && echo running || echo 'not running'), the graveyard $(pgrep -u greeter -f greeter.qml >/dev/null && echo running || echo 'not running'), tuigreet $(pgrep -x tuigreet >/dev/null && echo running || echo 'not running')"
    if pgrep -u greeter -f greeter.qml >/dev/null; then
        sleep 6
        say "greeter: shows $(gq state)"
        sleep 8   # time for the test's picture of it, untouched
        gq login not-the-password >/dev/null
        sleep 8
        say "greeter: after a wrong password: $(gq state)"
        sleep 1
        gq login reaper >/dev/null
        for _ in $(seq 1 45); do pgrep -u reaper -x Hyprland >/dev/null && break; sleep 2; done
        say "greeter: the right one: $(pgrep -u reaper -x Hyprland >/dev/null && echo 'signed in, the desktop started' || echo 'NOT signed in'), remembered $(cat /var/lib/reaper-greeter/last-user 2>/dev/null)"
    fi
    # Printing: CUPS answers (it starts when asked), Avahi looks for printers
    # on the network, and names like printer.local resolve.
    say "printing: $(runuser -u reaper -- reaper-settings printers 2>&1 | head -n1 | cut -f2), avahi $(systemctl is-active avahi-daemon 2>&1), .local names $(grep -q '^hosts:.*mdns_minimal' /etc/nsswitch.conf && echo yes || echo no), its page $(c=$(curl -s -o /dev/null -w '%{http_code}' --max-time 10 http://localhost:631/admin 2>/dev/null); [ "$c" = 401 ] && echo 'asks for a password' || echo "answered $c")"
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
    swapon --show=NAME --noheadings | grep -qx /swap/swapfile || { say "hibernate: no swap file, not set up"; systemctl poweroff; exit 0; }
    # /dev/shm is memory only: the mark survives a resume, never a fresh boot.
    echo "$$" > /dev/shm/reaper-snaptest
    printf '#!/bin/sh\n[ "$1" = post ] && : > /dev/shm/reaper-snaptest-resumed\nexit 0\n' > /usr/lib/systemd/system-sleep/reaper-snaptest
    chmod 755 /usr/lib/systemd/system-sleep/reaper-snaptest
    say "hibernate: logind $(busctl call org.freedesktop.login1 /org/freedesktop/login1 org.freedesktop.login1.Manager CanHibernate 2>&1), $(grep -o 'resume[a-z_]*=[^ ]*' /proc/cmdline | tr '\n' ' ')hooks $(lsinitcpio /boot/initramfs-linux-zen.img 2>/dev/null | grep -c 'hooks/resume$')"
    echo 4 > "$state"
    say "hibernating"
    if ! out=$(systemctl hibernate 2>&1); then
        say "hibernate FAILED: $out"; echo done > "$state"; systemctl poweroff; exit 0
    fi
    # systemctl returns once logind has the job; wait for the way back.
    for _ in $(seq 1 300); do [ -e /dev/shm/reaper-snaptest-resumed ] && break; sleep 1; done
    if [ -e /dev/shm/reaper-snaptest-resumed ]; then
        say "resumed: mark $( [ "$(cat /dev/shm/reaper-snaptest 2>/dev/null)" = "$$" ] && echo kept || echo LOST), swap $(swapon --show=NAME --noheadings | tr '\n' ' ')"
    else
        say "hibernate: never went"
    fi
    echo done > "$state"
    rm -f /usr/lib/systemd/system-sleep/reaper-snaptest
    ;;
4)
    say "boot 4: a fresh boot, not a resume"
    echo done > "$state"
    ;;
*) exit 0 ;;
esac
systemctl poweroff
