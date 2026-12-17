#!/bin/bash
# reaper-settings startup, startup-set, startup-add and startup-remove, against
# a made-up home and system: bash tests/test-startup.sh
set -u
s="$(cd "$(dirname "$0")/.." && pwd)/packages/reaper-os-desktop/reaper-settings"
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
mkdir -p "$t/home/.config/autostart" "$t/etc/xdg/autostart" "$t/usr/share/applications" "$t/bin"
# systemctl stands in, noting the reload.
printf '#!/bin/sh\necho "systemctl $*" >>"%s/log"\n' "$t" >"$t/bin/systemctl"; chmod +x "$t/bin/systemctl"
entry() { printf '[Desktop Entry]\nType=Application\nName=%s\nExec=%s\n%s\n[Desktop Action x]\nName=Other\n' "$2" "${2,,}" "${3:-}" >"$t/$1"; }
entry etc/xdg/autostart/keyring.desktop Keyring
entry etc/xdg/autostart/gnomeonly.desktop 'GNOME thing' 'OnlyShowIn=GNOME;'
entry etc/xdg/autostart/notkde.desktop 'Not for KDE' 'NotShowIn=KDE;'
entry etc/xdg/autostart/nothere.desktop 'Not here' 'NotShowIn=Hyprland;'
entry etc/xdg/autostart/both.desktop 'For both' 'OnlyShowIn=KDE;Hyprland;'
entry etc/xdg/autostart/skipped.desktop Skipped 'X-systemd-skip=true'
entry etc/xdg/autostart/gone.desktop Gone 'TryExec=/nowhere/gone'
entry etc/xdg/autostart/sysoff.desktop 'Off already' 'Hidden=true'
entry etc/xdg/autostart/tweaked.desktop Tweaked
entry home/.config/autostart/tweaked.desktop 'My tweak' 'Exec=tweak --quiet'
entry home/.config/autostart/discord.desktop Discord
entry usr/share/applications/steam.desktop Steam
entry usr/share/applications/keyring.desktop Keyring
run() { env -i PATH="$t/bin:$PATH" HOME="$t/home" XDG_CONFIG_DIRS="$t/etc/xdg" XDG_DATA_DIRS="$t/usr/share" XDG_CURRENT_DESKTOP=Hyprland bash "$s" "$@"; }
bad=0
want() { if ! eval "$1"; then echo "FAIL $2"; bad=1; fi; }
out=$(run startup)
want 'grep -qxP "start\tkeyring.desktop\t1\tsystem\tKeyring" <<<"$out"' "a system entry, on: $out"
want 'grep -qxP "start\tdiscord.desktop\t1\tmine\tDiscord" <<<"$out"' "one of yours"
want 'grep -qxP "start\ttweaked.desktop\t1\tchanged\tMy tweak" <<<"$out" && [ "$(grep -c tweaked <<<"$out")" = 1 ]' "yours hides the system's, once"
want 'grep -qxP "start\tnotkde.desktop\t1\tsystem\tNot for KDE" <<<"$out" && grep -qP "^start\tboth.desktop" <<<"$out"' "ones that start here"
want '! grep -qE "gnomeonly|nothere|skipped|gone" <<<"$out"' "ones that never start here stay out"
want 'grep -qxP "start\tsysoff.desktop\t0\tsystem\tOff already" <<<"$out"' "one the system ships off"
# Switching a system one off: your copy, hidden; on again: your copy gone.
want '[[ $(run startup-set keyring.desktop off) == ok ]]' "keyring off"
k="$t/home/.config/autostart/keyring.desktop"
want '[ -f "$k" ] && [ "$(sed -n 2p "$k")" = "Hidden=true" ] && grep -qx "Exec=keyring" "$k"' "a copy of it, hidden"
want 'run startup | grep -qxP "start\tkeyring.desktop\t0\tchanged\tKeyring"' "read back as off"
want 'grep -qx "systemctl --user daemon-reload" "$t/log"' "systemd sees it at the next sign-in"
want '[[ $(run startup-set keyring.desktop on) == ok ]] && [ ! -e "$k" ]' "on again: the copy goes"
want 'run startup | grep -qxP "start\tkeyring.desktop\t1\tsystem\tKeyring"' "the system's own again"
# One you changed keeps your change when switched off and on.
want '[[ $(run startup-set tweaked.desktop off) == ok ]] && [[ $(run startup-set tweaked.desktop on) == ok ]]' "tweaked off and on"
tw="$t/home/.config/autostart/tweaked.desktop"
want '[ -f "$tw" ] && grep -qx "Exec=tweak --quiet" "$tw" && ! grep -q "^Hidden" "$tw"' "your change kept"
want '[[ $(run startup-set sysoff.desktop on) == ok ]] && ! grep -q "^Hidden" "$t/home/.config/autostart/sysoff.desktop" && run startup | grep -qxP "start\tsysoff.desktop\t1\tchanged\tOff already"' "one the system ships off, on"
want '[ "$(grep -c "^Hidden=true" "$t/etc/xdg/autostart/sysoff.desktop")" = 1 ]' "the system's file isn't touched"
# Adding and removing.
want '[[ $(run startup-add steam.desktop) == ok ]] && run startup | grep -qxP "start\tsteam.desktop\t1\tmine\tSteam"' "Steam added"
want '[[ $(run startup-add keyring.desktop) == ok ]] && [ ! -e "$k" ]' "adding a system one just leaves it on"
want '[[ $(run startup-remove steam.desktop) == ok ]] && [ ! -e "$t/home/.config/autostart/steam.desktop" ]' "Steam removed"
want '[[ $(run startup-remove tweaked.desktop) == fail* ]] && [ -f "$tw" ]' "one the system has can't be removed"
# Refusals.
want '[[ $(run startup-add nothing.desktop) == fail* ]]' "no such app"
want '[[ $(run startup-set ../x.desktop off) == fail* ]] && [[ $(run startup-add "a b.desktop") == fail* ]]' "odd names refused"
want '[[ $(run startup-set keyring.desktop maybe) == fail* ]] && [[ $(run startup-set nothing.desktop off) == fail* ]]' "odd switches refused"
want '! ls -a "$t/home/.config/autostart" | grep -q "^\.autostart"' "no temporary file left"
exit $bad
