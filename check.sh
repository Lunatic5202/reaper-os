#!/usr/bin/env bash
# Offline sanity checks that run anywhere (no archiso, no root, no network).
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$here"
fail=0
ok() { printf 'PASS  %s\n' "$1"; }
bad() { printf 'FAIL  %s\n' "$1"; fail=1; }

for f in build.sh run-vm.sh check.sh profile/profiledef.sh packages/reaper-os-desktop/reaper-session \
         packages/reaper-os-desktop/reaper-overlay profile/airootfs/usr/local/bin/reaper-install; do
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
[[ -x profile/airootfs/usr/local/bin/reaper-install ]] && ok "installer is executable" || bad "installer not executable"
grep -q '\["/usr/local/bin/reaper-install"\]="0:0:755"' profile/profiledef.sh \
    && ok "installer permissions in profiledef" || bad "installer permissions in profiledef"
grep -q 'airootfs/opt/reaper-os/repo' build.sh && ok "ISO ships the package repo" || bad "ISO repo copy"
grep -q 'check-updates' packages/reaper-os-desktop/reaperd-reaper-os.conf && ok "update check drop-in" || bad "update check drop-in"
grep -q '^C /home/reaper/.config/hypr/hyprland.conf' profile/airootfs/etc/tmpfiles.d/reaper-live.conf \
    && ok "live session gets the installer key" || bad "live hyprland config"
if command -v python3 >/dev/null; then
    python3 - <<'PY' && ok "archinstall config" || bad "archinstall config"
import json
c = json.load(open("profile/airootfs/usr/local/share/reaper-os/install/user_configuration.json"))
repos = c["mirror_config"]["custom_repositories"]
assert repos == [{"name": "reaperos", "url": "file:///opt/reaper-os/repo",
                  "sign_check": "Optional", "sign_option": "TrustAll"}], repos
for p in ("deathreaper", "reaper-os-desktop", "greetd", "greetd-tuigreet"):
    assert p in c["packages"], p
assert c["services"] == ["greetd"]
assert c["profile_config"]["profile"]["main"] == "Minimal"
assert c["bootloader_config"]["bootloader"] == "Systemd-boot"
assert c["audio_config"]["audio"] == "pipewire"
assert c["network_config"]["type"] == "nm"
assert any("/etc/greetd/config.toml" in x for x in c["custom_commands"])
assert any("[reaperos" in x and "/etc/pacman.conf" in x for x in c["custom_commands"])
# Nothing personal or secret is baked into the ISO.
for k in ("users", "!users", "root_enc_password", "!root-password", "disk_config", "auth_config"):
    assert k not in c, k
PY
fi
for f in reaper.plymouth reaper.script reaper.png reaper-dark.png entry.png bullet.png; do
    [[ -s packages/reaper-os-plymouth/reaper/$f ]] || bad "splash theme file missing: $f"
done
grep -q '^ScriptFile=/usr/share/plymouth/themes/reaper/reaper.script$' packages/reaper-os-plymouth/reaper/reaper.plymouth \
    && ok "splash theme paths" || bad "splash theme paths"
[[ -s packages/reaper-os-desktop/wallpaper.png ]] && grep -q 'swaybg .*wallpaper.png' packages/reaper-os-desktop/hyprland.conf \
    && ok "wallpaper shipped and shown" || bad "wallpaper"
if command -v python3 >/dev/null && python3 -c 'import PIL' 2>/dev/null; then
    python3 - <<'PY' && ok "art sizes" || bad "art sizes"
from PIL import Image
assert Image.open("profile/syslinux/splash.png").size == (640, 480)
assert Image.open("packages/reaper-os-desktop/wallpaper.png").size == (1920, 1080)
assert Image.open("packages/reaper-os-plymouth/reaper/reaper.png").mode == "RGBA"
PY
fi
! grep -rq "Arch Linux install medium" profile/syslinux profile/efiboot profile/grub \
    && ok "boot menus say Reaper OS" || bad "boot menu still says Arch Linux"
exit $fail
