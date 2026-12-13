#!/usr/bin/env bash
# reaper-addon: new copies the example, list reports it, off and on keep the
# folder, bad names are refused, and each change asks the desktop to reload.
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
t="$(mktemp -d)"; trap 'rm -rf "$t"' EXIT
mkdir -p "$t/bin" "$t/home" "$t/share"
cp -r "$here/packages/reaper-os-desktop/addons" "$t/share/addons"
printf '#!/bin/sh\necho "$*" >>"%s"\n' "$t/ipc" >"$t/bin/qs"; chmod +x "$t/bin/qs"
export PATH="$t/bin:$PATH" HOME="$t/home" XDG_CONFIG_HOME="$t/home/.config" REAPER_SHARE="$t/share"
run() { sh "$here/packages/reaper-os-desktop/reaper-addon" "$@"; }
fail() { echo "FAIL: $*" >&2; exit 1; }

[ -z "$(run list)" ] || fail "list isn't empty with no add-ons"
d="$(run new moon)"
[ -f "$d/bar.qml" ] && [ -f "$d/panel.qml" ] && [ -f "$d/moon.js" ] || fail "new didn't copy the example"
grep -q "ipc call addons reload" "$t/ipc" || fail "new didn't ask the desktop to reload"
run new moon 2>/dev/null && fail "new over an existing add-on"
run new '../x' 2>/dev/null && fail "a name with a slash was taken"
run new 'a b' 2>/dev/null && fail "a name with a space was taken"
line="$(run list)"
case "$line" in "moon	yes	yes	on	The moon"*) ;; *) fail "list: $line" ;; esac
run off moon; run off moon
[ "$(grep -c . "$XDG_CONFIG_HOME/reaper-os/addons-off")" = 1 ] || fail "off twice wrote it twice"
case "$(run list)" in "moon	yes	yes	off	"*) ;; *) fail "off isn't listed off" ;; esac
[ -d "$d" ] || fail "off removed the folder"
run on moon
case "$(run list)" in "moon	yes	yes	on	"*) ;; *) fail "on isn't listed on" ;; esac
rm "$d/bar.qml"
case "$(run list)" in "moon	no	yes	on	"*) ;; *) fail "a panel-only add-on" ;; esac
mkdir "$XDG_CONFIG_HOME/reaper-os/addons/empty"
[ "$(run list | wc -l)" = 1 ] || fail "a folder with no bar or panel was listed"
run open moon; grep -q "ipc call addons toggle moon" "$t/ipc" || fail "open"
[ "$(run dir)" = "$XDG_CONFIG_HOME/reaper-os/addons" ] || fail "dir"
echo ok
