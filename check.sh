#!/usr/bin/env bash
# Offline sanity checks that run anywhere (no archiso, no root, no network).
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$here"
fail=0
ok() { printf 'PASS  %s\n' "$1"; }
bad() { printf 'FAIL  %s\n' "$1"; fail=1; }

for f in build.sh run-vm.sh check.sh profile/profiledef.sh packages/reaper-os-desktop/reaper-session \
         packages/reaper-os-desktop/reaper-overlay; do
    if bash -n "$f" 2>/dev/null || sh -n "$f" 2>/dev/null; then ok "shell syntax: $f"; else bad "shell syntax: $f"; fi
done
for f in packages/*/PKGBUILD; do
    if bash -n "$f"; then ok "PKGBUILD syntax: $f"; else bad "PKGBUILD syntax: $f"; fi
done

# shellcheck disable=SC1091
( declare -A file_permissions
  source profile/profiledef.sh
  [[ $iso_name == reaperos ]] && [[ $iso_label == REAPEROS_* ]] ) && ok "profiledef names" || bad "profiledef names"

dupes="$(grep -v '^\s*#' profile/packages.x86_64 | sed '/^\s*$/d' | sort | uniq -d)"
[[ -z $dupes ]] && ok "no duplicate packages" || bad "duplicate packages: $dupes"
for p in deathreaper reaper-os-desktop greetd; do
    grep -qx "$p" profile/packages.x86_64 && ok "package listed: $p" || bad "package missing: $p"
done
grep -q '^Server = file://@REAPEROS_REPO@$' profile/pacman.conf && ok "local repo placeholder" || bad "local repo placeholder"
[[ ! -e profile/airootfs/etc/systemd/system/getty@tty1.service.d/autologin.conf ]] \
    && ok "no root autologin on tty1 (greetd owns it)" || bad "root autologin still on tty1"
[[ $(readlink profile/airootfs/etc/systemd/system/display-manager.service) == /usr/lib/systemd/system/greetd.service ]] \
    && ok "greetd enabled" || bad "greetd not enabled"
if command -v python3 >/dev/null; then
    python3 - <<'PY' && ok "greetd config parses" || bad "greetd config"
import tomllib
c = tomllib.load(open("profile/airootfs/etc/greetd/reaper-live.toml", "rb"))
assert c["initial_session"] == {"command": "reaper-session", "user": "reaper"}
assert c["terminal"]["vt"] == 1
PY
fi
grep -q '^exec-once = reaper-overlay$' packages/reaper-os-desktop/hyprland.conf && ok "overlay autostarts" || bad "overlay autostart"
grep -q 'deathreaper-reaperd.service' packages/reaper-os-desktop/hyprland.conf && ok "reaperd autostarts" || bad "reaperd autostart"
exit $fail
