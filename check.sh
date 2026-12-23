#!/usr/bin/env bash
# Offline sanity checks that run anywhere (no archiso, no root, no network).
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$here"
fail=0
ok() { printf 'PASS  %s\n' "$1"; }
bad() { printf 'FAIL  %s\n' "$1"; fail=1; }

for f in build.sh run-vm.sh check.sh .github/ci-build.sh .github/boot-test.sh profile/profiledef.sh packages/reaper-os-desktop/reaper-session \
         packages/reaper-os-desktop/reaper-overlay profile/airootfs/usr/local/bin/reaper-install install-rice.sh tests/test-installers.sh \
         packages/reaper-os-desktop/reaper-update tests/test-update.sh packages/reaper-os-desktop/reaper-settings tests/test-settings.sh packages/reaper-os-desktop/reaper-apptheme tests/test-apptheme.sh packages/reaper-os-desktop/reaper-addon tests/test-addon.sh \
         packages/reaper-os-desktop/snapshot/reaper-snapshot packages/reaper-os-desktop/snapshot/reaper-snapshot-prompt \
         packages/reaper-os-desktop/snapshot/initcpio-hook tests/test-snapshot.sh .github/install-test.sh \
         profile/airootfs/usr/local/bin/reaper-vmreport profile/airootfs/usr/local/share/reaper-os/install/snaptest.sh \
         packages/reaper-os-desktop/reaper-disk tests/test-disk.sh packages/reaper-os-desktop/reaper-lid packages/reaper-os-desktop/reaper-project \
         packages/reaper-os-desktop/reaper-get tests/test-get.sh tests/test-wifiqr.sh tests/test-btaudio.sh tests/test-scancode.sh tests/test-voice.sh packages/reaper-os-desktop/reaper-hibernate tests/test-hibernate.sh packages/reaper-os-desktop/reaper-appimage tests/test-appimage.sh; do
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
grep -qF 'hl.exec_cmd("reaper-overlay")' packages/reaper-os-desktop/hyprland.lua && ok "overlay autostarts" || bad "overlay autostart"
grep -q 'deathreaper-reaperd.service' packages/reaper-os-desktop/hyprland.lua && ok "reaperd autostarts" || bad "reaperd autostart"
[[ -x profile/airootfs/usr/local/bin/reaper-install ]] && ok "installer is executable" || bad "installer not executable"
grep -q '\["/usr/local/bin/reaper-install"\]="0:0:755"' profile/profiledef.sh \
    && ok "installer permissions in profiledef" || bad "installer permissions in profiledef"
grep -q 'airootfs/opt/reaper-os/repo' build.sh && ok "ISO ships the package repo" || bad "ISO repo copy"
grep -q 'check-updates' packages/reaper-os-desktop/reaperd-reaper-os.conf && ok "update check drop-in" || bad "update check drop-in"
grep -q '^C /home/reaper/.config/reaper-os/hyprland.lua' profile/airootfs/etc/tmpfiles.d/reaper-live.conf \
    && grep -qF 'require("/usr/share/reaper-os/hypr/hyprland")' profile/airootfs/usr/local/share/reaper-os/live/hyprland.lua \
    && ok "live session gets the installer key" || bad "live hyprland config"
if command -v python3 >/dev/null; then
    python3 - <<'PY' && ok "archinstall config" || bad "archinstall config"
import json
c = json.load(open("profile/airootfs/usr/local/share/reaper-os/install/user_configuration.json"))
repos = c["mirror_config"]["custom_repositories"]
assert repos == [{"name": "reaperos", "url": "file:///opt/reaper-os/repo",
                  "sign_check": "Optional", "sign_option": "TrustAll"}], repos
for p in ("deathreaper", "reaper-os-desktop", "greetd", "greetd-tuigreet", "cage", "cups", "avahi", "nss-mdns", "ipp-usb"):
    assert p in c["packages"], p
assert c["services"] == ["greetd", "bluetooth", "power-profiles-daemon", "reaper-scx"]
assert c["profile_config"]["profile"]["main"] == "Minimal"
assert c["bootloader_config"]["bootloader"] == "Systemd-boot"
assert c["audio_config"]["audio"] == "pipewire"
assert c["network_config"]["type"] == "nm"
assert any("/etc/greetd/config.toml" in x and 'command = "reaper-greeter"' in x and "/var/lib/reaper-greeter" in x for x in c["custom_commands"])
assert any("[reaperos" in x and "/etc/pacman.conf" in x for x in c["custom_commands"])
assert any("systemctl enable cups.socket avahi-daemon.service" in x and "mdns_minimal [NOTFOUND=return]" in x for x in c["custom_commands"])
# Nothing personal or secret is baked into the ISO.
for k in ("users", "!users", "root_enc_password", "!root-password", "disk_config", "auth_config"):
    assert k not in c, k
PY
fi
for f in reaper.plymouth reaper.script entry.png bullet.png bar.png track.png frame-{00..95}.png small-{00..95}.png; do
    [[ -s packages/reaper-os-plymouth/reaper/$f ]] || bad "splash theme file missing: $f"
done
grep -q '^ScriptFile=/usr/share/plymouth/themes/reaper/reaper.script$' packages/reaper-os-plymouth/reaper/reaper.plymouth \
    && ok "splash theme paths" || bad "splash theme paths"
grep -q '^FRAMES = 96;' packages/reaper-os-plymouth/reaper/reaper.script && ok "splash plays 96 frames" || bad "splash frame count"
( grep -A1 'QuickSettings {' packages/reaper-os-desktop/quickshell/shell.qml | grep -q 'id: settings' \
  && grep -qF 'hl.bind(key("A"), hl.dsp.global("reaper:settings"))' packages/reaper-os-desktop/hyprland.lua \
  && grep -qF 'hl.dsp.global("reaper:playpause")' packages/reaper-os-desktop/hyprland.lua \
  && grep -q 'Quiet.active' packages/reaper-os-desktop/quickshell/Notifications.qml \
  && grep -q "'bluez-utils'" packages/reaper-os-desktop/PKGBUILD \
  && grep -q "'networkmanager'" packages/reaper-os-desktop/PKGBUILD ) \
  && ok "quick settings wired: Super+A, media keys, quiet, radios" || bad "quick settings wiring"
( grep -q 'mood: Reaper.mood' packages/reaper-os-desktop/quickshell/Wallpaper.qml \
  && grep -q 'Reaper.notice(' packages/reaper-os-desktop/quickshell/Notifications.qml \
  && grep -q 'Reaper.setPower(' packages/reaper-os-desktop/quickshell/Wallpaper.qml \
  && grep -q 'target: "reaper"' packages/reaper-os-desktop/quickshell/shell.qml \
  && grep -q 'ipc call reaper doze' packages/reaper-os-desktop/hypridle.conf \
  && grep -q 'ipc call reaper wake' packages/reaper-os-desktop/hypridle.conf ) \
  && ok "the reaper reacts: notifications, battery, idle" || bad "reaper reactions wiring"
( d=packages/reaper-os-desktop
  grep -q 'LockScreen {}' $d/quickshell/shell.qml \
  && grep -q 'config: "reaper-lock"' $d/quickshell/LockScreen.qml \
  && grep -qx 'auth include login' $d/pam-reaper-lock \
  && grep -q 'etc/pam.d/reaper-lock' $d/PKGBUILD \
  && grep -q 'ipc call lock lock' $d/reaper-lock \
  && grep -q 'exec hyprlock --config' $d/reaper-lock \
  && grep -q 'allow_session_lock_restore = true' $d/hyprland.lua \
  && for f in lock.json clock.png font.png entry.png bullet.png shade.png; do [[ -s $d/lock/$f ]] || exit 1; done ) \
  && ok "living lock screen wired, with hyprlock to fall back on" || bad "lock screen wiring"
# The unlock cut-ins: five scenes, packaged, never the same twice running,
# skipped by a key or a click, and none at all with reduced motion.
( set -e
  d=packages/reaper-os-desktop q=packages/reaper-os-desktop/quickshell
  grep -qx '_cutin=(mid big huge band speed arrow portrait eyes cutline padlock padlock-big sparks vs platform streak)' $d/PKGBUILD
  for f in mid big huge band speed arrow portrait eyes cutline padlock padlock-big sparks vs platform streak; do [[ -s $d/lock/cutin/$f.png ]]; done
  [[ -s $d/lock/cutin/cutin.json ]]
  for sc in slash stage banner fight battle; do grep -q "ci.scene === \"$sc\"" $q/LockCutIn.qml; grep -q "\"$sc\"" $q/LockScreen.qml; done
  grep -q 'filter(c => c !== cutin)' $q/LockScreen.qml
  grep -q 'onSkipped: if (root.auth === "accepted") { Sound.stopScene(); root.letGo() }' $q/LockScreen.qml
  grep -q 'if (!Motion.reduced) Sound.scene(root.cutin)' $q/LockScreen.qml
  grep -q '"cutin-" + name + ".wav"' $q/Sound.qml
  for sc in slash stage banner fight battle; do grep -qw "cutin-$sc" <<<"$(cd $d && source PKGBUILD && echo ${_sounds[@]})"; done
  grep -q 'onCutinDone: if (root.auth === "accepted") root.letGo()' $q/LockScreen.qml
  for f in $(grep -o '"[a-z-]*\.png"' $q/LockCutIn.qml | tr -d '"'); do grep -q "${f%.png}" <<<"$(grep -x '_cutin=(.*)' $d/PKGBUILD)"; done
  grep -q 'lv.auth === "accepted" && !lv.reduced ? lv.cutin' $q/LockView.qml
  grep -q "'quickshell/LockCutIn.qml'" $d/PKGBUILD ) \
  && ok "unlock cut-ins: five game-style scenes with the reaper and their own sounds, packaged, skippable, off with reduced motion" || bad "unlock cut-ins"
# The dashboard: Super+D or a click on the bar's clock; notifications are kept
# for it in memory only.
( set -e
  d=packages/reaper-os-desktop q=packages/reaper-os-desktop/quickshell
  grep -q 'hl.dsp.global("reaper:dashboard")' $d/hyprland.lua
  grep -q 'name: "dashboard"' $q/Dashboard.qml
  grep -q 'onDashboardRequested: dashboard.toggle()' $q/shell.qml
  grep -q 'onClockClicked: win.dashboardRequested()' $q/Bar.qml
  grep -q 'History.add(n.appName, n.summary, n.body' $q/Notifications.qml
  ! grep -q 'FileView\|execDetached\|Process' $q/History.qml
  for f in Dashboard DashboardPanel History; do grep -q "'quickshell/$f.qml'" $d/PKGBUILD; grep -q " $f.qml" $d/PKGBUILD; done
  grep -q '"Super D", "dashboard"' $q/KeysPanel.qml
  grep -q 'path: "/proc/stat"' $q/Dashboard.qml; grep -q 'objectName: "vitals"' $q/DashboardPanel.qml
  grep -B4 'onTriggered: { stat.reload(); meminfo.reload()' $q/Dashboard.qml | grep -q 'running: root.open' ) \
  && ok "dashboard: Super+D or the clock, notices kept in memory only, vitals read only while open, packaged, on the key sheet" || bad "dashboard wiring"
# Clipboard history (cliphist) on Super+V and the emoji picker on Super+period;
# window float moved to Super+T so V is free.
( set -e
  d=packages/reaper-os-desktop q=packages/reaper-os-desktop/quickshell
  grep -q 'hl.dsp.global("reaper:clipboard")' $d/hyprland.lua
  grep -q 'key("period"), hl.dsp.global("reaper:emoji")' $d/hyprland.lua
  grep -q 'key("T"), hl.dsp.window.float' $d/hyprland.lua
  ! grep -q 'key("V"), hl.dsp.window.float' $d/hyprland.lua
  grep -q 'name: "clipboard"' $q/Clipboard.qml
  grep -q '"--watch", "cliphist"' $q/Clipboard.qml
  grep -q 'name: "emoji"' $q/Emoji.qml
  grep -q 'Clipboard {' $q/shell.qml; grep -q 'Emoji {' $q/shell.qml
  grep -q "'cliphist'" $d/PKGBUILD
  for f in PickerPanel Clipboard Emoji; do grep -q "'quickshell/$f.qml'" $d/PKGBUILD; grep -q " $f.qml" $d/PKGBUILD; done
  grep -q "'emoji.json'" $d/PKGBUILD; grep -q 'lock-day.png emoji.json' $d/PKGBUILD
  python3 -c "import json,sys; e=json.load(open('$d/emoji.json')); sys.exit(0 if len(e) > 1000 and all(len(x) == 2 for x in e) else 1)"
  grep -q '"Super V", "clipboard history"' $q/KeysPanel.qml
  grep -q '"Super T", "float or tile"' $q/KeysPanel.qml ) \
  && ok "clipboard history on Super+V and emoji on Super+., packaged, on the key sheet" || bad "clipboard and emoji wiring"
# Screenshots and recording: Print, Shift+Print, Super+Shift+S, Super+Shift+R,
# done by reaper-shot; a recording shows on the bar and stops from there.
( set -e
  d=packages/reaper-os-desktop q=packages/reaper-os-desktop/quickshell
  sh -n $d/reaper-shot
  for g in screenshot screenshot-screen capture record markup; do grep -q "hl.dsp.global(\"reaper:$g\")" $d/hyprland.lua; grep -q "name: \"$g\"" $q/Capture.qml; done
  ! grep -q 'grim -g' $d/hyprland.lua
  grep -q 'Capture { id: capture' $q/shell.qml
  grep -q 'recording: capture.recording' $q/shell.qml; grep -q 'onStopRecordingRequested: capture.stop()' $q/shell.qml
  grep -q 'onRecordClicked: win.stopRecordingRequested()' $q/Bar.qml
  grep -q 'objectName: "recording"' $q/BarContent.qml
  grep -q 'pkill -INT -x wf-recorder' $d/reaper-shot
  grep -q "'reaper-shot'" $d/PKGBUILD; grep -q 'install -Dm755 reaper-shot' $d/PKGBUILD
  grep -q "'wf-recorder: " $d/PKGBUILD
  grep -q '"wf-recorder"' profile/airootfs/usr/local/share/reaper-os/install/plan.py
  for f in Capture CapturePanel Markup; do grep -q "'quickshell/$f.qml'" $d/PKGBUILD; grep -q " $f.qml" $d/PKGBUILD; done
  for i in region window screen rec mk-pen mk-box mk-arrow mk-veil mk-text mk-crop dropper; do test -f $d/bar/$i.png; grep -q " $i" <<<"$(grep -x '_bar=(.*)' $d/PKGBUILD)"; done
  for w in shutter record; do test -f $d/sound/$w.wav; grep -q " $w" <<<"$(grep -A1 '^_sounds=(' $d/PKGBUILD)"; done
  grep -q '"Super Shift R", "record or stop"' $q/KeysPanel.qml
  grep -q '"Super Shift M", "mark up a screenshot"' $q/KeysPanel.qml
  grep -q 'function edit(file: string)' $q/Capture.qml; grep -q 'Markup {' $q/Capture.qml
  grep -q -- '-A edit="Mark up"' $d/reaper-shot; grep -q 'ipc call capture edit' $d/reaper-shot
  grep -q 'hl.bind(key("SHIFT + C"), hl.dsp.global("reaper:colour"))' $d/hyprland.lua
  grep -q 'name: "colour"' $q/Capture.qml; grep -q 'command: \["reaper-shot", "colour"\]' $q/Capture.qml
  grep -q '"Super Shift C", "pick a colour off the screen"' $q/KeysPanel.qml
  grep -q 'grim -s 1 -g "$geo" -t ppm -' $d/reaper-shot ) \
  && ok "screenshots and recording: Print, Shift+Print, Super+Shift+S panel, Super+Shift+R, bar dot, mark up, colour picker, packaged" || bad "capture wiring"
# The colour picker reads the pixel, copies its hex and makes a swatch, with
# stand-ins for slurp, grim, wl-copy and notify-send.
( set -e; d=packages/reaper-os-desktop; t=$(mktemp -d); mkdir "$t/bin"
  printf '#!/bin/sh\necho "10,20 1x1"\n' >"$t/bin/slurp"
  printf '#!/bin/sh\nprintf "P6\\n1 1\\n255\\n\\307\\130\\056"\n' >"$t/bin/grim"
  printf '#!/bin/sh\ncat >"%s/copied"\n' "$t" >"$t/bin/wl-copy"
  printf '#!/bin/sh\nexit 0\n' >"$t/bin/notify-send"
  chmod +x "$t"/bin/*
  [[ $(XDG_RUNTIME_DIR=$t PATH=$t/bin:$PATH sh $d/reaper-shot colour) == "#c7582e" ]]
  [[ $(cat "$t/copied") == "#c7582e" ]]
  [[ $(head -c 13 "$t/reaper-colour.ppm" | tr '\n' ' ') == "P6 24 24 255 " ]]
  [[ $(stat -c %s "$t/reaper-colour.ppm") == $((13 + 24 * 24 * 3)) ]]
  printf '#!/bin/sh\nexit 1\n' >"$t/bin/slurp"
  ! XDG_RUNTIME_DIR=$t PATH=$t/bin:$PATH sh $d/reaper-shot colour >/dev/null 2>&1
  rm -rf "$t" ) && ok "colour picker: the pixel's hex copied, a swatch made, Esc picks nothing" || bad "colour picker"
# Copy text: the words in a region, read by tesseract, copied; a missing
# tesseract and an empty region each say so. Stand-ins again.
( set -e; d=packages/reaper-os-desktop; q=$d/quickshell; t=$(mktemp -d); mkdir "$t/bin"
  grep -q 'hl.bind(key("SHIFT + T"), hl.dsp.global("reaper:text"))' $d/hyprland.lua
  [[ $(grep -c 'key("SHIFT + T")' $d/hyprland.lua) == 1 ]]
  grep -q 'name: "text"' $q/Capture.qml; grep -q 'command: \["reaper-shot", "text"\]' $q/Capture.qml
  grep -q '"Super Shift T", "copy text from the screen"' $q/KeysPanel.qml
  grep -q "'tesseract: " $d/PKGBUILD
  grep -q '"tesseract", "tesseract-data-eng"' profile/airootfs/usr/local/share/reaper-os/install/plan.py
  grep -q 'text: \["capture", "text"\]' $q/Launcher.qml; grep -q 'colour: \["capture", "colour"\]' $q/Launcher.qml
  grep -q 'notes: \["notes", "toggle"\]' $q/Launcher.qml
  printf '#!/bin/sh\necho "10,20 300x40"\n' >"$t/bin/slurp"
  printf '#!/bin/sh\nprintf png\n' >"$t/bin/grim"
  printf '#!/bin/sh\ncat >"%s/copied"\n' "$t" >"$t/bin/wl-copy"
  printf '#!/bin/sh\nexit 0\n' >"$t/bin/notify-send"
  chmod +x "$t"/bin/*
  set +e; PATH=$t/bin:/usr/bin:/bin sh $d/reaper-shot text >/dev/null 2>&1; c=$?; set -e; [[ $c == 3 ]]
  cat >"$t/bin/tesseract" <<EOF
#!/bin/sh
if [ "\$1" = --list-langs ]; then printf 'List of available languages (3):\ndeu\neng\nosd\n'; exit 0; fi
echo "\$*" >"$t/args"; cat >/dev/null
printf '  \nThe reaper waits   \n\n\n\nby the old gate\n\n'
EOF
  chmod +x "$t/bin/tesseract"
  [[ $(PATH=$t/bin:$PATH sh $d/reaper-shot text) == $'The reaper waits\n\nby the old gate' ]]
  [[ $(cat "$t/copied") == $'The reaper waits\n\nby the old gate' ]]
  grep -q -- '-l eng+deu' "$t/args"
  printf '#!/bin/sh\n[ "$1" = --list-langs ] && exit 0; cat >/dev/null; printf "\\n  \\n"\n' >"$t/bin/tesseract"
  set +e; PATH=$t/bin:$PATH sh $d/reaper-shot text >/dev/null 2>&1; c=$?; set -e; [[ $c == 4 ]]
  rm -rf "$t" ) && ok "copy text: Super+Shift+T reads a region's words and copies them; no tesseract or no words says so" || bad "copy text"
# Scan a code: a QR code or barcode in a region, read by zbar; a link opens,
# a Wi-Fi code joins without its password reaching the clipboard.
if ( d=packages/reaper-os-desktop q=packages/reaper-os-desktop/quickshell; bash tests/test-scancode.sh >/dev/null 2>&1 \
  && [[ $(grep -c 'key("SHIFT + B")' $d/hyprland.lua) == 1 ]] && grep -q 'hl.bind(key("SHIFT + B"), hl.dsp.global("reaper:code"))' $d/hyprland.lua \
  && grep -q 'name: "code"; description' $q/Capture.qml && grep -q 'command: \["reaper-shot", "code"\]' $q/Capture.qml \
  && grep -q 'function code(): void { root.take("code") }' $q/Capture.qml && grep -q '"Super Shift B", "read a QR code or barcode"' $q/KeysPanel.qml \
  && grep -q 'code: \["capture", "code"\]' $q/Launcher.qml && grep -q "'zbar: " $d/PKGBUILD \
  && grep -q '"tesseract-data-eng", "zbar"' profile/airootfs/usr/local/share/reaper-os/install/plan.py ); then
    ok "scan a code: Super+Shift+B reads a QR code or barcode; links open, Wi-Fi joins, text is copied"
else bad "scan a code"; fi
# The window overview on Super+Tab: still pictures only while it's open.
( set -e
  d=packages/reaper-os-desktop q=packages/reaper-os-desktop/quickshell
  grep -q 'key("Tab"), hl.dsp.global("reaper:overview")' $d/hyprland.lua
  grep -q 'name: "overview"' $q/Overview.qml
  grep -q 'live: false' $q/Overview.qml
  grep -q 'active: root.open || root.reveal > 0' $q/Overview.qml
  grep -q 'Overview {' $q/shell.qml
  for f in Overview OverviewPanel; do grep -q "'quickshell/$f.qml'" $d/PKGBUILD; grep -q " $f.qml" $d/PKGBUILD; done
  grep -q '"Super Tab", "every open window"' $q/KeysPanel.qml
  grep -q 'hl.bind("ALT + SHIFT + Tab", function()' $d/hyprland.lua && grep -q '"Alt Shift Tab", "the one before"' $q/KeysPanel.qml ) \
  && ok "window overview: Super+Tab, still pictures only while open, packaged, on the key sheet; Alt+Shift+Tab goes back" || bad "overview wiring"
# Power mode (power-profiles-daemon) and the microphone in quick settings.
( set -e
  d=packages/reaper-os-desktop q=packages/reaper-os-desktop/quickshell
  grep -q "'power-profiles-daemon'" $d/PKGBUILD
  grep -q '"power-profiles-daemon"' profile/airootfs/usr/local/share/reaper-os/install/user_configuration.json
  test -L profile/airootfs/etc/systemd/system/multi-user.target.wants/power-profiles-daemon.service
  grep -q 'onPowerClicked: root.cyclePower()' $q/QuickSettings.qml
  grep -q 'Pipewire.defaultAudioSource' $q/QuickSettings.qml
  for i in flame mic; do test -f $d/bar/$i.png; grep -q " $i" <<<"$(grep -x '_bar=(.*)' $d/PKGBUILD)"; done ) \
  && ok "quick settings: power mode and microphone tiles, the daemon on live and installed" || bad "power and microphone wiring"
# The Reaper OS package repo: tested builds put their packages up, reaper-update
# uses them when it can, and installs add the repo once it answers.
( set -e
  grep -q 'cp -L repo/\*.pkg.tar.zst repo/reaperos.db repo/reaperos.files out/repo/' .github/ci-build.sh
  grep -q "if: steps.install.outcome == 'success'" .github/workflows/build.yml
  grep -q 'gh release upload repo out/repo/\* --clobber' .github/workflows/build.yml
  grep -q '^PKG_URL=https://github.com/Lunatic5202/reaper-os/releases/download/repo$' packages/reaper-os-desktop/update.conf
  grep -q 'sudo pacman --config "$work/pacman.conf" -Syu' packages/reaper-os-desktop/reaper-update
  grep -q 'releases/download/repo/reaperos.db' profile/airootfs/usr/local/share/reaper-os/install/user_configuration.json ) \
  && ok "package repo: tested packages put up, used by updates, added on install when it answers" || bad "package repo wiring"
# The tray: apps that sit in it show on the bar and answer all three buttons.
( set -e
  q=packages/reaper-os-desktop/quickshell
  grep -q 'objectName: "tray"' $q/BarContent.qml
  grep -q 'SystemTray.items.values' $q/Bar.qml
  grep -q 'item.display(win, x, y)' $q/Bar.qml
  grep -q 'item.secondaryActivate()' $q/Bar.qml ) \
  && ok "tray: apps on the bar, left activates, middle second action, right menu" || bad "tray wiring"
# Every shell file imports the module each Quickshell type it uses comes from;
# one missing import keeps the whole desktop shell from starting.
missing=$(cd packages/reaper-os-desktop/quickshell && for f in *.qml; do
  for pair in IpcHandler:Quickshell.Io Process:Quickshell.Io FileView:Quickshell.Io \
      StdioCollector:Quickshell.Io SplitParser:Quickshell.Io GlobalShortcut:Quickshell.Hyprland \
      SystemTray:Quickshell.Services.SystemTray Pipewire:Quickshell.Services.Pipewire PowerProfiles:Quickshell.Services.UPower \
      'Hyprland\.:Quickshell.Hyprland' WlrLayershell:Quickshell.Wayland ScreencopyView:Quickshell.Wayland \
      PanelWindow:Quickshell LazyLoader:Quickshell Singleton:Quickshell Scope:Quickshell; do
    t=${pair%%:*} m=${pair#*:}
    if grep -qE "(^|[^A-Za-z.])$t" "$f" && ! grep -qxE "import $m" "$f"; then echo "$f needs $m"; fi
  done; done)
[[ -z $missing ]] && ok "shell files import what they use" || bad "missing imports: $missing"
# Night light (hyprsunset, off / at night / on, kept across restarts) and
# keep awake (an idle inhibitor, off again each login), both quick settings tiles.
( set -e
  d=packages/reaper-os-desktop q=packages/reaper-os-desktop/quickshell
  grep -q 'command: \["hyprsunset", "-t"' $q/NightLight.qml
  grep -q 'running: nl.active' $q/NightLight.qml
  grep -q 'setting === "night" && !Mode.day' $q/NightLight.qml
  grep -q '"/nightlight"' $q/NightLight.qml
  grep -q 'systemd-inhibit' $q/Awake.qml
  ! grep -q 'FileView' $q/Awake.qml
  grep -q 'onNightLightClicked: NightLight.cycle()' $q/QuickSettings.qml
  grep -q 'onAwakeToggled: Awake.toggle()' $q/QuickSettings.qml
  grep -q 'NightLight.active' $q/shell.qml
  ! grep -q 'ignore_systemd_inhibit *= *true' $d/hypridle.conf
  grep -q "'hyprsunset'" $d/PKGBUILD
  for f in NightLight Awake; do grep -q "'quickshell/$f.qml'" $d/PKGBUILD; grep -q " $f.qml" $d/PKGBUILD; done
  for i in lantern eye; do test -f $d/bar/$i.png; done ) \
  && ok "night light and keep awake: quick settings tiles, hyprsunset only while on, packaged" || bad "night light or keep awake"

inst=profile/airootfs/usr/local/bin/reaper-install
d=packages/reaper-os-desktop
[[ -x install-rice.sh ]] && grep -q -- '--remove' install-rice.sh && grep -q 'rice-installed' install-rice.sh \
  && ok "install-rice.sh: runnable, records what it did, can undo it" || bad "install-rice.sh"
grep -q '^whole()' "$inst" && grep -q '^rice()' "$inst" && grep -q 'The whole OS' "$inst" && grep -q 'Just the rice' "$inst" \
  && ok "live installer offers the whole OS or just the rice" || bad "live installer menu"
[[ -s profile/airootfs/usr/local/share/reaper-os/install/banner.ans ]] && ok "installer banner drawn" || bad "installer banner missing"
grep -q 'usr/share/wayland-sessions/reaper-os.desktop' "$d/PKGBUILD" && grep -q '^Exec=reaper-session' "$d/reaper-os.desktop" \
  && ok "Reaper OS shows up as its own login session" || bad "wayland session entry"
grep -q "optdepends=.*deathreaper\|^ *'deathreaper:" "$d/PKGBUILD" && ! grep -qE "^depends=\([^)]*\bdeathreaper\b" "$d/PKGBUILD" \
  && ok "companion is optional for the rice" || bad "deathreaper still a hard dependency"
grep -q 'config/reaper-os/hyprland.lua' "$d/reaper-session" && ! grep -q 'config/hypr/' "$d/reaper-session" \
  && grep -q 'exec start-hyprland --no-nixgl -- --config "$config"' "$d/reaper-session" \
  && ok "rice leaves your own Hyprland config alone" || bad "reaper-session reads ~/.config/hypr"
if bash tests/test-installers.sh >/dev/null 2>&1; then ok "installers walk through every path (stubbed)"; else bad "installer walk-through"; fi

# Undo for updates: snapshots before pacman upgrades, a boot entry each, keep.
if bash tests/test-snapshot.sh >/dev/null 2>&1; then ok "reaper-snapshot saves, prunes to three, writes boot entries and keeps one (stubbed)"; else bad "reaper-snapshot test"; fi
grep -q 'install -Dm644 initcpio-hook "$pkgdir/usr/lib/initcpio/hooks/reaper-snapshot"' "$d/PKGBUILD" \
  && grep -q 'usr/share/libalpm/hooks/05-reaper-snapshot.hook' "$d/PKGBUILD" \
  && grep -q '^Exec = /usr/bin/reaper-snapshot pacman$' "$d/snapshot/reaper-snapshot.hook" \
  && grep -q '^When = PreTransaction$' "$d/snapshot/reaper-snapshot.hook" \
  && grep -q 'add_module overlay' "$d/snapshot/initcpio-install" \
  && grep -qF 'hl.exec_cmd("reaper-snapshot-prompt")' "$d/hyprland.lua" \
  && grep -q 'HOOKS+=(reaper-snapshot)' profile/airootfs/usr/local/share/reaper-os/install/plan.py \
  && grep -q 'reaper-snaptest' profile/airootfs/usr/local/bin/reaper-selftest \
  && ok "snapshots: pacman hook, initramfs hook, installer turns it on, the prompt starts, CI boots one" || bad "snapshot wiring"

# Settings without a terminal: reaper-settings, the window's wiring, the keyboard from install.
if bash tests/test-settings.sh >/dev/null 2>&1; then ok "reaper-settings reads Wi-Fi and Bluetooth, joins with a piped password, saves screens and keyboard (stubbed)"; else bad "reaper-settings test"; fi
grep -q 'install -Dm755 reaper-settings "$pkgdir/usr/bin/reaper-settings"' "$d/PKGBUILD" \
  && grep -q 'SettingsWindow.qml SettingsPanel.qml' "$d/PKGBUILD" \
  && grep -qF 'hl.bind(key("comma"), hl.dsp.global("reaper:preferences"))' "$d/hyprland.lua" \
  && grep -q 'name: "preferences"' "$d/quickshell/SettingsWindow.qml" \
  && grep -q 'onMoreRequested: page => prefs.show(page)' "$d/quickshell/shell.qml" \
  && grep -q 'root.moreRequested("wifi")' "$d/quickshell/QuickSettings.qml" \
  && ! grep -q 'reaper-terminal", "nmtui"\|reaper-terminal", "bluetoothctl"' "$d/quickshell/QuickSettings.qml" \
  && grep -q 'onWifiRequested' "$d/quickshell/shell.qml" && grep -q 'id: "settings", name: "Settings"' "$d/quickshell/Launcher.qml" \
  && grep -q '\["Super ,", "settings"\]' "$d/quickshell/KeysPanel.qml" \
  && ok "settings window wired: Super+comma, launcher, quick settings, the installer's Wi-Fi" || bad "settings window wiring"
grep -q '/etc/vconsole.conf' "$d/hyprland.lua" && grep -q '/reaper-os/settings.lua' "$d/hyprland.lua" \
  && grep -q 'pcall(chunk)' "$d/hyprland.lua" \
  && ok "desktop keyboard follows the install's layout; saved settings read at login" || bad "hyprland.lua keyboard and settings"

# Updates: reaper-update, the daily look, and the reaper glad at the news.
grep -q 'install -Dm755 reaper-update' "$d/PKGBUILD" && grep -q 'reaper-update-check.timer' "$d/PKGBUILD" \
  && grep -q 'systemctl --user start reaper-update-check.timer' "$d/hyprland.lua" \
  && grep -q 'ExecStart=/usr/bin/reaper-update --notify' "$d/reaper-update-check.service" \
  && grep -q 'Reaper.cheer()' "$d/quickshell/Notifications.qml" && grep -q 'echo "src=$here"' install-rice.sh \
  && ok "updates wired: command, daily look, his reaction, the rice's checkout" || bad "update wiring"
if bash tests/test-update.sh >/dev/null 2>&1; then ok "reaper-update walks through check, notify once, update, Hyprland held until tested (stubbed)"; else bad "reaper-update walk-through"; fi
# The installer's three questions: drivers, uses and language become pacman
# runs inside the new system, one per pack, and the USB carries none of it.
python3 - <<'PY' && ok "installer turns graphics, uses and language into packs" || bad "installer plan"
import json, os, subprocess, sys
P = "profile/airootfs/usr/local/share/reaper-os/install"
def run(**env):
    out = "/tmp/reaper-plan-check.json"
    subprocess.run([sys.executable, "-I", f"{P}/plan.py", f"{P}/user_configuration.json", out],
                   env={**os.environ, **env}, check=True)
    c = json.load(open(out))
    return c, "\n".join(c["custom_commands"])
c, cmds = run(GPU="nvidia", INTEL="1", USES="everyday gaming accessibility", LOC="hi_IN", UI="1")
assert not {"vulkan-intel", "vulkan-radeon"} & set(c["packages"])
assert "nvidia-open-dkms" in cmds and "linux-zen-headers" in cmds and "vulkan-intel" in cmds and "kms" in cmds
assert "multilib" in cmds and "steam" in cmds and "lib32-nvidia-utils" in cmds
assert cmds.index("multilib") < cmds.index("steam")
assert "firefox" in cmds and "orca" in cmds and "/etc/reaper-os/screen-reader" in cmds
assert "fcitx5-m17n" in cmds and "hi_IN" in cmds and "/etc/locale.conf" in cmds
assert all("|| echo 'Reaper OS:" in x for x in c["custom_commands"] if x.startswith("pacman -S "))
c, cmds = run(GPU="", AMD="1", USES="", LOC="ja_JP", UI="0")
assert "vulkan-radeon" in cmds and "nvidia" not in cmds and "steam" not in cmds
assert "fcitx5-mozc" in cmds and "noto-fonts-cjk" in cmds and "/etc/locale.conf" not in cmds
c, cmds = run(GPU="evil; rm -rf /", USES="x", LOC="xx_YY; reboot")
assert "evil" not in cmds and "reboot" not in cmds and "vulkan-swrast" in cmds
PY
# The installer window's answers: a whole disk as Btrfs with subvolumes for
# snapshots, its account and place, and nothing odd let through.
python3 - <<'PY' && ok "installer window's answers become a whole-disk Btrfs plan" || bad "installer window plan"
import json, os, subprocess, sys
P = "profile/airootfs/usr/local/share/reaper-os/install"
def run(**a):
    base = {"gpu": "", "amd": True, "intel": False, "uses": ["coding"], "loc": "en_US", "ui": False,
            "disk": "/dev/null", "mib": 30720, "hostname": "grave", "timezone": "UTC", "keymap": "us",
            "username": "lunatic"}
    base.update(a)
    json.dump(base, open("/tmp/reaper-answers-check.json", "w"))
    out = "/tmp/reaper-plan-check2.json"
    r = subprocess.run([sys.executable, f"{P}/plan.py", f"{P}/user_configuration.json", out],
                       env={**os.environ, "REAPER_ANSWERS": "/tmp/reaper-answers-check.json"},
                       capture_output=True, text=True)
    return r.returncode, (json.load(open(out)) if r.returncode == 0 else r.stderr)
rc, c = run(timezone="Europe/Berlin" if os.path.exists("/usr/share/zoneinfo/Europe/Berlin") else "UTC", keymap="de-latin1")
assert rc == 0, c
assert c["hostname"] == "grave" and c["locale_config"]["kb_layout"] == "de-latin1"
mods = c["disk_config"]["device_modifications"][0]
assert mods["device"] == "/dev/null" and mods["wipe"] is True
esp, root = mods["partitions"]
assert esp["flags"] == ["boot", "esp"] and esp["mountpoint"] == "/boot" and esp["size"]["value"] == 1024
assert root["fs_type"] == "btrfs" and root["mountpoint"] is None and "compress=zstd" in root["mount_options"]
assert {v["name"]: v["mountpoint"] for v in root["btrfs"]} == {"@": "/", "@home": "/home", "@log": "/var/log",
    "@pkg": "/var/cache/pacman/pkg", "@snapshots": "/.snapshots"}
assert root["start"]["value"] + root["size"]["value"] <= 30720
assert "vulkan-radeon" in "\n".join(c["custom_commands"]) and "neovim" in "\n".join(c["custom_commands"])
rc, c = run(timezone="../../etc/shadow", keymap="us; reboot")
assert rc == 0 and c["timezone"] == "UTC" and c["locale_config"]["kb_layout"] == "us", c
for bad in ({"username": "Root Man"}, {"username": ""}, {"hostname": "a b"}, {"disk": "/etc/passwd"}, {"mib": 9000}):
    rc, _ = run(**bad)
    assert rc != 0, bad
PY
# The window's progress comes from archinstall's own words.
printf '%s\n' "Wiping partitions and metadata: /dev/vda" "Installing packages: ['base', 'linux']" \
    "Adding bootloader Systemd-boot to /dev/vda1" "Creating user lunatic" \
    "Installing packages: ['deathreaper', 'reaper-os-desktop']" 'Executing custom command "a" ...' \
    'Executing custom command "b" ...' "Updating /mnt/etc/fstab" \
  | python3 profile/airootfs/usr/local/share/reaper-os/install/progress.py 5 | grep '^@@' | tr '\n' ' ' \
  | grep -qx '@@ phase 0 @@ phase 1 @@ phase 2 @@ phase 3 @@ phase 4 @@ phase 5 @@ picks 1 5 @@ picks 2 5 @@ phase 6 ' \
  && ok "install stages read from archinstall's output" || bad "install progress stages"
i=profile/airootfs/usr/local/bin/reaper-install
q=packages/reaper-os-desktop/quickshell
grep -q 'openssl passwd -6 -stdin' $i && grep -q 'IFS= read -r pw' $i \
  && grep -q '"guided", "-"' $q/Installer.qml && grep -q 'password + "\\n" + JSON.stringify(answers)' $q/Installer.qml \
  && grep -q 'id: installer' $q/shell.qml && grep -q 'onInstallRequested: installer.show()' $q/shell.qml \
  && grep -q 'ipc call installer open' profile/airootfs/usr/local/share/reaper-os/live/hyprland.lua \
  && grep -q "'quickshell/InstallerPanel.qml'" packages/reaper-os-desktop/PKGBUILD && grep -q 'Installer.qml InstallerPanel.qml' packages/reaper-os-desktop/PKGBUILD \
  && grep -q 'reaper-install guided' profile/airootfs/usr/local/bin/reaper-selftest \
  && grep -q 'sendkey meta_l-i' .github/boot-test.sh \
  && ok "installer window wired: Super+I, launcher, password over a pipe, tested by the VM install" || bad "installer window wiring"
grep -q 'write_plan' profile/airootfs/usr/local/bin/reaper-install \
  && grep -q 'archinstall --config "$plan"' profile/airootfs/usr/local/bin/reaper-install \
  && grep -q 'lspci -nn' profile/airootfs/usr/local/bin/reaper-install \
  && ok "reaper-install asks before archinstall" || bad "reaper-install questions"
# NVIDIA, AMD and Intel firmware and the console screen reader stay on the USB.
for p in linux-firmware-nvidia linux-firmware-amdgpu linux-firmware-intel brltty espeakup pciutils; do
    grep -qx "$p" profile/packages.x86_64 || bad "live medium lacks $p"
done
[[ -f profile/efiboot/loader/entries/02-archiso-speech-linux.conf ]] \
  && grep -q 'LABEL archspeech' profile/syslinux/archiso_sys-linux.cfg \
  && grep -q 'ConditionKernelCommandLine=!accessibility=on' profile/airootfs/etc/systemd/system/greetd.service.d/reaper-live.conf \
  && [[ -L profile/airootfs/etc/systemd/system/multi-user.target.wants/livecd-talk.service ]] \
  && ok "speech boot entry stays on the console with the screen reader" || bad "speech boot entry"
grep -q 'hl.exec_cmd("reaper-assist")' "$d/hyprland.lua" && grep -q "'reaper-assist'" "$d/PKGBUILD" \
  && grep -q 'fcitx5' "$d/reaper-session" \
  && ok "session starts typing helpers and the screen reader when installed" || bad "reaper-assist wiring"

# The USB leaves docs, headers and translations out; the installer puts them back.
grep -q '^NoExtract *= usr/include/\*' profile/pacman.conf && grep -q '^NoExtract *= usr/share/locale/\*' profile/pacman.conf \
    && grep -qF "sed -i '/^NoExtract/d' \"\$conf\"" profile/airootfs/usr/local/bin/reaper-install \
    && ok "live medium trimmed, installed system not" || bad "NoExtract trim or its undo in reaper-install"
grep -q "'foot'" packages/reaper-os-desktop/PKGBUILD && ! grep -q "'kitty' 'grim'" packages/reaper-os-desktop/PKGBUILD \
    && grep -qF "reaper-terminal --title" profile/airootfs/usr/local/share/reaper-os/live/hyprland.lua \
    && grep -q '^\[colors-dark\]' packages/reaper-os-desktop/foot/reaper-os.ini \
    && ok "foot is the terminal" || bad "terminal still needs kitty"

# locale.gen lines end in spaces; the language step must still switch Hindi on.
printf '#en_US.UTF-8 UTF-8  \n#hi_IN UTF-8  \n' > /tmp/rs-locale.gen
GPU= USES= LOC=hi_IN UI=0 python3 profile/airootfs/usr/local/share/reaper-os/install/plan.py \
    profile/airootfs/usr/local/share/reaper-os/install/user_configuration.json /tmp/rs-plan.json
python3 -c "import json,sys;print([c for c in json.load(open('/tmp/rs-plan.json'))['custom_commands'] if 'locale.gen' in c][0].split(' && ')[0])" \
    | sed 's#/etc/locale.gen#/tmp/rs-locale.gen#' | bash
grep -q '^hi_IN UTF-8$' /tmp/rs-locale.gen && ok "language step turns the locale on" || bad "language step leaves the locale off"

grep -q '"systemctl set-default graphical.target"' profile/airootfs/usr/local/share/reaper-os/install/user_configuration.json \
    && ok "installed system boots to the login screen, not a console" || bad "installed system would stop at a console"

# GitHub's unattended install test: only with reaper.selftest=1, and plan.py takes its disk layout.
a=profile/airootfs
grep -q '^ConditionKernelCommandLine=reaper.selftest=1$' $a/etc/systemd/system/reaper-selftest.service \
    && [[ -L $a/etc/systemd/system/multi-user.target.wants/reaper-selftest.service ]] \
    && grep -q 'reaper-selftest' profile/profiledef.sh && bash -n $a/usr/local/bin/reaper-selftest \
    && echo '{"disk_config":{"config_type":"default_layout"}}' > /tmp/rs-extra.json \
    && REAPER_INSTALL_EXTRA=/tmp/rs-extra.json python3 $a/usr/local/share/reaper-os/install/plan.py \
        $a/usr/local/share/reaper-os/install/user_configuration.json /tmp/rs-plan.json \
    && grep -q default_layout /tmp/rs-plan.json \
    && ok "install test only runs when GitHub asks" || bad "install test wiring"

# A shell file named like a QtQuick or Quickshell type is hidden by the import,
# and then the whole shell fails to load.
taken="$(for f in packages/reaper-os-desktop/quickshell/*.qml; do n="$(basename "$f" .qml)"; grep -qx "$n" tests/qml-taken-names.txt && echo "$n"; done || true)"
[[ -z $taken ]] && ok "no shell file shares a name with a Qt or Quickshell type" || bad "shell files named like Qt or Quickshell types: $taken"

# Quick settings tell the truth on a computer without Wi-Fi or a backlight,
# and the launcher hides the terminal's client and server entries.
q=packages/reaper-os-desktop/quickshell
grep -q 'grep -cx wifi' $q/QuickSettings.qml && grep -q '!q.wifiPresent ? "none"' $q/QuickPanel.qml \
  && grep -q '"brightnessctl", "-m", "-c", "backlight"' $q/QuickSettings.qml && grep -q 'brightnessctl -q -c backlight set' packages/reaper-os-desktop/reaper-brightness \
  && grep -q 'foot-?(client|server)' $q/Launcher.qml \
  && ok "quick settings: no Wi-Fi card reads none, brightness only from a backlight; launcher hides terminal helpers" \
  || bad "quick settings Wi-Fi or backlight check, or launcher filter"

# Stepped pixel corners: every panel draws its frame with PixelFrame.
q=packages/reaper-os-desktop/quickshell
missing="$(for f in QuickPanel LauncherPanel KeysPanel OsdPanel NotificationCard InstallerPanel SettingsPanel WelcomePanel; do grep -q 'PixelFrame {' $q/$f.qml || echo $f; done || true)"
[[ -z $missing ]] && ! grep -h 'border.width' $q/{InstallerPanel,SettingsPanel,WelcomePanel,KeysPanel}.qml | grep -qv 'c.box' \
  && grep -q "'quickshell/PixelFrame.qml'" packages/reaper-os-desktop/PKGBUILD \
  && ok "panels, tiles and buttons use stepped pixel corners" || bad "stepped corners missing: $missing"

# The welcome and the key sheet.
grep -q 'Welcome { id: welcome; ready: root.slashDone }' "$d/quickshell/shell.qml" && grep -q 'KeySheet { id: keys' "$d/quickshell/shell.qml" \
  && grep -qF 'hl.bind(key("slash"), hl.dsp.global("reaper:keys"))' "$d/hyprland.lua" \
  && ok "first-boot welcome and Super+/ key sheet wired" || bad "welcome or key sheet wiring"
python3 - "$d" <<'PY' && ok "key sheet matches hyprland.lua" || bad "key sheet lists a key hyprland.lua doesn't bind"
import re, sys
d = sys.argv[1]
binds = set()
src = open(f"{d}/hyprland.lua").read()
def add(spec):
    *mods, key = [p.strip().upper() for p in spec.split("+")]
    binds.add((frozenset(mods), key))
for m in re.finditer(r'hl\.bind\(key\("([^"]+)"\)', src):
    add("SUPER + " + m.group(1))
for m in re.finditer(r'hl\.bind\("([^"]+)"', src):
    add(m.group(1))
# The loops: arrows and workspaces 1-5.
if 'for _, d in ipairs({ "left", "right", "up", "down" })' in src:
    for k in ("left", "right", "up", "down"):
        add("SUPER + " + k)
        if 'hl.bind(key("SHIFT + " .. d), hl.dsp.window.move({ direction = d }))' in src: add("SUPER + SHIFT + " + k)
# Super+Ctrl and an arrow resizes, by the table of the four arrows.
if re.search(r'local grow = \{ left = .*right = .*up = .*down = ', src) and \
        'hl.bind(key("CTRL + " .. d), hl.dsp.window.resize({ x = by[1], y = by[2], relative = true }), { repeating = true })' in src:
    for k in ("left", "right", "up", "down"): add("SUPER + CTRL + " + k)
if "for i = 1, 5 do" in src:
    for i in range(1, 6): add(f"SUPER + {i}"); add(f"SUPER + SHIFT + {i}")
names = {"SPACE": "SPACE", "ENTER": "RETURN", "ESC": "ESCAPE", "/": "SLASH", "ARROWS": "LEFT",
         "DRAG": "MOUSE:272", "RIGHT-DRAG": "MOUSE:273", "1-5": "1", "PRINT": "PRINT", ",": "COMMA", ".": "PERIOD", "TAB": "TAB",
         "`": "GRAVE", "WHEEL": "MOUSE_DOWN", "=": "EQUAL", "-": "MINUS"}
caps = re.findall(r'\["([^"]+)", "', open(f"{d}/quickshell/KeysPanel.qml").read())
assert caps
# Swipes and pinches: "3 fingers side" or "4 fingers pinch" stand for
# hl.gesture lines, sideways as one line or a left and a right, a pinch as
# both ways.
for cap in caps:
    m = re.fullmatch(r"(\d) fingers (side|up|down|pinch)", cap)
    if m:
        has = lambda w: re.search(r'hl\.gesture\(\{ fingers = %s, direction = "%s"' % (m.group(1), w), src)
        if m.group(2) == "side": assert has("horizontal") or (has("left") and has("right")), cap
        elif m.group(2) == "pinch": assert has("pinchin") and has("pinchout"), cap
        else: assert has(m.group(2)), cap
        continue
    *mods, key = cap.upper().split()
    key = names.get(key, key)
    assert (frozenset(mods), key) in binds, cap
PY
# Sounds: every one the shell plays is made and packaged, and they stay small.
python3 - "$d" <<'PY' && ok "every sound the shell plays exists, small and 22 kHz mono" || bad "sounds"
import re, sys, wave, glob, os, subprocess
d = sys.argv[1]
used = set()
for f in glob.glob(f"{d}/quickshell/*.qml"):
    used |= set(re.findall(r'Sound\.play\("(\w+)"', open(f).read()))
for f in glob.glob(f"{d}/quickshell/*.qml"):
    for a, b in re.findall(r'Sound\.play\([^"]*"(\w+)"\s*:\s*"(\w+)"', open(f).read()):
        used |= {a, b}
used |= {"ambience-day", "ambience-night"}
listed = set(subprocess.run(["bash", "-c", f"cd {d} && source PKGBUILD && echo ${{_sounds[@]}}"],
                            capture_output=True, text=True).stdout.split())
assert used <= listed, used - listed
for n in listed:
    w = wave.open(f"{d}/sound/{n}.wav")
    assert (w.getnchannels(), w.getsampwidth(), w.getframerate()) == (1, 2, 22050), n
    assert os.path.getsize(f"{d}/sound/{n}.wav") < 1_000_000, n
PY
q=packages/reaper-os-desktop/quickshell
for f in shell.qml Wallpaper.qml Scene.qml Notifications.qml NotificationCard.qml Slash.qml SlashEffect.qml \
         Bar.qml BarContent.qml Launcher.qml LauncherPanel.qml Mode.qml Motion.qml DayNight.qml DitherEffect.qml dither.frag dither.frag.qsb \
         SessionMenu.qml SessionPanel.qml Osd.qml OsdPanel.qml Quiet.qml Reaper.qml QuickPanel.qml QuickSettings.qml SceneFiles.qml PixelText.qml LockView.qml LockScreen.qml slash.frag slash.frag.qsb cover.png noise.png; do
    [[ -s $q/$f ]] || bad "desktop layer file missing: $f"
done
grep -qF 'hl.exec_cmd("reaper-desktop")' packages/reaper-os-desktop/hyprland.lua \
    && grep -q 'swaybg' packages/reaper-os-desktop/reaper-desktop \
    && ok "parallax wallpaper started, with a still fallback" || bad "living wallpaper"
grep -q 'Notifications {}' $q/shell.qml && ok "notification server in the desktop shell" || bad "notifications not wired"
grep -q '^        Bar {$' $q/shell.qml && grep -q 'id: launcher$' $q/shell.qml \
    && grep -q 'onLauncherRequested: launcher.toggle()' $q/shell.qml \
    && ok "top bar on every screen, launcher wired to it" || bad "bar or launcher not wired"
grep -q 'showReaper: Look.screenReaper(win.screenName)' $q/Wallpaper.qml && grep -q 'showReaper: dn.showReaper' $q/DayNight.qml \
    && grep -q 'anim !== null && scene.showReaper' $q/Scene.qml && grep -q '"screen " + n + " reaper off"' $q/Look.qml \
    && grep -q '(bar|reaper|time|season)' $q/Look.qml && grep -q 'screen-reaper-toggle' $q/SettingsPanel.qml art/test-settings.py \
    && ok "two screens: the reaper can keep off one, saved per screen" || bad "per-screen reaper switch"
grep -qF 'hl.bind(key("SPACE"), hl.dsp.global("reaper:launcher"))' packages/reaper-os-desktop/hyprland.lua \
    && grep -q 'appid: "reaper"' $q/Launcher.qml && grep -q 'name: "launcher"' $q/Launcher.qml \
    && ok "Super+Space opens the launcher" || bad "launcher shortcut"
grep -qF 'hl.bind(key("Escape"), hl.dsp.global("reaper:session"))' packages/reaper-os-desktop/hyprland.lua \
    && grep -q 'name: "session"' $q/SessionMenu.qml && grep -q 'SessionMenu { id: session' $q/shell.qml \
    && ok "Super+Escape opens the power menu" || bad "power menu shortcut"
grep -q 'else if (id === "sleep") Quickshell.execDetached(\["reaper-idle", "suspend"\])' $q/SessionMenu.qml \
    && grep -q 'else if (id === "hibernate") Quickshell.execDetached(\["systemctl", "hibernate"\])' $q/SessionMenu.qml \
    && grep -q 'for w in CanSuspend CanHibernate; do busctl call org.freedesktop.login1' $q/SessionMenu.qml && grep -q 'l.indexOf("kernel-updated") < 0' $q/SessionMenu.qml \
    && grep -q 'canHibernate: root.canHibernate' $q/SessionMenu.qml && grep -q 'before_sleep_cmd = loginctl lock-session' packages/reaper-os-desktop/hypridle.conf \
    && grep -q '"sleep", "suspend", "hibernate"' $q/Launcher.qml \
    && ok "power menu: sleep, and hibernate where it can, both behind the lock" || bad "power menu sleep"
( d=packages/reaper-os-desktop; I=profile/airootfs/usr/local/share/reaper-os/install
  bash tests/test-hibernate.sh >/dev/null 2>&1 && grep -q "'reaper-hibernate'" $d/PKGBUILD && grep -q 'install -Dm755 reaper-hibernate' $d/PKGBUILD \
  && grep -q 'reaper-hibernate setup --later' $I/plan.py && grep -q 'systemctl suspend-then-hibernate 2>/dev/null || systemctl suspend' $d/reaper-idle \
  && grep -q 'SNAPTEST: hibernating' .github/install-test.sh && grep -q 'say "hibernating"' $I/snaptest.sh \
  && grep -q 'qemu-img create -f qcow2 "$work/disk.qcow2" 48G' .github/install-test.sh ) \
    && ok "hibernate: a swap file in @swap, every boot entry resumes, laptops hibernate before the battery runs out" || bad "hibernate"
( d=packages/reaper-os-desktop; I=profile/airootfs/usr/local/share/reaper-os/install
  bash tests/test-appimage.sh >/dev/null 2>&1 && grep -q '^application/vnd.appimage=reaper-appimage.desktop;$' $d/mimeapps.list \
  && grep -q '^MimeType=application/vnd.appimage;application/x-iso9660-appimage;$' $d/reaper-appimage.desktop && grep -q '^Exec=reaper-appimage %f$' $d/reaper-appimage.desktop \
  && grep -q 'usr/share/applications/reaper-appimage.desktop' $d/PKGBUILD && grep -q '^    "fuse2",$' $I/user_configuration.json ) \
    && ok "AppImages: a double-click asks once, then runs; FUSE 2 in every install" || bad "AppImages"
grep -qF 'reaper-brightness up"' packages/reaper-os-desktop/hyprland.lua && grep -q 'ipc call osd "${what:-brightness}"' packages/reaper-os-desktop/reaper-brightness \
    && grep -qF 'hl.bind("XF86KbdBrightnessUp", hl.dsp.exec_cmd("reaper-brightness keys up")' packages/reaper-os-desktop/hyprland.lua \
    && grep -q 'function keylight(percent: int)' $q/Osd.qml && grep -q '"/keys.png"' $q/OsdPanel.qml && grep -q ' keys[ )]' packages/reaper-os-desktop/PKGBUILD \
    && grep -q 'target: "osd"' $q/Osd.qml && grep -q '^    Osd { suppressed: settings.open }$' $q/shell.qml \
    && ok "volume, brightness and keyboard light popup wired" || bad "volume or brightness popup"
grep -q 'DayNight {' $q/Wallpaper.qml && grep -q 'pinnedTime !== "auto" ? pinnedTime : Mode.phase' $q/Wallpaper.qml && grep -q 'pragma Singleton' $q/Mode.qml \
    && grep -q 'hyprlock-day.conf' packages/reaper-os-desktop/reaper-lock \
    && ok "day and night wired into wallpaper and lock" || bad "day and night wiring"
# reaper-mode: the setting cycles auto, day, night, and "now" follows it.
( t=$(mktemp -d); export XDG_STATE_HOME=$t; m=packages/reaper-os-desktop/reaper-mode
  [[ $($m get) == auto ]] && $m toggle && [[ $($m get) == day && $($m) == day ]] \
  && $m toggle && [[ $($m) == night ]] && $m toggle && [[ $($m get) == auto ]] \
  && REAPER_DAY_START=00:00 REAPER_NIGHT_START=00:00 $m | grep -qx night; r=$?; rm -rf "$t"; exit $r ) \
    && ok "reaper-mode switches and follows the clock" || bad "reaper-mode"
# Motion: every shell panel animates through Motion.ms (so REAPER_REDUCED_MOTION=1 stops it),
# stays loaded until it has faded out, and Hyprland leaves the shell's layers to it.
( for f in Launcher SessionMenu Osd; do grep -q 'Motion.ms(' $q/$f.qml && grep -q 'reveal > 0' $q/$f.qml || exit 1; done
  grep -q 'Motion.ms(500)' $q/Wallpaper.qml && grep -q 'Motion.ms(3200)' $q/Wallpaper.qml \
  && grep -q 'Motion.reduced' $q/shell.qml && grep -q 'pragma Singleton' $q/Motion.qml \
  && grep -qF 'hl.animation({ leaf = "layers", enabled = false })' packages/reaper-os-desktop/hyprland.lua \
  && grep -qF 'hl.curve("ash", { type = "bezier", points = { { 0.25, 0.1 }, { 0.25, 1.0 } } })' packages/reaper-os-desktop/hyprland.lua \
  && grep -q '0.25, 0.1, 0.25, 1.0' $q/Motion.qml ) \
    && ok "panels animate in and out, reduced motion and Hyprland agree" || bad "motion wiring"
grep -q '% 5) / 2 - 1' $q/Wallpaper.qml && ok "parallax spread over the 5 workspaces" || bad "parallax workspace range"
for f in candle-lit candle-ember candle-out hem speaker scroll bolt sun moon; do
    [[ -s packages/reaper-os-desktop/bar/$f.png ]] || bad "bar sprite missing: $f"
done
grep -q 'DEATHREAPER_RENDERER="${DEATHREAPER_RENDERER:-pixel}"' packages/reaper-os-desktop/reaper-overlay \
    && ok "companion runs the pixel renderer" || bad "companion renderer"
# Every file the desktop package lists exists.
# Local files sit in subfolders, which makepkg won't take as sources: they're in _files,
# copied flat by prepare(). A source=() entry with a slash would fail makepkg on the spot.
for p in reaper-os-desktop reaper-os-plymouth; do
    ( cd packages/$p && source PKGBUILD && for f in "${source[@]}"; do [[ $f != */* || $f == *://* ]] || exit 1; done ) \
        && ok "$p: no local sources in subfolders" || bad "$p: makepkg can't take a local source in a subfolder"
done
( cd packages/reaper-os-desktop && source PKGBUILD && [[ $(declare -f prepare) == *'_files[@]'* ]] \
    && for f in "${_files[@]}"; do [[ -s ${f#*::} ]] || { echo "missing ${f#*::}"; exit 1; }; done ) \
    && ok "desktop package sources present" || bad "desktop package sources"
( cd packages/reaper-os-plymouth && source PKGBUILD && [[ ${#_files[@]} == 198 ]] \
    && for f in "${_files[@]}"; do [[ -s $f ]] || exit 1; done ) && ok "splash package sources present" || bad "splash package sources"
# Nothing purple: the moodboard palette has none.
! grep -rqiE '#(3e3058|77568a|6c5a9e|9a8ad0|a585c0|3a2d4a)' packages/reaper-os-desktop profile/syslinux \
    && ok "no purple left in the theme" || bad "purple colour left in the theme"
d=packages/reaper-os-desktop
for f in reaper-terminal reaper-lock reaper-idle reaper-mode reaper-brightness; do
    [[ -x $d/$f ]] || bad "$f missing or not executable"
done
[[ -s $d/hyprlock.conf && -s $d/hypridle.conf && -s $d/kitty/reaper-os.conf && -s $d/foot/reaper-os.ini && -s $d/lock.png ]] \
    && grep -qF 'hl.bind(key("Return"), hl.dsp.exec_cmd("reaper-terminal"))' $d/hyprland.lua \
    && grep -qF 'hl.bind(key("L"), hl.dsp.exec_cmd("reaper-lock"))' $d/hyprland.lua \
    && grep -qF 'hl.exec_cmd("reaper-idle")' $d/hyprland.lua \
    && ok "lock screen, idle and terminal theme wired up" || bad "lock screen, idle or terminal theme"
if bash tests/test-apptheme.sh >/dev/null 2>&1; then ok "app colours: on at first login, your own gtk.css and theme kept, off undoes only its own changes (stubbed)"; else bad "reaper-apptheme test"; fi
grep -qF 'hl.exec_cmd("reaper-apptheme init")' $d/hyprland.lua && grep -q 'QT_QPA_PLATFORMTHEME=gtk3' $d/reaper-session \
    && grep -qF '"hyprctl", "dispatch", "hl.dsp.exec_cmd(" + lua(cmd) + ")"' $d/quickshell/Launcher.qml \
    && ! grep -q '"hyprctl", "keyword"' $q/*.qml \
    && sed -n 's/^ *const lua = \(.*\)$/const lua = \1/p' $d/quickshell/Launcher.qml | grep -q . \
    && node -e "$(sed -n 's/^ *const lua = \(.*\)$/const lua = \1/p' $d/quickshell/Launcher.qml)
const c = 'cd \'/a \"b\"\' && x \\\\ y' + String.fromCharCode(10) + 'z'
const l = lua(c)
process.exit(l[0] === '\"' && JSON.parse(l) === c && !/[^\\\\]\"./.test(l.slice(0, -1)) ? 0 : 1)" \
    && ok "apps get the palette at login, Qt through GTK, launched apps get the session's settings, sent to Hyprland as Lua" || bad "app colours wiring"
if bash tests/test-addon.sh >/dev/null 2>&1; then ok "add-ons: new copies the example, off and on keep the folder, bad names refused (stubbed)"; else bad "reaper-addon test"; fi
grep -q 'addons: Addons.bars' $q/Bar.qml && grep -q 'target: "addons"' $q/Addons.qml && grep -q 'A.give(item, api)' $q/BarContent.qml \
    && ok "add-ons load into the bar and answer reaper-addon" || bad "add-on wiring"
grep -q '\[ -d /run/archiso \] && exit 0' $d/reaper-idle && ok "no idle lock on the live ISO" || bad "idle lock would lock the live user out"
grep -q 'mask: Region { width: 0; height: 0 }' $q/Slash.qml && ok "slash never takes input" || bad "slash input mask"
# The compiled shader must match its source, when a shader compiler is here to check.
# reaper-mode's dawn and dusk, at a few times of day (a stand-in date tells the time).
t=$(mktemp -d); phases=""
for hm in 0530 0650 1200 1720 1845 0005; do
    printf '#!/bin/sh\ncase "$1" in +%%-H) echo %d;; +%%-M) echo %d;; +%%H%%M) echo %s;; esac\n' $((10#${hm:0:2})) $((10#${hm:2:2})) $hm > "$t/date"
    chmod +x "$t/date"
    phases+="$(HOME=$t PATH=$t:$PATH sh packages/reaper-os-desktop/reaper-mode phase) "
done
rm -rf "$t"
[[ $phases == "dawn day day dusk night night " ]] && ok "dawn and dusk come at the right times" || bad "reaper-mode phase: $phases"
# Quickshell reads "pragma Singleton" only above a file's first "{", comments
# included (a "{" in a comment once left Sound a plain type, so no sound ever
# played), and an IpcHandler can only hand out functions.
python3 - "$q" <<'PY2' && ok "shell singletons are seen as singletons, and IPC hands out only functions" || bad "a singleton Quickshell won't see, or a property inside an IpcHandler"
import re, sys, pathlib
bad = []
for f in sorted(pathlib.Path(sys.argv[1]).glob("*.qml")):
    lines = f.read_text().split("\n")
    if "pragma Singleton" in (l.strip() for l in lines):
        for l in lines:
            if l.strip() == "pragma Singleton": break
            if "{" in l: bad.append(f"{f.name}: a {{ before pragma Singleton"); break
    src = f.read_text()
    for m in re.finditer(r"IpcHandler\s*\{", src):
        depth, i = 1, m.end()
        while depth and i < len(src):
            depth += {"{": 1, "}": -1}.get(src[i], 0); i += 1
        body = src[m.end():i]
        if re.search(r"^\s*(readonly\s+)?property\s", body, re.M): bad.append(f"{f.name}: a property inside an IpcHandler")
for b in bad: print(b)
sys.exit(1 if bad else 0)
PY2
# Click through the panels offscreen when Qt for Python and a virtual display are here.
qtpy=${REAPER_QT_PYTHON:-python3}
if command -v xvfb-run >/dev/null && "$qtpy" -c 'import PySide6.QtQuick' 2>/dev/null; then
    # Every shell file parses: one missing comma and the whole shell fails to start.
    qmlfmt=$(dirname "$("$qtpy" -c 'import sys; print(sys.executable)')")/pyside6-qmlformat
    if [ -x "$qmlfmt" ]; then
        broken=""
        for f in packages/reaper-os-desktop/quickshell/*.qml; do
            "$qmlfmt" "$f" >/dev/null 2>&1 || broken="$broken $(basename "$f")"
        done
        [ -z "$broken" ] && ok "every shell file parses" || bad "these shell files don't parse:$broken"
    fi
    QSG_RHI_BACKEND=opengl xvfb-run -a "$qtpy" art/test-panels.py >/dev/null 2>&1 \
        && grep -q 'onVpnToggled: Vpn.quick()' $q/QuickSettings.qml && grep -q 'onHotspotToggled: Hotspot.toggle()' $q/QuickSettings.qml \
        && ok "quick settings answer clicks, drags and Esc; airplane mode, a VPN and the hotspot get tiles" || bad "quick settings panel test"
    QSG_RENDER_LOOP=basic QSG_RHI_BACKEND=opengl timeout 120 xvfb-run -a "$qtpy" art/test-session.py >/dev/null 2>&1 \
        && ok "power menu: sleep and hibernate stones stand where they can, all fully risen" || bad "power menu test"
    QSG_RENDER_LOOP=basic QSG_RHI_BACKEND=opengl timeout 120 xvfb-run -a "$qtpy" art/test-osd.py >/dev/null 2>&1 \
        && ok "popup: volume fills its embers; the microphone, airplane mode and the touchpad say which way" || bad "popup test"
    nt=$(QSG_RENDER_LOOP=basic QSG_RHI_BACKEND=opengl timeout 120 xvfb-run -a "$qtpy" art/test-notify.py 2>&1)
    grep -q "reply opens a line and Enter sends it$" <<<"$nt" && ! grep -q "QML .*:" <<<"$nt" \
        && grep -q 'inlineReplySupported: true' $q/Notifications.qml && grep -q 'onReplied: text => modelData.sendInlineReply(text)' $q/Notifications.qml \
        && grep -q 'WlrLayershell.keyboardFocus: root.replyCard ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None' $q/Notifications.qml \
        && ok "notification cards: hush on hover hushes the app; a chat app's reply is typed and sent from the card; no warnings" || bad "notification card test"
    QSG_RENDER_LOOP=basic QSG_RHI_BACKEND=opengl timeout 120 xvfb-run -a "$qtpy" art/test-bar.py >/dev/null 2>&1 \
        && ok "bar tray: left, middle and right clicks reach the app; empty takes no room; the hourglass; candles that call" || bad "bar tray test"
    QSG_RENDER_LOOP=basic QSG_RHI_BACKEND=opengl timeout 120 xvfb-run -a "$qtpy" art/test-launcher.py >/dev/null 2>&1 \
        && ok "launcher: apps, sums, conversions, the web, the hourglass, quiet for a while, a screenshot after a wait, actions" || bad "launcher test"
    QSG_RENDER_LOOP=basic QSG_RHI_BACKEND=opengl timeout 120 xvfb-run -a "$qtpy" art/test-lock.py >/dev/null 2>&1 \
        && ok "lock screen answers typing, Enter, a wrong and a right password, music buttons, no caret left in an empty entry" || bad "lock screen test"
    QSG_RENDER_LOOP=basic QSG_RHI_BACKEND=opengl timeout 300 xvfb-run -a -s "-screen 0 2400x1400x24" "$qtpy" art/test-scaling.py 1.5 1.25 >/dev/null 2>&1 \
        && ok "fractional scaling: at 125% and 150% the graveyard, bar and panels keep whole, even pixels" || bad "fractional scaling test"
    QSG_RENDER_LOOP=basic QSG_RHI_BACKEND=opengl timeout 300 xvfb-run -a -s "-screen 0 2000x1200x24" "$qtpy" art/test-wallpaper-cost.py >/dev/null 2>&1 \
        && grep -q 'property bool lowRes: true' packages/reaper-os-desktop/quickshell/DayNight.qml \
        && ok "wallpaper: drawn at art size and blown up, the same pixels for about half the work" || bad "wallpaper cost test"
    QSG_RENDER_LOOP=basic QSG_RHI_BACKEND=opengl timeout 120 xvfb-run -a "$qtpy" art/test-welcome.py >/dev/null 2>&1 \
        && ok "welcome and key sheet answer keys, picks, a click and Esc" || bad "welcome test"
    QSG_RENDER_LOOP=basic QSG_RHI_BACKEND=opengl timeout 120 xvfb-run -a "$qtpy" art/test-installer.py >/dev/null 2>&1 \
        && ok "installer window walks through the whole OS, the rice, a failure and offline" || bad "installer window test"
    QSG_RENDER_LOOP=basic QSG_RHI_BACKEND=opengl timeout 120 xvfb-run -a "$qtpy" art/test-settings.py >/dev/null 2>&1 \
        && ok "settings window: Wi-Fi, Bluetooth, screens with keep or go back, sound per app, keyboard layouts" || bad "settings window test"
    grep -q 'soundApps: root.soundApps' $q/SettingsWindow.qml && grep -q '"Stream/Output/Audio"' $q/SettingsWindow.qml \
        && grep -q 'streamNodes.find(n => n.id === id)' $q/SettingsWindow.qml \
        && ok "sound per app: streams playing now come from PipeWire, tracked only while the page shows" || bad "per-app sound wiring"
    QSG_RENDER_LOOP=basic QSG_RHI_BACKEND=opengl timeout 120 xvfb-run -a "$qtpy" art/test-dashboard.py >/dev/null 2>&1 \
        && ok "dashboard: calendar months, music buttons and seek, notices cleared one or all, the weather's town, keys" || bad "dashboard test"
    QSG_RENDER_LOOP=basic QSG_RHI_BACKEND=opengl timeout 60 xvfb-run -a "$qtpy" art/test-weather.py >/dev/null 2>&1 \
        && ok "weather: the addresses it asks, both answers read, codes in words and pictures" || bad "weather test"
    QSG_RENDER_LOOP=basic QSG_RHI_BACKEND=opengl timeout 60 xvfb-run -a "$qtpy" art/test-bond.py >/dev/null 2>&1 \
        && ok "bond: days and hours counted once, wary, used to you, an old friend; candles and flowers on the hill" || bad "bond test"
    QSG_RENDER_LOOP=basic QSG_RHI_BACKEND=opengl timeout 120 xvfb-run -a "$qtpy" art/test-picker.py >/dev/null 2>&1 \
        && ok "clipboard and emoji pickers: search, arrows, pick, forget, forget all, grid" || bad "picker test"
    QSG_RENDER_LOOP=basic QSG_RHI_BACKEND=opengl timeout 120 xvfb-run -a "$qtpy" art/test-busy.py >/dev/null 2>&1 \
        && grep -q 'Busy { onOpenChanged' packages/reaper-os-desktop/quickshell/shell.qml && grep -q 'hl.bind("CTRL + SHIFT + Escape", hl.dsp.global("reaper:busy"))' packages/reaper-os-desktop/hyprland.lua \
        && grep -q '\["Ctrl Shift Esc", "what.s busy"\]' packages/reaper-os-desktop/quickshell/KeysPanel.qml && grep -q 'busy: \["busy", "toggle"\]' packages/reaper-os-desktop/quickshell/Launcher.qml \
        && grep -q 'running: root.open' packages/reaper-os-desktop/quickshell/Busy.qml \
        && ok "what's busy: apps with their tabs and builds by CPU and memory, ask then end, the desktop never ended" || bad "what's busy"
    QSG_RENDER_LOOP=basic QSG_RHI_BACKEND=opengl timeout 120 xvfb-run -a -s "-screen 0 1400x500x24" "$qtpy" art/test-osk.py >/dev/null 2>&1 \
        && grep -q "'qrencode' 'wtype')" packages/reaper-os-desktop/PKGBUILD && grep -q 'Quickshell.execDetached(\["wtype"\].concat(args))' packages/reaper-os-desktop/quickshell/Osk.qml \
        && grep -q 'WlrLayershell.keyboardFocus: WlrKeyboardFocus.None' packages/reaper-os-desktop/quickshell/Osk.qml \
        && grep -q 'oskCan: Osk.can' packages/reaper-os-desktop/quickshell/QuickSettings.qml && grep -q 'readonly property bool oskOpen: Osk.open' packages/reaper-os-desktop/quickshell/shell.qml \
        && grep -q 'else if (id === "osk") Osk.toggle()' packages/reaper-os-desktop/quickshell/Launcher.qml \
        && grep -q 'echo "keys on screen: wtype' profile/airootfs/usr/local/bin/reaper-vmreport \
        && grep -q 'touch: Osk.can' packages/reaper-os-desktop/quickshell/LockScreen.qml && grep -q 'onSend: args => lv.oskKey(args)' packages/reaper-os-desktop/quickshell/LockView.qml \
        && grep -q 'keys on a touchscreen' art/test-lock.py \
        && grep -q 'QT_WAYLAND_DISABLE_WINDOWDECORATION=1 cage -s -d -m last -- qs -p "$greeter"' packages/reaper-os-desktop/reaper-greeter && grep -q 'exec tuigreet' packages/reaper-os-desktop/reaper-greeter \
        && grep -q 'Greetd.launch(\["reaper-session"\], \[\], true)' packages/reaper-os-desktop/quickshell/greeter.qml \
        && grep -q 'reaper-greeter-launched' packages/reaper-os-desktop/quickshell/greeter.qml packages/reaper-os-desktop/reaper-greeter \
        && grep -q 'ipc call greeter "$@"' profile/airootfs/usr/local/share/reaper-os/install/snaptest.sh && grep -q "title=Sign-in" .github/install-test.sh \
        && grep -q 'Up and Down step through the accounts' art/test-lock.py \
        && ok "keys on screen: letters, shift and caps, ctrl for one key, digits, del held, typed by wtype without taking the focus, and on the lock screen" || bad "keys on screen"
    grep -q '    printers) printers ;;' packages/reaper-os-desktop/reaper-settings && grep -q 'printers' tests/test-settings.sh \
        && grep -q '\["printers", "Printers"\]' packages/reaper-os-desktop/quickshell/SettingsPanel.qml && grep -q 'Tab goes to Printers' art/test-settings.py \
        && grep -q 'else if (id === "printers") printersRequested()' packages/reaper-os-desktop/quickshell/Launcher.qml && grep -q 'onPrintersRequested: prefs.show("printers")' packages/reaper-os-desktop/quickshell/shell.qml \
        && grep -q "'cups: printing" packages/reaper-os-desktop/PKGBUILD && grep -q 'title=Printing' .github/install-test.sh && grep -q 'say "printing: ' profile/airootfs/usr/local/share/reaper-os/install/snaptest.sh \
        && grep -q '### Printing' docs/GUIDE.md \
        && ok "printing: printers found by themselves, Settings > Printers, the launcher, and the install test asks CUPS" || bad "printing"
    QSG_RENDER_LOOP=basic QSG_RHI_BACKEND=opengl timeout 180 xvfb-run -a -s "-screen 0 1400x1000x24" "$qtpy" art/test-big-text.py >/dev/null 2>&1 \
        && ok "biggest text: the panels and the welcome keep their words inside" || bad "biggest text (art/test-big-text.py)"
    QSG_RENDER_LOOP=basic QSG_RHI_BACKEND=opengl timeout 120 xvfb-run -a "$qtpy" art/test-capture.py >/dev/null 2>&1 \
        && ok "capture panel: arrows, number keys, clicks, no recorder, stop while recording" || bad "capture test"
    QSG_RENDER_LOOP=basic QSG_RHI_BACKEND=opengl timeout 120 xvfb-run -a "$qtpy" art/test-markup.py >/dev/null 2>&1 \
        && ok "mark up: quill, box, arrow, veil that can't be read back, words, crop, undo, saved beside the original" || bad "markup test"
    QT_SCALE_FACTOR=1.5 QSG_RENDER_LOOP=basic QSG_RHI_BACKEND=opengl timeout 120 xvfb-run -a -s "-screen 0 2400x1400x24" "$qtpy" art/test-markup.py >/dev/null 2>&1 \
        && QT_SCALE_FACTOR=1.25 QSG_RENDER_LOOP=basic QSG_RHI_BACKEND=opengl timeout 120 xvfb-run -a -s "-screen 0 2400x1400x24" "$qtpy" art/test-markup.py >/dev/null 2>&1 \
        && ok "mark up at 125% and 150%: the saved picture is the crop pixel for pixel, not scaled up" || bad "markup under scaling"
grep -q 'item.pixel = Qt.binding(() => panel.k)' $q/Addons.qml && grep -q 'readonly property real k: cut.k' $q/GameCutIn.qml \
    && ! grep -q 'parent.parent.k' $q/GameCutIn.qml && grep -q 'id: cut$' $q/GameCutIn.qml \
    && ok "add-on panels and the game mode cut-in keep whole pixels under fractional scaling" || bad "add-on or cut-in scaling"
# The lock screen says what came in while it was locked: who and how many,
# never what they said.
grep -q 'waiting: root.waiting' packages/reaper-os-desktop/quickshell/LockScreen.qml \
    && grep -q 'if (!n.at || n.at.getTime() < lockedAt) continue' packages/reaper-os-desktop/quickshell/LockScreen.qml \
    && ! grep -q 'summary\|body' <<<"$(sed -n '/readonly property var waiting/,/^    }/p' packages/reaper-os-desktop/quickshell/LockScreen.qml)" \
    && grep -q 'text: modelData.count + " from " + modelData.app' packages/reaper-os-desktop/quickshell/LockView.qml \
    && ok "lock screen notices: who and how many while locked, never what they say" || bad "lock screen notices"
grep -q 'import Quickshell.Services.Mpris' packages/reaper-os-desktop/quickshell/LockScreen.qml \
    && grep -q 'onMediaToggle: if (root.player) root.player.togglePlaying()' packages/reaper-os-desktop/quickshell/LockScreen.qml \
    && grep -q 'objectName: "media-line"' packages/reaper-os-desktop/quickshell/LockView.qml && grep -q '"media-toggle"' art/test-lock.py \
    && ok "lock screen music: what's playing, back, play or pause, next, in the lock's own letters" || bad "lock screen music"
grep -q 'battery: BatterySaver.laptop ? BatterySaver.level : -1' packages/reaper-os-desktop/quickshell/LockScreen.qml \
    && grep -q 'objectName: "battery-fill"' packages/reaper-os-desktop/quickshell/LockView.qml \
    && ok "lock screen battery: a laptop's charge top right, rust when low, ember while charging; nothing on a desktop" || bad "lock screen battery"
# Quick notes on Super+N: one page in Documents, written whole each time.
( set -e; d=packages/reaper-os-desktop q=packages/reaper-os-desktop/quickshell
  grep -q 'hl.bind(key("N"), hl.dsp.global("reaper:notes"))' $d/hyprland.lua
  grep -q 'name: "notes"' $q/Notes.qml; grep -q 'function add(line: string)' $q/Notes.qml
  grep -q 'printf "%s" "$2" > "$1.new" && mv "$1.new" "$1"' $q/Notes.qml
  grep -q '/reaper-notes.md' $q/Notes.qml; grep -q 'Notes { onOpenChanged' $q/shell.qml
  grep -q '"Super N", "quick notes"' $q/KeysPanel.qml
  for f in Notes NotesPanel; do grep -q "'quickshell/$f.qml'" $d/PKGBUILD; grep -q " $f.qml" $d/PKGBUILD; done ) \
    && QSG_RENDER_LOOP=basic QSG_RHI_BACKEND=opengl timeout 120 xvfb-run -a "$qtpy" art/test-notes.py >/dev/null 2>&1 \
    && ok "quick notes: Super+N, dashes carry on, tasks tick, the date, kept whole in Documents" || bad "quick notes"
    QSG_RENDER_LOOP=basic QSG_RHI_BACKEND=opengl timeout 120 xvfb-run -a "$qtpy" art/test-overview.py >/dev/null 2>&1 \
        && ok "window overview: arrows, workspaces, enter, delete, numbers, clicks" || bad "overview test"
else
    echo "SKIP panel and lock tests (need PySide6 and xvfb-run)"
fi
qsb=$(command -v qsb || command -v pyside6-qsb || true)
if [[ -n $qsb ]]; then
    tmp=$(mktemp)
    "$qsb" --glsl "100 es,120,150" --hlsl 50 --msl 12 -o "$tmp" $q/slash.frag >/dev/null 2>&1 \
        && cmp -s "$tmp" $q/slash.frag.qsb && ok "slash shader compiled from source" || bad "slash.frag.qsb is stale: recompile it"
    "$qsb" --glsl "100 es,120,150" --hlsl 50 --msl 12 -o "$tmp" $q/dither.frag >/dev/null 2>&1 \
        && cmp -s "$tmp" $q/dither.frag.qsb && ok "day and night dither shader compiled from source" \
        || bad "dither.frag.qsb is stale: recompile it"
    rm -f "$tmp"
else
    echo "SKIP shader freshness (no qsb here)"
fi
if command -v python3 >/dev/null && python3 -c 'import PIL' 2>/dev/null; then
    python3 - <<'PY' && ok "art sizes" || bad "art sizes"
import json
from PIL import Image
assert Image.open("profile/syslinux/splash.png").size == (640, 480)
assert Image.open("packages/reaper-os-desktop/wallpaper.png").size == (1920, 1080)
assert Image.open("packages/reaper-os-desktop/quickshell/cover.png").size == (1920, 1080)
assert Image.open("packages/reaper-os-desktop/lock.png").size == (1920, 1080)
assert Image.open("packages/reaper-os-desktop/lock-day.png").size == (1920, 1080)
assert Image.open("packages/reaper-os-desktop/wallpaper-day.png").size == (1920, 1080)
sizes = set()
for i in range(96):
    for kind in ("frame", "small"):
        f = Image.open(f"packages/reaper-os-plymouth/reaper/{kind}-{i:02d}.png")
        assert f.mode == "RGBA"
        sizes.add((kind, f.size))
assert len(sizes) == 2, sizes
# Pixel art stays crisp: the wallpaper is 480x270 art scaled exactly 4x.
wp = Image.open("packages/reaper-os-desktop/wallpaper.png").convert("RGB")
assert wp.resize((480, 270), Image.NEAREST).resize((1920, 1080), Image.NEAREST).tobytes() == wp.tobytes()
for px in (16, 22, 24, 32, 48, 64, 128, 256, 512):
    assert Image.open(f"packages/reaper-os-desktop/icons/reaper-os-{px}.png").size == (px, px)
# The scene's layers line up with its description, and the companion's sheets with theirs.
for d, mode in (("scene", "night"), ("scene-day", "day"), ("scene-dusk", "dusk"), ("scene-dawn", "dawn")):
    s = json.load(open(f"packages/reaper-os-desktop/{d}/scene.json"))
    assert s["visible"] == 480 and s["height"] == 270 and s["mode"] == mode
    for L in s["layers"]:
        im = Image.open(f"packages/reaper-os-desktop/{d}/{L['name']}.png")
        assert im.size == (L["w"] * L["frames"], L["h"]), (d, L["name"])
    b = s["bird"]
    assert Image.open(f"packages/reaper-os-desktop/{d}/bird.png").size == (b["w"] * b["frames"], b["h"])
    assert any(L["name"] == b["after"] for L in s["layers"])
    # Every scene file the package installs exists under that name.
    names = {L["name"] for L in s["layers"]} | {"sparkle", "leaf", "bird"} | {"fire-" + k for k in s["fire"]}
    # Every flame names a fire sheet of the right size, and its sequence stays in the sheet.
    for kind, f in s["fire"].items():
        assert Image.open(f"packages/reaper-os-desktop/{d}/fire-{kind}.png").size == (f["w"] * f["frames"], f["h"]), kind
        assert all(0 <= v < f["frames"] for v in f["seq"]), kind
    assert all(fl["kind"] in s["fire"] for fl in s["flames"])
    assert len(s["ember_colors"]) == 3
    # The keepsakes: a flower sheet of the right size, and slots on the canvas.
    if "keepsakes" in s:
        ks = s["keepsakes"]
        names.add("keepsake-flower")
        fw = ks["flower"]
        assert Image.open(f"packages/reaper-os-desktop/{d}/keepsake-flower.png").size == (fw["w"] * fw["kinds"], fw["h"])
        assert all(0 <= p["x"] < s["width"] and 0 <= p["y"] < s["height"] for p in ks["candles"] + ks["flowers"])
        assert any(L["name"] == ks["after"] for L in s["layers"])
    if "lantern" in s:
        ln = s["lantern"]
        names.add("lantern")
        assert Image.open(f"packages/reaper-os-desktop/{d}/lantern.png").size == (ln["w"] * ln["frames"], ln["h"])
        assert all(0 <= v < ln["frames"] for v in ln["seq"])
    # Snow: flakes in layers the scene has, three colours, small and slow.
    if "snow" in s:
        assert len(s["snow_colors"]) == 3 and 60 <= len(s["snow"]) <= 140
        layer_names = {L["name"] for L in s["layers"]}
        assert all(f["after"] in layer_names and f["size"] in (1, 2) and 0 <= f["col"] < 3
                   and -32 <= f["x0"] < s["width"] + 32 for f in s["snow"])
    # The seasons: winter, spring and summer each swap the tree, the grass and what falls.
    assert set(s["seasons"]) == {"winter", "spring", "summer"}, d
    base = {L["name"]: L for L in s["layers"]}
    for sn, sp in s["seasons"].items():
        assert set(sp["layers"]) == {"tree", "ground", "front"}, (d, sn)
        for part, L in sp["layers"].items():
            im = Image.open(f"packages/reaper-os-desktop/{d}/{L['file']}.png")
            assert im.size == (base[part]["w"] * base[part]["frames"], L["h"]), (d, sn, part)
            names.add(L["file"])
        if sp.get("leaf"):
            names.add(sp["leaf"])
            assert sp["leaves"]
        else:
            assert not sp["leaves"]
    # The weather: the overcast and lightning tiles (4x4, a few pixels set),
    # rain in layers the scene has with three colours, landing drops on the ridge.
    v = s["veil"]
    for key in ("light", "heavy", "flash"):
        im = Image.open(f"packages/reaper-os-desktop/{d}/{v[key]}.png")
        assert im.size == (4, 4) and im.mode == "P", (d, key)
        names.add(v[key])
    assert v["under"] in {l["name"] for l in s["layers"]}
    # The bolts: n forked strikes side by side, each landing in the sky's width.
    b = s["bolts"]
    im = Image.open(f"packages/reaper-os-desktop/{d}/bolts.png")
    assert im.size == (b["w"] * b["n"], b["h"]) and len(b["x"]) == b["n"], d
    assert all(0 <= x and x + b["w"] <= s["width"] for x in b["x"]) and b["under"] in {l["name"] for l in s["layers"]}
    names.add("bolts")
    assert len(s["rain_colors"]) == 3 and 0 < s["rain_wind"] < 1
    assert s["rain"] and all(r["after"] in {l["name"] for l in s["layers"]} and r["cycles"] >= 1 and 1 <= r["len"] <= 10
                             and (not r["lands"] or 140 <= r["land"] <= 260) for r in s["rain"]), d
    assert all(Image.open(f"packages/reaper-os-desktop/{d}/{n}.png") for n in names)
    # ...and the package lists exactly the files the scene uses.
    import subprocess
    arr = {"night": "_scene", "day": "_scene_day", "dusk": "_scene_dusk", "dawn": "_scene_dawn"}[mode]
    listed = subprocess.run(["bash", "-c", f"cd packages/reaper-os-desktop && source PKGBUILD && echo ${{{arr}[@]}}"],
                            capture_output=True, text=True).stdout.split()
    assert set(listed) == names, (d, set(listed) ^ names)
assert json.load(open("packages/reaper-os-desktop/scene-day/scene.json"))["birds"]
for n in ("lock", "sleep", "hibernate", "logout", "restart", "poweroff"):
    assert Image.open(f"packages/reaper-os-desktop/session/stone-{n}.png").size == (24, 32)
for n in ("sun", "moon"):
    assert Image.open(f"packages/reaper-os-desktop/bar/{n}.png").size == (7, 7)
r = json.load(open("packages/reaper-os-desktop/companion/reaper.json"))
cw, ch = r["cell"]
assert set(r["moods"]) == {"idle", "sleeping", "curious", "working", "excited", "concerned", "alert", "rain", "snow", "listening"}
for m, spec in r["moods"].items():
    assert Image.open(f"packages/reaper-os-desktop/companion/reaper-{m}.png").size == (cw * spec["frames"], ch), m
for n in ("normal", "low", "critical", "curious"):
    assert Image.open(f"packages/reaper-os-desktop/notify/portrait-{n}.png").size == (64, 28)
PY
fi
! grep -rq "Arch Linux install medium" profile/syslinux profile/efiboot profile/grub \
    && ok "boot menus say Reaper OS" || bad "boot menu still says Arch Linux"
# The live medium names itself Reaper OS and shows the reaper splash.
osr=profile/airootfs/usr/local/share/reaper-os/os-release
grep -qx 'NAME="Reaper OS"' "$osr" && grep -qx 'ID_LIKE=arch' "$osr" \
    && grep -q "L+ /etc/os-release .* \(\.\.\)\{0,1\}/usr/local/share/reaper-os/os-release" profile/airootfs/etc/tmpfiles.d/00-reaper-os-release.conf \
    && ! [[ -e profile/airootfs/etc/os-release ]] \
    && ok "live medium is named Reaper OS" || bad "live os-release"
grep -qE '^HOOKS=\(base udev plymouth ' profile/airootfs/etc/mkinitcpio.conf.d/archiso.conf \
    && grep -qx 'Theme=reaper' profile/airootfs/etc/plymouth/plymouthd.conf \
    && grep -qx plymouth profile/packages.x86_64 && grep -qx reaper-os-plymouth profile/packages.x86_64 \
    && grep -q 'After=plymouth-quit-wait.service' profile/airootfs/etc/systemd/system/greetd.service.d/reaper-live.conf \
    && ok "live medium has the reaper splash" || bad "live splash wiring"
# quiet splash on the main entries only: the speech entries keep their text.
[[ $(grep -c 'quiet splash' profile/efiboot/loader/entries/01-archiso-linux.conf) == 1 \
   && $(grep -c 'quiet splash' profile/syslinux/archiso_sys-linux.cfg) == 1 \
   && $(grep -c 'quiet splash' profile/grub/grub.cfg) == 1 \
   && $(grep -c 'quiet splash' profile/grub/loopback.cfg) == 1 ]] \
    && ! grep -rq 'accessibility=on.*splash' profile/efiboot profile/syslinux profile/grub \
    && ok "splash on the main boot entries, not the speech ones" || bad "boot entries splash"
python3 - <<'PY' && ok "installed system names itself Reaper OS" || bad "installed os-release"
import json
cmds = json.load(open("profile/airootfs/usr/local/share/reaper-os/install/user_configuration.json"))["custom_commands"]
live = open("profile/airootfs/usr/local/share/reaper-os/os-release").read()
assert any(c.startswith("install -Dm644 /dev/stdin /etc/reaper-os/os-release") and live in c for c in cmds)
assert any("L+ /etc/os-release" in c and "ln -sf reaper-os/os-release /etc/os-release" in c for c in cmds)
PY
! grep -q 'os-release' install-rice.sh packages/reaper-os-desktop/PKGBUILD \
    && ok "just the rice leaves the system's name alone" || bad "rice touches os-release"
grep -q 'onSoundsToggled: { Sound.set(!Sound.ui' packages/reaper-os-desktop/quickshell/QuickSettings.qml \
    && grep -q 'onAmbienceToggled: Sound.set(Sound.ui, !Sound.ambience)' packages/reaper-os-desktop/quickshell/QuickSettings.qml \
    && grep -q 'sounds: Sound.ui' packages/reaper-os-desktop/quickshell/QuickSettings.qml \
    && ok "quick settings switch the sounds and the ambience" || bad "sound tiles wiring"
grep -q "fastfetch-logo.txt::fastfetch/logo.txt" packages/reaper-os-desktop/PKGBUILD \
    && grep -q "usr/share/reaper-os/fastfetch/logo.txt" packages/reaper-os-desktop/PKGBUILD \
    && grep -q "usr/share/reaper-os/xdg/fastfetch/config.jsonc" packages/reaper-os-desktop/PKGBUILD \
    && ! grep -q 'pkgdir/etc/xdg' packages/reaper-os-desktop/PKGBUILD \
    && grep -q 'export XDG_CONFIG_DIRS="/usr/share/reaper-os/xdg:' packages/reaper-os-desktop/reaper-session \
    && grep -q "/usr/share/reaper-os/fastfetch/logo.txt" packages/reaper-os-desktop/fastfetch/config.jsonc \
    && [ "$(wc -l < packages/reaper-os-desktop/fastfetch/logo.txt)" -le 16 ] \
    && python3 -c "import json,re,sys; json.loads(re.sub(r'^\\s*//.*$','',open(sys.argv[1]).read(),flags=re.M))" packages/reaper-os-desktop/fastfetch/config.jsonc \
    && python3 -c "import json,sys; c=json.load(open(sys.argv[1]))['custom_commands']; sys.exit(0 if any(r\"'Reaper OS \\r (\\l)'\" in x and '/etc/issue' in x for x in c) else 1)" profile/airootfs/usr/local/share/reaper-os/install/user_configuration.json \
    && ok "terminal: the reaper in fastfetch, Reaper OS on the console" || bad "terminal branding"
( . ./release.conf
  t=$(mktemp -d); w="profile/airootfs/usr/local/share/reaper-os"
  mkdir -p "$t/$w/install"; cp release.conf bump-release.sh CHANGELOG.md "$t"/
  cp profile/profiledef.sh "$t/profile/"; cp "$w/os-release" "$t/$w/"; cp "$w/install/user_configuration.json" "$t/$w/install/"
  r=0; ( cd "$t" && ./bump-release.sh >/dev/null ) || r=1
  for f in CHANGELOG.md profile/profiledef.sh "$w/os-release" "$w/install/user_configuration.json"; do cmp -s "$f" "$t/$f" || r=1; done
  rm -rf "$t"; [ $r -eq 0 ] \
    && grep -q "^## $VERSION_ID $VERSION_NAME$" CHANGELOG.md \
    && grep -qx "PRETTY_NAME=\"Reaper OS $VERSION_ID $VERSION_NAME\"" profile/airootfs/usr/local/share/reaper-os/os-release \
    && grep -q 'Make the named release the first time it boots and installs' .github/workflows/build.yml \
    && grep -q 'tag="v$VERSION_ID"' .github/workflows/build.yml ) \
    && ok "release name: os-release, ISO name and changelog agree with release.conf" || bad "release name out of step (run ./bump-release.sh)"
# About in settings: the release and its name, the parts, and updates.
q=packages/reaper-os-desktop/quickshell
grep -q '\["about", "About"\]' $q/SettingsPanel.qml && grep -q 'command: \["reaper-settings", "about"\]' $q/SettingsWindow.qml \
    && grep -q 'command: \["reaper-update", "--check"\]' $q/SettingsWindow.qml && grep -q 'onUpdateRun: root.updateRun()' $q/SettingsWindow.qml \
    && grep -q 'onAboutRequested: prefs.show("about")' $q/shell.qml && grep -q 'id: "about", name: "About Reaper OS"' $q/Launcher.qml \
    && grep -q '    about) about ;;' packages/reaper-os-desktop/reaper-settings \
    && ok "settings: About shows the release, the parts, and looks for updates" || bad "about page wiring"
# The weather on the dashboard: only after a town is named, Open-Meteo, packaged.
q=packages/reaper-os-desktop/quickshell
grep -q 'Weather.refresh(false)' $q/Dashboard.qml && grep -q 'onTownSet: name => Weather.setTown(name)' $q/Dashboard.qml \
    && grep -q 'if (!town.length || isNaN(lat)' $q/Weather.qml && grep -q 'import "weather.js" as W' $q/Weather.qml \
    && grep -q "'quickshell/Weather.qml' 'quickshell/weather.js'" packages/reaper-os-desktop/PKGBUILD \
    && grep -q 'Awake.qml Weather.qml weather.js' packages/reaper-os-desktop/PKGBUILD \
    && grep -q 'wx-sun wx-moon wx-partly wx-cloud wx-fog wx-rain wx-snow wx-storm' packages/reaper-os-desktop/PKGBUILD \
    && ( for g in sun moon partly cloud fog rain snow storm; do [[ -f packages/reaper-os-desktop/bar/wx-$g.png ]] || exit 1; done ) \
    && ok "dashboard weather: asks only once a town is named, packaged with its pictures" || bad "weather wiring"
# The hourglass timer: started from the launcher, shown and stopped in the bar, packaged.
q=packages/reaper-os-desktop/quickshell
grep -q 'onTimer: (seconds, focus) => { Hourglass.start(seconds, focus); root.open = false }' $q/Launcher.qml \
    && grep -q 'id: "hourglass-stop"' $q/Launcher.qml && grep -q 'onHourglassClicked: Hourglass.stop()' $q/Bar.qml \
    && grep -q 'running: hg.running' $q/Hourglass.qml && grep -q '"--category", "reaper.timer"' $q/Hourglass.qml \
    && grep -q 'Hourglass.qml Bond.qml bond.js Addons.qml addon.js Resume.qml Sharing.qml AdminPrompt.qml AdminPanel.qml' packages/reaper-os-desktop/PKGBUILD && grep -q "'quickshell/Hourglass.qml'" packages/reaper-os-desktop/PKGBUILD \
    && ( for i in 0 1 2 3; do [[ -f packages/reaper-os-desktop/bar/hourglass-$i.png ]] || exit 1; done ) \
    && ok "hourglass timer: launcher starts it, bar shows and stops it, it ticks only while running" || bad "hourglass wiring"
# Focus: the hourglass turned for focus holds notifications and sounds, sets the
# reaper to work, burns a lantern down in the bar and counts what came in.
grep -q 'readonly property bool active: on || nightOn || GameMode.on || Hourglass.focus' $q/Quiet.qml \
    && grep -q '(busy || Hourglass.focus) ? "working"' $q/Reaper.qml \
    && grep -q '(bar.hourglassFocus ? "/focus-" : "/hourglass-")' $q/BarContent.qml && grep -q 'hourglassFocus: Hourglass.focus' $q/Bar.qml \
    && grep -q 'wasFocus ? "Focus done"' $q/Hourglass.qml && grep -q 'id: "focus", name: "Focus"' $q/Launcher.qml \
    && grep -q 'else if (id === "focus") Hourglass.start(25 \* 60, true)' $q/Launcher.qml \
    && grep -q 'focus-0 focus-1 focus-2 focus-3' packages/reaper-os-desktop/PKGBUILD \
    && ( for i in 0 1 2 3; do [[ -f packages/reaper-os-desktop/bar/focus-$i.png ]] || exit 1; done ) \
    && ok "focus: notifications and sounds wait, the reaper works, a lantern burns down, the count at the end" || bad "focus wiring"
# The phone link: KDE Connect as an installer pack, the bar's battery, the launcher's ring.
q=packages/reaper-os-desktop/quickshell
d=packages/reaper-os-desktop
sh -n $d/reaper-phone && [ -x $d/reaper-phone ] && [ -f $d/bar/phone.png ] \
    && grep -q 'install -Dm755 reaper-phone' $d/PKGBUILD && grep -q "'quickshell/Phone.qml'" $d/PKGBUILD \
    && grep -q '"phone": \["kdeconnect"\]' profile/airootfs/usr/local/share/reaper-os/install/plan.py && grep -q '6) uses+=(phone)' profile/airootfs/usr/local/bin/reaper-install \
    && grep -q 'hl.exec_cmd("reaper-phone start")' $d/hyprland.lua \
    && grep -q 'onPhoneClicked: Phone.open()' $q/Bar.qml && grep -q 'Phone.ring()' $q/Launcher.qml \
    && [ "$($d/reaper-phone status 2>/dev/null)" = none ] \
    && ok "phone: KDE Connect in the installer, its battery in the bar, ring it from the launcher" || bad "phone link"
# Files from the launcher: "/" asks reaper-find, which skips hidden folders and takes names literally.
d=packages/reaper-os-desktop
fh=$(mktemp -d); mkdir -p "$fh/Documents" "$fh/.cache"; : > "$fh/Documents/Thesis draft.odt"; : > "$fh/.cache/thesis.tmp"; : > "$fh/Documents/a*b.txt"
sh -n $d/reaper-find && [ "$(HOME=$fh PATH=/usr/bin:/bin $d/reaper-find thesis)" = "$fh/Documents/Thesis draft.odt" ] \
    && [ "$(HOME=$fh PATH=/usr/bin:/bin $d/reaper-find 'a*b')" = "$fh/Documents/a*b.txt" ] && [ -z "$(HOME=$fh PATH=/usr/bin:/bin $d/reaper-find 'a*c')" ] \
    && grep -q 'install -Dm755 reaper-find' $d/PKGBUILD && grep -q 'onFind: words => finder.look(words)' $d/quickshell/Launcher.qml \
    && ok "files: / in the launcher finds them in your home folder, newest first" || bad "launcher file search"
rm -rf "$fh"
# The battery saver: power saver at 20% on battery, a critical warning at 10%, the old mode back on the charger.
q=packages/reaper-os-desktop/quickshell
grep -q "'quickshell/BatterySaver.qml'" packages/reaper-os-desktop/PKGBUILD && grep -q 'BatterySaver.enabled' $q/shell.qml \
    && grep -q 'PowerProfiles.profile = PowerProfile.PowerSaver' $q/BatterySaver.qml && grep -q 'level <= 10 && !urged' $q/BatterySaver.qml \
    && grep -q 'PowerProfiles.profile = before' $q/BatterySaver.qml \
    && ok "battery saver: power saver at 20%, a warning at 10%, the mode back when plugged in" || bad "battery saver"
# What's playing in the bar: shown from the media players, plays/pauses and skips.
q=packages/reaper-os-desktop/quickshell
grep -q 'import Quickshell.Services.Mpris' $q/Bar.qml && grep -q 'readonly property var player' $q/Bar.qml \
    && grep -q 'onMusicClicked: button =>' $q/Bar.qml && grep -q 'objectName: "music"' $q/BarContent.qml \
    && grep -q 'musicRow.room' $q/BarContent.qml \
    && ok "bar: what's playing shows by the candles, a click plays or pauses, a right click skips" || bad "bar music"
# Settings: the sound page, fed straight from PipeWire, and quick settings' way in.
q=packages/reaper-os-desktop/quickshell
grep -q 'import Quickshell.Services.Pipewire' $q/SettingsWindow.qml \
    && grep -q 'Pipewire.preferredDefaultAudioSink = n' $q/SettingsWindow.qml \
    && grep -q 'readonly property var soundNodes: soundShown' $q/SettingsWindow.qml \
    && grep -q '\["sound", "Sound"\]' $q/SettingsPanel.qml \
    && grep -q 'onSoundMore: { root.open = false; root.moreRequested("sound") }' $q/QuickSettings.qml \
    && ok "settings: a sound page picks speakers and mic, read from PipeWire only while it shows" || bad "settings sound"
# Settings: the mouse page, applied through Hyprland and kept in settings.lua.
q=packages/reaper-os-desktop/quickshell
grep -q '\["mouse", "Mouse"\]' $q/SettingsPanel.qml && grep -q 'id: pointerRead' $q/SettingsWindow.qml \
    && grep -q '"pointer", String(speed)' $q/SettingsWindow.qml \
    && grep -q 'pointer) shift; pointer "\$@" ;;' packages/reaper-os-desktop/reaper-settings \
    && ok "settings: a mouse page sets the speed, natural scrolling and tap to click, and keeps them" || bad "settings mouse"
# The reaper's bond with you: one local file, a flinch while he's wary, a wave
# once a day for an old friend, candles for finished timers, flowers with time.
q=packages/reaper-os-desktop/quickshell
grep -q 'path: bond.dir + "/bond.json"' $q/Bond.qml && grep -q 'import "bond.js" as B' $q/Bond.qml \
    && grep -q 'if (Bond.ready && Bond.stage === 0) { flinched = true' $q/Reaper.qml \
    && grep -q 'if (Bond.greet()) cheer()' $q/Reaper.qml && grep -q 'onLockedChanged: welcome()' $q/Reaper.qml \
    && grep -q 'const today = Bond.candle()' $q/Hourglass.qml && grep -q 'if (B.streak(Bond.data)) Reaper.cheer()' $q/Hourglass.qml \
    && grep -q 'B.late(Bond.data, hour)' $q/Reaper.qml && grep -q 'lantern: Reaper.keepingWatch' $q/Wallpaper.qml \
    && grep -q 'lantern: dn.lantern' $q/DayNight.qml \
    && grep -q 'candles: Bond.candles' $q/Wallpaper.qml && grep -q 'candles: Bond.candles' $q/LockScreen.qml \
    && grep -q 'candles: dn.candles' $q/DayNight.qml && grep -q 'model: scene.litCandles' $q/Scene.qml \
    && grep -q 'onForgetMe: Bond.forget()' $q/SettingsWindow.qml && grep -q 'objectName: "about-forget"' $q/SettingsPanel.qml \
    && grep -q "'quickshell/Bond.qml' 'quickshell/bond.js'" packages/reaper-os-desktop/PKGBUILD \
    && grep -q 'Hourglass.qml Bond.qml bond.js' packages/reaper-os-desktop/PKGBUILD \
    && ( for d in scene scene-day scene-dusk scene-dawn; do [[ -f packages/reaper-os-desktop/$d/keepsake-flower.png ]] \
         && grep -q '"keepsakes"' packages/reaper-os-desktop/$d/scene.json || exit 1; done ) \
    && [[ "$(grep -c 'fire-window keepsake-flower lantern veil-light veil-heavy flash bolts)' packages/reaper-os-desktop/PKGBUILD)" == 4 ]] \
    && ! grep -qE 'curl|wget|XMLHttpRequest|http' $q/Bond.qml $q/bond.js \
    && grep -q 'occasion: Bond.ready ? B.occasion(Bond.data, root.now)' $q/Dashboard.qml \
    && grep -q 'text: d.occasion.length > 0 ? d.occasion' $q/DashboardPanel.qml \
    && grep -q 'snow: Weather.shown ? Weather.sky === "snow" : win.season === "winter"' $q/Wallpaper.qml \
    && grep -q 'snow: Weather.shown ? Weather.sky === "snow" : Reaper.winter' $q/LockScreen.qml \
    && grep -q 'snow: dn.snow' $q/DayNight.qml && grep -q 'snow: lv.snow' $q/LockView.qml \
    && grep -q 'model: scene.snow && scene.m && scene.m.snow' $q/Scene.qml \
    && ( for d in scene scene-day scene-dusk scene-dawn; do grep -q '"snow_colors"' packages/reaper-os-desktop/$d/scene.json || exit 1; done ) \
    && grep -q 'weather: Weather.sky' $q/Wallpaper.qml && grep -q 'weather: Weather.sky' $q/LockScreen.qml \
    && grep -q 'weather: dn.weather' $q/DayNight.qml && grep -q 'weather: lv.weather' $q/LockView.qml \
    && grep -q 'flashes: !Motion.reduced' $q/Wallpaper.qml && grep -q 'flashes: !Motion.reduced' $q/LockScreen.qml \
    && grep -q 'model: scene.wet && scene.m && scene.m.rain' $q/Scene.qml \
    && grep -q 'running: Look.weatherScene && wx.town.length > 0' $q/Weather.qml \
    && grep -q 'objectName: "weather-toggle"' $q/SettingsPanel.qml \
    && ok "bond: kept on this computer only, felt by the reaper, kept on the hill, forgettable in Settings" || bad "bond wiring"
# The reaper feels the weather when nothing else is on his mind, and jumps at
# the first strike of a storm.
grep -q ': music \&\& !locked ? "listening"' $q/Reaper.qml && grep -q 'import Quickshell.Services.Mpris' $q/Reaper.qml \
    && ok "music playing: the reaper shuts his eyes and nods along" || bad "listening mood"
# The usual snags on a new Arch with Hyprland, each closed off.
I=profile/airootfs/usr/local/share/reaper-os/install
grep -q 'import-environment WAYLAND_DISPLAY DISPLAY' $d/hyprland.lua && grep -q 'dbus-update-activation-environment --systemd' $d/hyprland.lua \
    && grep -q '"xdg-desktop-portal-gtk"' $I/user_configuration.json && grep -q "xdg-desktop-portal-gtk:" $d/PKGBUILD \
    && grep -q 'base-devel git xdg-desktop-portal-gtk' install-rice.sh \
    && ok "snags: the portal's file picker is there and reaches apps that run through X" || bad "file picker portal"
grep -q '"gnome-keyring"' $I/user_configuration.json && grep -q 'pam_gnome_keyring.so auto_start' $I/user_configuration.json \
    && grep -q 'systemctl enable fstrim.timer paccache.timer' $I/user_configuration.json \
    && grep -q '"tumbler", "ffmpegthumbnailer"' $I/plan.py \
    && ok "snags: keyring unlocks at login, weekly SSD trim and cache trim, thumbnails" || bad "keyring, timers or thumbnails"
# Your password from Settings > About: passwd through a terminal from script,
# the keyring changed with it, and checked against Arch's own PAM in the VM.
grep -q "'password   optional     pam_gnome_keyring.so' >> /etc/pam.d/passwd" $I/user_configuration.json \
    && grep -q 'script -qfec passwd /dev/null' packages/reaper-os-desktop/reaper-settings \
    && grep -q 'signal passwordChange' packages/reaper-os-desktop/quickshell/SettingsPanel.qml \
    && grep -q 'onPasswordChange: (current, next) => root.run(\["password"\]' packages/reaper-os-desktop/quickshell/SettingsWindow.qml \
    && grep -q 'settings: password change:' profile/airootfs/usr/local/bin/reaper-vmreport \
    && grep -q "VMREPORT: settings: password change:" .github/boot-test.sh \
    && grep -q 'changes nothing' tests/test-settings.sh && grep -q 'about-pw-current' art/test-settings.py \
    && ok "your password changes from Settings > About, and the keyring with it" || bad "password change"
# The keyring's SSH agent: one key passphrase per login, shared with git and every terminal.
[ "$(grep -c 'ELECTRON_OZONE_PLATFORM_HINT _JAVA_AWT_WM_NONREPARENTING SSH_AUTH_SOCK")' $d/hyprland.lua)" = 2 ] \
    && grep -q 'systemctl --user start gcr-ssh-agent.socket' $d/reaper-session \
    && grep -q 'export SSH_AUTH_SOCK="$XDG_RUNTIME_DIR/gcr/ssh"' $d/reaper-session \
    && grep -q '^    "openssh",$' $I/user_configuration.json && grep -q 'echo "ssh: agent' profile/airootfs/usr/local/bin/reaper-vmreport \
    && grep -q 'for p in reaper-os-desktop foot openssh ' profile/airootfs/usr/local/bin/reaper-selftest && grep -q 'ssh agent socket present' profile/airootfs/usr/local/bin/reaper-selftest \
    && ok "snags: an SSH agent from the keyring, known to apps and terminals" || bad "SSH agent"
grep -q 'hl.exec_cmd("systemctl --user start mpris-proxy.service")' $d/hyprland.lua && grep -q "'bluez-utils'" $d/PKGBUILD \
    && grep -q 'headset buttons (mpris-proxy)' profile/airootfs/usr/local/bin/reaper-vmreport \
    && ok "snags: a Bluetooth headset's play and skip buttons reach the music player" || bad "headset buttons"
grep -q 'QT_QPA_PLATFORM", "wayland;xcb"' $d/hyprland.lua && grep -q 'force_zero_scaling = true' $d/hyprland.lua \
    && grep -q '^    inhibit_sleep = 3$' $d/hypridle.conf \
    && ok "snags: Qt apps fall back to X, X apps sharp when scaled, sleep waits for the lock" || bad "Qt, XWayland or sleep lock"
grep -q 'hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto")' $d/hyprland.lua && grep -q 'hl.env("_JAVA_AWT_WM_NONREPARENTING", "1")' $d/hyprland.lua \
    && grep -q 'hl.env("QT_WAYLAND_DISABLE_WINDOWDECORATION", "1")' $d/hyprland.lua \
    && [[ $(grep -c 'ELECTRON_OZONE_PLATFORM_HINT _JAVA_AWT_WM_NONREPARENTING SSH_AUTH_SOCK")' $d/hyprland.lua) == 2 ]] \
    && ok "snags: Electron apps sharp when scaled, Java apps not blank, Qt apps without a second title bar" || bad "Electron, Java or Qt frames"
grep -q '"cups", "cups-pdf", "system-config-printer", "avahi", "nss-mdns", "sane-airscan", "simple-scan"' $I/plan.py \
    && grep -q 'systemctl enable cups.socket avahi-daemon.service' $I/plan.py \
    && ( printf 'hosts: mymachines resolve [!UNAVAIL=return] files myhostname dns\n' > /tmp/rs-ns \
         && for i in 1 2; do sed -i -E '/^hosts:/ { /mdns_minimal/! s/ (resolve|dns)/ mdns_minimal [NOTFOUND=return] \1/ }' /tmp/rs-ns; done \
         && grep -qx 'hosts: mymachines mdns_minimal \[NOTFOUND=return\] resolve \[!UNAVAIL=return\] files myhostname dns' /tmp/rs-ns ) \
    && grep -qF "s/ (resolve|dns)/ mdns_minimal [NOTFOUND=return]" $I/plan.py \
    && ok "snags: printers and scanners found on the network, .local names resolve" || bad "printing"
# NVIDIA: memory kept through sleep at install, and its variables only when it's the only card.
python3 - <<'PY2' && ok "snags: NVIDIA keeps the screen through sleep" || bad "NVIDIA sleep settings"
import json, os, subprocess, sys
P = "profile/airootfs/usr/local/share/reaper-os/install"
def run(**env):
    subprocess.run([sys.executable, "-I", f"{P}/plan.py", f"{P}/user_configuration.json", "/tmp/reaper-plan-nv.json"],
                   env={**os.environ, **env}, check=True)
    return "\n".join(json.load(open("/tmp/reaper-plan-nv.json"))["custom_commands"])
c = run(GPU="nvidia", USES="", LOC="en_US")
assert "NVreg_PreserveVideoMemoryAllocations=1" in c and "nvidia-suspend.service nvidia-hibernate.service nvidia-resume.service" in c
assert c.index("reaper-nvidia.conf") < c.index("mkinitcpio -P")
assert "NVreg" not in run(GPU="", AMD="1", USES="", LOC="en_US")
PY2
nv=$(mktemp -d); mkdir -p $nv/root/proc/driver/nvidia $nv/root/sys/class/drm/card0 $nv/root/sys/class/drm/card0-DP-1 $nv/bin
printf '#!/bin/sh\nenv | grep -E "^(LIBVA_DRIVER_NAME|__GLX_VENDOR_LIBRARY_NAME)=" | sort | tr "\\n" " " > %s/env.out\n' $nv > $nv/bin/start-hyprland
printf '#!/bin/sh\necho on\n' > $nv/bin/reaper-apptheme; chmod +x $nv/bin/*
nvrun() { : > $nv/env.out; env -i HOME=$nv PATH=$nv/bin:/usr/bin:/bin REAPER_SYSROOT=$nv/root sh $d/reaper-session; cat $nv/env.out; }
one=$(nvrun); mkdir $nv/root/sys/class/drm/card1; two=$(nvrun); rmdir $nv/root/sys/class/drm/card1
rm -r $nv/root/proc/driver/nvidia; none=$(nvrun)
[[ $one == "LIBVA_DRIVER_NAME=nvidia __GLX_VENDOR_LIBRARY_NAME=nvidia " && -z $two && -z $none ]] \
    && ok "snags: NVIDIA's variables only when it's the only card" || bad "NVIDIA session variables: [$one] [$two] [$none]"
rm -rf "$nv"
grep -q '"xdg-terminal-exec"' $I/user_configuration.json && grep -qx 'foot.desktop' $d/xdg-terminals.list \
    && grep -q 'usr/share/reaper-os/xdg/xdg-terminals.list' $d/PKGBUILD && grep -q 'reaper-os/xdg:' $d/reaper-session \
    && grep -q '"gvfs-mtp"' $I/plan.py && grep -q '"thunar-archive-plugin", "xarchiver", "unzip", "7zip"' $I/plan.py \
    && ok "snags: terminal apps open from the file manager; phones, USB drives and zips in Thunar" || bad "terminal apps or Thunar extras"
# Switching rices: what an old one left behind, found and cleared, and undone.
if bash tests/test-clean.sh >/dev/null 2>&1; then ok "reaper-clean finds an old rice's leftovers, fixes them without deleting, and undoes"; else bad "reaper-clean"; fi
# A word before the disk fills up: reaper-disk --notify from a user timer the
# session starts, and Make room opening the tidy-up in a terminal.
if bash tests/test-disk.sh >/dev/null 2>&1 && grep -q 'install -Dm755 reaper-disk' $d/PKGBUILD \
  && grep -q 'reaper-disk-check.service reaper-disk-check.timer' $d/PKGBUILD \
  && grep -q 'ExecStart=/usr/bin/reaper-disk --notify' $d/reaper-disk-check.service \
  && grep -qF 'hl.exec_cmd("systemctl --user start reaper-disk-check.timer")' $d/hyprland.lua; then
    ok "disk: a notice when it's nearly full, not again until halved or days on, and a way to make room"
else bad "reaper-disk"; fi
grep -q 'install -Dm755 reaper-clean' $d/PKGBUILD && grep -q "reaper-clean --notify" $d/hyprland.lua \
    && grep -q '"reaper-clean", "--ask"' $q/Launcher.qml && grep -q 'id: "clean"' $q/Launcher.qml \
    && grep -q 'reaper-clean" --fix' install-rice.sh && grep -q 'Say no if you still use that rice' install-rice.sh \
    && ok "leftovers: a notice at login, >clean in the launcher, and a question in the rice installer" || bad "reaper-clean wiring"
# Never stuck at the password after sleep.
grep -q 'id: stuck' $q/LockScreen.qml && grep -q 'interval: 20000' $q/LockScreen.qml && grep -q 'pam.abort()' $q/LockScreen.qml \
    && grep -q '"hyprctl", "devices", "-j"' $q/LockScreen.qml && grep -q 'caps lock is on' $q/LockScreen.qml \
    && grep -q 'Quickshell.env("REAPER_RELOCK") === "1"' $q/LockScreen.qml && grep -q '"$d/locked"' $q/LockScreen.qml \
    && ok "lock: a hung check lets go, and a wrong password says when Caps Lock or another layout is on" || bad "lock never stuck"
python3 - <<'PY2' && ok "lock: Caps Lock and layout hints read right from Hyprland's keyboards" || bad "lock key hints"
import json, re
src = open("packages/reaper-os-desktop/quickshell/LockScreen.qml").read()
body = re.search(r"function keyHint\(json\) \{(.*?)\n    \}", src, re.S).group(1)
import subprocess
js = "function keyHint(json) {" + body + "\n}\n" + """
const t = [
 [{keyboards: [{main: false, capsLock: true}, {main: true, capsLock: false, layout: "us", active_keymap: "English (US)"}]}, ""],
 [{keyboards: [{main: true, capsLock: true, layout: "us"}]}, "caps lock is on"],
 [{keyboards: [{main: true, capsLock: false, layout: "us,de", active_keymap: "German"}]}, "keyboard: german"],
 [{keyboards: []}, ""]];
for (const [k, want] of t) if (keyHint(JSON.stringify(k)) !== want) { console.log(JSON.stringify(k), keyHint(JSON.stringify(k))); process.exit(1) }
if (keyHint("not json") !== "") process.exit(1)
"""
subprocess.run(["node", "-e", js], check=True)
PY2
# The shell falls over while locked: it starts again and locks at once; three falls, hyprlock.
cr=$(mktemp -d); mkdir -p $cr/run $cr/bin
python3 -c "import socket,sys;socket.socket(socket.AF_UNIX).bind(sys.argv[1])" $cr/run/wayland-9
printf '#!/bin/sh\necho "qs relock=${REAPER_RELOCK:-0}" >> %s/log\n[ "$(wc -l < %s/log)" = 1 ] && mkdir -p %s/run/reaper-os && : > %s/run/reaper-os/locked\nexit 1\n' $cr $cr $cr $cr > $cr/bin/qs
printf '#!/bin/sh\necho "lock ${REAPER_LOCK:-}" >> %s/log\n' $cr > $cr/bin/reaper-lock
printf '#!/bin/sh\necho swaybg >> %s/log\n' $cr > $cr/bin/swaybg; printf '#!/bin/sh\necho night\n' > $cr/bin/reaper-mode; chmod +x $cr/bin/*
env -i PATH=$cr/bin:/usr/bin:/bin HOME=$cr XDG_RUNTIME_DIR=$cr/run XDG_STATE_HOME=$cr/state WAYLAND_DISPLAY=wayland-9 REAPER_SHELL_RETRY=0 sh $d/reaper-desktop; sleep 0.3
falls=$(tr '\n' ' ' < $cr/log); : > $cr/log; rm -f $cr/run/wayland-9
env -i PATH=$cr/bin:/usr/bin:/bin HOME=$cr XDG_RUNTIME_DIR=$cr/run XDG_STATE_HOME=$cr/state WAYLAND_DISPLAY=wayland-9 REAPER_SHELL_RETRY=0 sh $d/reaper-desktop
ended=$(tr '\n' ' ' < $cr/log); rm -rf "$cr"
[[ $falls == "qs relock=0 qs relock=1 qs relock=1 lock hyprlock swaybg " && $ended == "qs relock=0 " ]] \
    && ok "lock: the shell falling over while locked comes back locked, and never loops after logout" || bad "shell restart: [$falls] [$ended]"
grep -q ': rainy ? "rain"' $q/Reaper.qml && grep -q ': snowy ? "snow"' $q/Reaper.qml \
    && grep -q 'readonly property bool snowy: Weather.shown ? Weather.sky === "snow" : winter' $q/Reaper.qml \
    && grep -q 'if (now - lastThunder < 60000) return' $q/Reaper.qml \
    && grep -q 'onStruck: Reaper.thunder()' $q/Wallpaper.qml && grep -q 'onStrikingChanged: if (striking) struck()' $q/DayNight.qml \
    && grep -q 'outside()) : mood;' site/hill.js \
    && ok "weather moods: hunched in the rain, breath in the snow, a jump at the thunder" || bad "weather moods"
# Worst cases: an upright screen keeps the reaper in view, a half-working
# network can't leave the weather waiting forever, and a stray line in the
# look file can't touch every screen at once.
grep -q 'if (!p || width >= visibleW \* k) return centred' $q/Scene.qml \
    && grep -q 'return Math.max(Math.round(width - artW \* k), Math.min(0, want))' $q/Scene.qml \
    && grep -q 'interval: 20000' $q/Weather.qml && grep -q 'if (pending) pending.abort()' $q/Weather.qml \
    && grep -q '"__proto__", "constructor", "prototype"' $q/Look.qml && grep -q 'if (!look.screenName(sm\[1\])) continue' $q/Look.qml \
    && grep -q 'cp -f "$1/bond.json" "$1/bond.json.broken"' $q/Bond.qml && grep -q 'if (save.running) { again = true; return }' $q/Bond.qml \
    && ok "worst cases: upright screens, a hanging network, a broken look file, a broken bond kept aside" || bad "worst cases"
# Speed: the zen kernel everywhere Reaper OS boots, the scx_lavd scheduler on
# Reaper OS only, and memory tuned for zram the same way live and installed.
inst=profile/airootfs/usr/local/share/reaper-os/install
grep -qx 'linux-zen' profile/packages.x86_64 && ! grep -qx 'linux' profile/packages.x86_64 \
    && grep -qx 'scx-scheds' profile/packages.x86_64 && grep -qx 'zram-generator' profile/packages.x86_64 \
    && ! grep -rqE 'vmlinuz-linux([^-]|$)|initramfs-linux\.img' profile/efiboot profile/syslinux profile/grub .github/boot-test.sh .github/install-test.sh \
    && python3 -c "import json,sys; c=json.load(open('$inst/user_configuration.json')); sys.exit(not (c['kernels']==['linux-zen'] and 'scx-scheds' in c['packages'] and 'reaper-scx' in c['services'] and c['swap']['enabled']))" \
    && python3 -c "import json,sys; c=json.load(open('$inst/user_configuration.json')); t=[x for x in c['custom_commands'] if '99-reaper-os.conf' in x][0]; sys.exit(t.split(\"<<'SYSCTL'\\n\")[1].rsplit('SYSCTL',1)[0] != open('profile/airootfs/etc/sysctl.d/99-reaper-os.conf').read())" \
    && [[ $(readlink profile/airootfs/etc/systemd/system/multi-user.target.wants/reaper-scx.service) == /usr/lib/systemd/system/reaper-scx.service ]] \
    && grep -q '^ExecStart=/usr/bin/scx_lavd$' packages/reaper-os-desktop/reaper-scx.service \
    && grep -q '^ConditionPathExists=/sys/kernel/sched_ext$' packages/reaper-os-desktop/reaper-scx.service \
    && grep -q 'install -Dm644 -t "$pkgdir/usr/lib/systemd/system" reaper-scx.service' packages/reaper-os-desktop/PKGBUILD \
    && ! grep -rq 'reaper-scx' packages/reaper-os-desktop/install-rice.sh 2>/dev/null \
    && grep -q 'zram-size' profile/airootfs/etc/systemd/zram-generator.conf \
    && grep -q 'vmlinuz-linux\\(-zen\\)' packages/reaper-os-desktop/snapshot/reaper-snapshot \
    && grep -q 'speed: kernel' profile/airootfs/usr/local/bin/reaper-vmreport && grep -q 'title=Speed' .github/boot-test.sh \
    && grep -q 'scx_lavd is not on the live medium' .github/ci-build.sh \
    && grep -q 'o.floating === false' packages/reaper-os-desktop/quickshell/Wallpaper.qml \
    && ok "speed: zen kernel, scx_lavd on Reaper OS only, zram tuned, measured on every build" || bad "speed setup"
grep -q 'smaps_rollup' profile/airootfs/usr/local/bin/reaper-vmreport \
    && grep -q 'critical-chain --no-pager graphical.target' profile/airootfs/usr/local/bin/reaper-vmreport \
    && grep -q 'speed: drawing with' profile/airootfs/usr/local/bin/reaper-vmreport \
    && grep -q 's after power on"' profile/airootfs/usr/local/bin/reaper-vmreport \
    && grep -q 'source: scenes.ready ? "" :' packages/reaper-os-desktop/quickshell/Wallpaper.qml \
    && ok "speed: the build measures the shell's own memory, what the desktop waited for and what draws it" || bad "speed measure"
grep -qx '# remove from airootfs!' profile/airootfs/etc/pacman.d/hooks/zz-reaper-ldconfig.hook \
    && grep -qx 'Exec = /usr/bin/ldconfig' profile/airootfs/etc/pacman.d/hooks/zz-reaper-ldconfig.hook \
    && [[ zz-reaper-ldconfig.hook < zzzz99-remove-custom-hooks-from-airootfs.hook ]] \
    && grep -qx 'ConditionPathExists=!/etc/ld.so.cache' profile/airootfs/etc/systemd/system/ldconfig.service.d/reaper-live.conf \
    && grep -q 'No library cache on the live medium' .github/ci-build.sh \
    && grep -q 'critical-chain --no-pager greetd.service' profile/airootfs/usr/local/bin/reaper-vmreport \
    && grep -q 'speed: sign in:' profile/airootfs/usr/local/bin/reaper-vmreport \
    && grep -q 'reaper-session: started ${t0:-?} s after power on' packages/reaper-os-desktop/reaper-session \
    && grep -q 'reaper-desktop: started $(cut' packages/reaper-os-desktop/reaper-desktop \
    && grep -q "speed: \$(grep -ah -m1 '^reaper-desktop: started'" profile/airootfs/usr/local/bin/reaper-vmreport \
    && awk '/hyprland.start/{s=1} s&&/exec_cmd/{n++} s&&/reaper-desktop"/{print n; exit}' packages/reaper-os-desktop/hyprland.lua | grep -qx 3 \
    && ok "live boot: the library cache is built with the ISO, not at every boot" || bad "live ldconfig"
# Hyprland and Quickshell wait on Reaper OS until a build passes with them.
grep -q 'out/repo/tested.txt' .github/ci-build.sh && grep -q 'grep -q .^hyprland . out/repo/tested.txt' .github/ci-build.sh \
    && grep -q 'curl -fsSL --max-time 20 -o "$work/tested.txt" "$PKG_URL/tested.txt"' packages/reaper-os-desktop/reaper-update \
    && grep -q -- '-Sup --ignore "$list" --noconfirm' packages/reaper-os-desktop/reaper-update \
    && grep -q '^HOLD_HYPRLAND=1' packages/reaper-os-desktop/update.conf \
    && ! grep -qE '^\s*sudo pacman( --config "\$work/pacman.conf")? -Syu$' packages/reaper-os-desktop/reaper-update \
    && ok "updates: Hyprland and Quickshell wait for a passing build on Reaper OS, never a broken partial update" || bad "hyprland hold"
# NetworkManager runs the network on the live USB; systemd-networkd's wait would
# hold the boot for two minutes and fail.
[[ $(readlink profile/airootfs/etc/systemd/system/systemd-networkd-wait-online.service) == /dev/null ]] \
    && [[ -L profile/airootfs/etc/systemd/system/network-online.target.wants/NetworkManager-wait-online.service ]] \
    && ok "live network wait: NetworkManager's only" || bad "live network wait"
# Game mode: a fullscreen game turns the effects off and GameMode on, holds
# sounds and notifications, puts the reaper to sleep, and plays its cut-in once.
gm=$(mktemp -d); d=packages/reaper-os-desktop; q=$d/quickshell
printf '#!/bin/sh\necho "$*" >> %s/log\ncase "$*" in *activewindow*) cat %s/win.json ;; esac\n' "$gm" "$gm" > "$gm/hyprctl"; chmod +x "$gm/hyprctl"
gwin() { printf '{\n    "class": "%s",\n    "pid": 4242,\n    "fullscreen": %s,\n}\n' "$1" "$2" > "$gm/win.json"; HOME=$gm PATH=$gm:$PATH sh $d/reaper-game check; }
( [[ $(gwin steam_app_570 2) == "on steam_app_570" ]] && [[ $(gwin steam_app_570 0) == off ]] \
  && [[ $(gwin firefox 2) == off ]] && [[ $(gwin hades.exe 2) == "on hades.exe" ]] \
  && HOME=$gm XDG_STATE_HOME=$gm PATH=$gm:$PATH sh $d/reaper-game on && HOME=$gm XDG_STATE_HOME=$gm PATH=$gm:$PATH sh $d/reaper-game off \
  && grep -q 'blur = { enabled = false } }, animations = { enabled = false }' "$gm/log" \
  && grep -q 'blur = { enabled = true } }, animations = { enabled = true }' "$gm/log" \
  && grep -q 'readonly property bool active: on || nightOn || GameMode.on' $q/Quiet.qml \
  && grep -q 'Quiet.active && root.urgencyOf' $q/Notifications.qml && grep -q 'Quiet.active && !force' $q/Sound.qml \
  && grep -q ': GameMode.on ? "sleeping"' $q/Reaper.qml && grep -q 'GameCutIn {}' $q/shell.qml \
  && grep -q 'mask: Region {}' $q/GameCutIn.qml \
  && python3 -c "import json,sys; m=json.load(open('$d/gamemode/gamemode.json')); sys.exit(not (m['cell']==[136,66] and m['frames']==32 and m['fps']==12))" \
  && grep -q 'readonly property int frames: 32' $q/GameCutIn.qml \
  && grep -q "'reaper-game'" $d/PKGBUILD && grep -q 'install -Dm755 reaper-game' $d/PKGBUILD \
  && for f in GameMode GameCutIn; do grep -q "'quickshell/$f.qml'" $d/PKGBUILD && grep -q " $f.qml" $d/PKGBUILD || exit 1; done ) \
  && ok "game mode: games found, effects off and back, sounds and notices held, the reaper sleeps, the cut-in" || bad "game mode"
# A laptop with another screen: the lid turns its own screen off and back on,
# never leaves every screen dark, and keeps a screen you turned off yourself off.
lt=$(mktemp -d); mkdir -p "$lt/bin" "$lt/root/proc/acpi/button/lid/LID0" "$lt/cfg/reaper-os"
printf '#!/bin/sh\ncase "$*" in *monitors*) cat %s/mon.json ;; eval*) echo "$*" >> %s/log ;; esac\n' "$lt" "$lt" > "$lt/bin/hyprctl"; chmod +x "$lt/bin/hyprctl"
# As Hyprland writes it: each screen holds workspaces, and those have names too.
lmon() { : > "$lt/log"; printf '[' > "$lt/mon.json"; li=0
  for lm in "eDP-1 $1 none" "HDMI-A-1 $2 ${3:-none}"; do set -- $lm
    [ $li = 1 ] && printf ',' >> "$lt/mon.json"
    printf '{\n    "id": %s,\n    "name": "%s",\n    "description": "Panel {x} \\"y\\"",\n    "activeWorkspace": {\n        "id": 1,\n        "name": "1"\n    },\n    "specialWorkspace": {\n        "id": 0,\n        "name": ""\n    },\n    "disabled": %s,\n    "mirrorOf": "%s",\n    "availableModes": []\n}' $li "$1" "$2" "$3" >> "$lt/mon.json"; li=1
  done; echo ']' >> "$lt/mon.json"; }
lrun() { PATH=$lt/bin:$PATH XDG_CONFIG_HOME=$lt/cfg REAPER_SYSROOT=$lt/root sh $d/reaper-lid "$@"; }
( lmon false false && lrun close && grep -qx 'eval hl.monitor({ output = "eDP-1", disabled = true })' "$lt/log" \
  && lmon false true && lrun close && [[ ! -s "$lt/log" ]] \
  && lmon true false && lrun open && grep -q 'output = "eDP-1", mode = "preferred", position = "auto"' "$lt/log" \
  && echo 'hl.monitor({ output = "eDP-1", mode = "2560x1600@165", position = "0x0", scale = "1.6", transform = 0 }) -- screen eDP-1' > "$lt/cfg/reaper-os/settings.lua" \
  && lmon true false && lrun open && grep -q 'mode = "2560x1600@165"' "$lt/log" \
  && echo 'state:      closed' > "$lt/root/proc/acpi/button/lid/LID0/state" && lmon false false && lrun sync && grep -q 'disabled = true' "$lt/log" \
  && echo 'hl.monitor({ output = "eDP-1", disabled = true }) -- screen eDP-1' > "$lt/cfg/reaper-os/settings.lua" \
  && echo 'state:      open' > "$lt/root/proc/acpi/button/lid/LID0/state" && lmon true false && lrun sync && [[ ! -s "$lt/log" ]] \
  && grep -q 'hl.bind("switch:on:Lid Switch", hl.dsp.exec_cmd("reaper-lid close"), { locked = true })' $d/hyprland.lua \
  && grep -q 'hl.bind("switch:off:Lid Switch", hl.dsp.exec_cmd("reaper-lid open"), { locked = true })' $d/hyprland.lua \
  && grep -q "exec reaper-lid sync" $d/hyprland.lua && grep -q "'reaper-lid'" $d/PKGBUILD && grep -q 'install -Dm755 reaper-lid' $d/PKGBUILD \
  && grep -q 'XF86AudioMicMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle")' $d/hyprland.lua \
  && grep -q "XF86KbdBrightnessUp\", hl.dsp.exec_cmd(\"reaper-brightness keys up\")" $d/hyprland.lua \
  && grep -q "brightnessctl -q -d \"\$dev\" set" $d/reaper-brightness && grep -q "dev='\\*::kbd_backlight'" $d/reaper-brightness \
  && grep -q 'XF86Calculator", hl.dsp.global("reaper:launcher")' $d/hyprland.lua ) \
  && grep -q 'hl.dsp.workspace.toggle_special("pocket")' $d/hyprland.lua && grep -q 'hl.dsp.window.move({ workspace = "special:pocket" })' $d/hyprland.lua \
  && grep -q 'hl.bind(key("mouse_down"), hl.dsp.focus({ workspace = "e+1" }))' $d/hyprland.lua \
  && ok "laptop lid: a second screen takes over, the lid's screen comes back as set; the mic mute, keyboard light and calculator keys; the pocket and the wheel" || bad "laptop lid or keys"
# Super+P: what a second screen shows, in turn, never every screen dark, and
# not the laptop's screen alone under a shut lid.
prun() { PATH=$lt/bin:$PATH XDG_CONFIG_HOME=$lt/cfg XDG_RUNTIME_DIR=$lt REAPER_SYSROOT=$lt/root sh $d/reaper-project "$@"; }
printf '#!/bin/sh\necho "$*" >> %s/said; echo 7\n' "$lt" > "$lt/bin/notify-send"; chmod +x "$lt/bin/notify-send"
echo 'state:      open' > "$lt/root/proc/acpi/button/lid/LID0/state"; : > "$lt/cfg/reaper-os/settings.lua"
( lmon false false && [[ $(prun now) == extend ]] && prun && grep -q 'output = "HDMI-A-1", mode = "preferred", position = "auto", scale = "auto", mirror = "eDP-1"' "$lt/log" \
  && lmon false false 0 && [[ $(prun now) == mirror ]] && prun \
  && [[ $(sed -n 1p "$lt/log") == *'output = "HDMI-A-1", mode = "preferred", position = "auto-right"'* ]] \
  && [[ $(sed -n 2p "$lt/log") == 'eval hl.monitor({ output = "eDP-1", disabled = true })' ]] \
  && lmon true false && [[ $(prun now) == external ]] && prun && grep -q 'output = "HDMI-A-1", disabled = true' "$lt/log" \
  && lmon false true && [[ $(prun now) == laptop ]] && prun && grep -q 'output = "HDMI-A-1", mode = "preferred", position = "auto-right"' "$lt/log" \
  && echo 'state:      closed' > "$lt/root/proc/acpi/button/lid/LID0/state" && lmon true false && prun laptop \
  && grep -q 'output = "HDMI-A-1", mode' "$lt/log" && grep -q 'output = "eDP-1", disabled = true' "$lt/log" && ! grep -q 'HDMI-A-1", disabled' "$lt/log" \
  && grep -q 'The lid is shut' "$lt/said" && grep -q -- '-r 7' "$lt/said" && [[ $(cat "$lt/reaper-project.id") == 7 ]] \
  && printf '[{\n    "id": 0,\n    "name": "eDP-1",\n    "disabled": false\n}]\n' > "$lt/mon.json" && : > "$lt/log" && prun && [[ ! -s "$lt/log" ]] \
  && grep -q 'Only one screen' "$lt/said" && ! prun sideways >/dev/null 2>&1 \
  && lmon false false 0 && [[ $(prun list | paste -sd ';') == 'eDP-1 on none;HDMI-A-1 on eDP-1' ]] \
  && grep -q 'hy reaper-project list' profile/airootfs/usr/local/bin/reaper-vmreport && grep -q 'title=Screens unread' .github/boot-test.sh \
  && grep -q "an app didn't start the launcher's way" profile/airootfs/usr/local/bin/reaper-vmreport && grep -q 'title=Launcher' .github/boot-test.sh \
  && grep -q 'hy hyprctl configerrors' profile/airootfs/usr/local/bin/reaper-vmreport && grep -q 'title=Config errors' .github/boot-test.sh \
  && grep -q 'hl.bind(key("P"), hl.dsp.exec_cmd("reaper-project"))' $d/hyprland.lua && grep -q 'hl.bind("XF86Display", hl.dsp.exec_cmd("reaper-project"))' $d/hyprland.lua \
  && grep -q "'reaper-project'" $d/PKGBUILD && grep -q 'install -Dm755 reaper-project' $d/PKGBUILD \
  && grep -q 'id: "project"' $q/Launcher.qml && grep -q 'Quickshell.execDetached(\["reaper-project"\])' $q/Launcher.qml ) \
  && ok "second screen: Super+P goes side by side, the same picture, one or the other, never all dark" || bad "second screen switch"
rm -rf "$lt"
# Every launcher action does something: each id in the list has its line in act(),
# and the quiet rows reach Quiet.
python3 - $q/Launcher.qml <<'PY' && grep -q 'onQuiet: seconds => { if (seconds > 0) Quiet.setFor(seconds); else Quiet.set(true); root.open = false }' $q/Launcher.qml \
  && grep -q 'quietUntil: Quiet.endsAt > 0' $q/QuickSettings.qml && grep -q 'quietUntil: Quiet.endsAt > 0' $q/Bar.qml \
  && grep -q 'const inside = Look.nights && (h >= 23 || h < 7)' $q/Quiet.qml && grep -q '"nights " + (nights ? "on" : "off")' $q/Look.qml && grep -q 'onLoaded: quiet.parse(text())' $q/Quiet.qml \
  && grep -q '"ipc", "call", "capture", "later", String(seconds)' $q/Launcher.qml && grep -q 'function later(seconds: int): void { root.takeIn(seconds) }' $q/Capture.qml \
  && ok "launcher actions all wired; quiet for a while and quiet nights reach the bar and quick settings" || bad "launcher action without a handler, or quiet unwired"
import re, sys
s = open(sys.argv[1]).read()
ids = set(re.findall(r'\{ id: "([a-z-]+)", name:', s))
call = s[s.index("const call = {"):]
call = call[:call.index("}[id]")]
# The hourglass row fills in "timer " in the panel itself, Get an app "+" and
# Remove an app "-".
handled = set(re.findall(r'id === "([a-z-]+)"', s)) | set(re.findall(r'"?([a-z-]+)"?: \["', call)) | {"hourglass", "get", "remove"}
missing = sorted(ids - handled)
assert len(ids) > 30, ids
assert not missing, missing
PY
# Who's listening: the bar shows the mic, a camera and screen sharing from PipeWire's
# streams, watched once for every bar; sharing the screen holds notifications,
# and a browser's sharing bar floats small instead of tiling.
grep -q '^pragma Singleton' $q/Sharing.qml && grep -q 'readonly property var micApps: users("Stream/Input/Audio")' $q/Sharing.qml \
  && grep -q 'readonly property var cameraApps: users("Stream/Input/Video")' $q/Sharing.qml \
  && grep -q 'p\["stream.monitor"\] === "true" || p\["node.passive"\] === "true") continue' $q/Sharing.qml && grep -q '/^xdph-/' $q/Sharing.qml \
  && grep -q 'screenShared: Sharing.screen' $q/Bar.qml && ! grep -q 'PwObjectTracker { objects: win.pwWatched }' $q/Bar.qml \
  && grep -q 'objectName: "privacy"' $q/BarContent.qml \
  && grep -q 'GameMode.on || Hourglass.focus || Sharing.screen$' $q/Quiet.qml && grep -q 'came in while you shared your screen' $q/Sharing.qml \
  && grep -q "'quickshell/Sharing.qml'" $d/PKGBUILD && grep -q 'Resume.qml Sharing.qml AdminPrompt.qml' $d/PKGBUILD \
  && grep -q 'name = "reaper-sharing-indicator"' $d/hyprland.lua \
  && python3 -c '
import re, sys
s = open(sys.argv[1]).read()
r = re.search(r"name = \"reaper-sharing-indicator\",\n    match = \{ title = \"([^\n]*)\" \}", s).group(1).replace("\\\\", "\\")
assert all(re.match(r, t) for t in ("Firefox — Sharing Indicator", "meet.google.com is sharing your screen."))
assert not any(re.match(r, t) for t in ("Firefox", "Sharing Indicator.txt - Mousepad"))' $d/hyprland.lua \
  && ok "in use: mic, camera and screen sharing in the bar; the sharing bar floats" || bad "privacy indicators"
# The admin password prompt: the shell's own through Polkit when this quickshell
# has it, hyprpolkitagent when not, and never neither.
if QSG_RENDER_LOOP=basic QSG_RHI_BACKEND=opengl timeout 120 xvfb-run -a "$qtpy" art/test-admin.py >/dev/null 2>&1 \
  && grep -q '^import Quickshell.Services.Polkit' $q/AdminPrompt.qml && ! grep -q 'Quickshell.Services.Polkit' $q/shell.qml \
  && grep -q 'const c = Qt.createComponent("AdminPrompt.qml")' $q/shell.qml && grep -q 'if (c.status === Component.Ready) c.createObject(admin)' $q/shell.qml \
  && grep -q 'onIsRegisteredChanged: if (isRegistered && root.runtime) mark.setText("shell\\n")' $q/AdminPrompt.qml \
  && grep -q 'path: root.runtime + "/reaper-polkit"' $q/AdminPrompt.qml \
  && grep -q 'onSubmitted: text => { root.failed = false; if (root.flow) root.flow.submit(text) }' $q/AdminPrompt.qml \
  && grep -q 'onCancelled: if (root.flow) root.flow.cancelAuthenticationRequest()' $q/AdminPrompt.qml \
  && grep -q 'WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive' $q/AdminPrompt.qml \
  && grep -qF 'rm -f \"$f\"; sleep 12; [ -e \"$f\" ] || exec systemctl --user start hyprpolkitagent.service' $d/hyprland.lua \
  && ! grep -q 'hl.exec_cmd("systemctl --user start hyprpolkitagent.service")' $d/hyprland.lua \
  && grep -q "'hyprpolkitagent'" $d/PKGBUILD && grep -q 'AdminPrompt.qml AdminPanel.qml' $d/PKGBUILD \
  && grep -q 'polkit: nothing asks' profile/airootfs/usr/local/bin/reaper-vmreport && grep -q "polkit: pkexec didn't bring up" .github/boot-test.sh && grep -q 'title=Admin prompt' .github/boot-test.sh; then
  ok "admin password prompt: the shell's own through Polkit, hyprpolkitagent when it can't, typed password handed over and cleared"
else bad "admin password prompt"; fi
# Bluetooth batteries: read from BlueZ when quickshell has Bluetooth, shown in
# quick settings, and one warning at 15% until it's charged again.
if node tests/test-gear.js $q/Gear.qml \
  && grep -q '^pragma Singleton' $q/Gear.qml && grep -q '^import Quickshell.Bluetooth' $q/BtBattery.qml \
  && ! grep -q 'Quickshell.Bluetooth' $q/shell.qml $q/Gear.qml $q/QuickSettings.qml \
  && grep -q 'const c = Qt.createComponent("BtBattery.qml")' $q/shell.qml \
  && grep -q '.filter(d => d.connected && d.batteryAvailable)' $q/BtBattery.qml && grep -q 'onListChanged: Gear.seen(list)' $q/BtBattery.qml \
  && grep -q 'btBattery: Gear.level(root.btName)' $q/QuickSettings.qml \
  && grep -qF '(q.btBattery >= 0 ? q.btBattery + "% · " : "") + q.btName' $q/QuickPanel.qml \
  && grep -q 'Gear.qml BtBattery.qml' $d/PKGBUILD && grep -q "'quickshell/BtBattery.qml'" $d/PKGBUILD; then
  ok "bluetooth batteries: earbuds' level in quick settings, one warning at 15%"
else bad "bluetooth batteries"; fi
# Empty the trash: offered in the launcher when something is in it, asked
# about once more before anything is deleted.
if node tests/test-trash.js $q/Trash.qml \
  && grep -q '^pragma Singleton' $q/Trash.qml && grep -q "onOpenChanged: if (open) { Trash.look(); Drives.look()" $q/Launcher.qml \
  && grep -q 'Trash.count > 0 ? { id: "trash", name: "Empty the trash"' $q/Launcher.qml \
  && grep -q 'else if (id === "trash") Trash.empty()' $q/Launcher.qml \
  && grep -q '"-A", "empty=Empty it"' $q/Trash.qml && grep -q 'onExited: if (answer.text.trim() === "empty")' $q/Trash.qml \
  && grep -q 'gio trash --empty' $q/Trash.qml \
  && grep -q "'quickshell/Trash.qml'" $d/PKGBUILD && grep -q 'BtBattery.qml Trash.qml' $d/PKGBUILD; then
  ok "empty the trash: in the launcher when there's something in it, and only after a second yes"
else bad "empty the trash"; fi
# Safely remove a USB drive: one launcher action for each drive mounted under
# /run/media, every part unmounted before it's powered off.
if node tests/test-drives.js $q/Drives.qml \
  && grep -q '^pragma Singleton' $q/Drives.qml && grep -q 'readonly property var actions: liveActions.concat(driveActions, ' $q/Launcher.qml \
  && grep -q 'else if (id.indexOf("eject ") === 0) Drives.eject(id.slice(6))' $q/Launcher.qml \
  && grep -q '"lsblk", "-J", "-l", "-o", "PATH,PKNAME,MOUNTPOINT,LABEL,HOTPLUG,RM,TYPE"' $q/Drives.qml \
  && grep -q 'udisksctl unmount -b "$p" --no-user-interaction' $q/Drives.qml && grep -q 'udisksctl power-off -b "$drive"' $q/Drives.qml \
  && grep -q "'udisks2: " $d/PKGBUILD && grep -q '"gvfs"' profile/airootfs/usr/local/share/reaper-os/install/plan.py \
  && grep -q "'quickshell/Drives.qml'" $d/PKGBUILD && grep -q 'Trash.qml Drives.qml' $d/PKGBUILD; then
  ok "safely remove: each USB drive in the launcher, unmounted, then powered off"
else bad "safely remove a USB drive"; fi
# Wi-Fi that wants you to sign in first: NetworkManager's "portal" offers the
# page once, the launcher keeps it until you're through, nothing is sent.
if node tests/test-portal.js $q/Portal.qml \
  && grep -q '^pragma Singleton' $q/Portal.qml && grep -q 'readonly property bool wifiPortal: Portal.caught' $q/shell.qml \
  && grep -q 'command: \["env", "LC_ALL=C", "nmcli", "monitor"\]' $q/Portal.qml \
  && grep -q '"-A", "open=Sign in"' $q/Portal.qml && grep -q 'onExited: if (answer.text.trim() === "open") portal.open()' $q/Portal.qml \
  && grep -q 'Portal.caught ? { id: "wifi-sign-in"' $q/Launcher.qml && grep -q 'else if (id === "wifi-sign-in") Portal.open()' $q/Launcher.qml \
  && grep -q "network: connectivity" profile/airootfs/usr/local/bin/reaper-vmreport \
  && grep -q "'quickshell/Portal.qml'" $d/PKGBUILD && grep -q 'Drives.qml Portal.qml' $d/PKGBUILD; then
  ok "Wi-Fi sign-in pages: offered once when the network asks, opened only on your press"
else bad "Wi-Fi sign-in pages"; fi
# Default apps in Settings: each kind's app now, the ones that open it, and a
# change written to your own mimeapps.list with the rest of it kept.
if bash tests/test-apps.sh >/dev/null 2>&1 \
  && grep -q '\["apps", "Apps"\]' $q/SettingsPanel.qml && grep -q 'signal appDefault(string kind, string id)' $q/SettingsPanel.qml \
  && grep -q 'else if (page === "apps") { appsRead.running = true' $q/SettingsWindow.qml \
  && grep -q 'root.run(\["app-default", kind, id\]' $q/SettingsWindow.qml && grep -q 'defaults: root.defaults' $q/SettingsWindow.qml \
  && grep -q "settings: apps" profile/airootfs/usr/local/bin/reaper-vmreport && grep -q "\"app browser chromium.desktop\"" art/test-settings.py; then
  ok "default apps: Settings > Apps picks the browser, file manager, viewers and editor"
else bad "default apps in Settings"; fi
# What starts when you sign in: the system's switched off by a hidden copy of
# yours, which goes again when switched back on; apps added and removed.
if bash tests/test-startup.sh >/dev/null 2>&1 \
  && grep -q 'signal startupSet(string id, bool on)' $q/SettingsPanel.qml && grep -q 'objectName: "startup-page"' $q/SettingsPanel.qml \
  && grep -q 'command: \["reaper-settings", "startup"\]' $q/SettingsWindow.qml && grep -q 'root.run(\["startup-set", id, on ? "on" : "off"\]' $q/SettingsWindow.qml \
  && grep -q 'startRead.running = true }' $q/SettingsWindow.qml && grep -q 'DesktopEntries.applications.values' $q/SettingsWindow.qml \
  && grep -q "settings: startup" profile/airootfs/usr/local/bin/reaper-vmreport && grep -q '"startadd steam.desktop"' art/test-settings.py \
  && grep -q 'startup-remove ID' $d/reaper-settings \
  && grep -q 'else if (id === "startup") startupRequested()' $q/Launcher.qml && grep -q 'onStartupRequested: prefs.show("startup")' $q/shell.qml \
  && grep -q 'function onStartupShown() { panel.show("apps"); panel.appsView = "start" }' $q/SettingsWindow.qml; then
  ok "startup apps: Settings > Apps lists what starts at sign-in, switches it and adds more"
else bad "startup apps in Settings"; fi
# Clean up my voice: PipeWire's WebRTC echo cancelling as a microphone of its
# own, made the one apps hear, and gone again when switched off.
if bash tests/test-voice.sh >/dev/null 2>&1 && grep -q 'voice) if \[ -n "${2:-}" \]; then voice_set "$2"; else voice; fi' $d/reaper-settings \
  && grep -q 'command: \["reaper-settings", "voice"\]' $q/SettingsWindow.qml && grep -q 'onVoiceSet: on => root.run(\["voice", on ? "on" : "off"\]' $q/SettingsWindow.qml \
  && grep -q 'objectName: "voice-toggle"' $q/SettingsPanel.qml && grep -q 'want(last() == "voice true"' art/test-settings.py \
  && grep -q 'echo "sound: clean voice' profile/airootfs/usr/local/bin/reaper-vmreport; then
    ok "sound: clean up my voice takes noise and echo out of the microphone, and switches back"
else bad "clean up my voice"; fi
# A Bluetooth headset's music or calls, each with its best codec, from the
# headset's row in Settings > Sound.
if bash tests/test-btaudio.sh >/dev/null 2>&1 && grep -q 'bt-audio) bt_audio "${2:-}" "${3:-}"' $d/reaper-settings \
  && grep -q 'bt: (n.properties || {})\["api.bluez5.address"\]' $q/SettingsWindow.qml && grep -q 'command: \["reaper-settings", "bt-audio"\]' $q/SettingsWindow.qml \
  && grep -q 'onSoundBtMode: (addr, mode) => root.run(\["bt-audio", addr, mode\]' $q/SettingsWindow.qml \
  && grep -q 'objectName: "bt-mode"' $q/SettingsPanel.qml && grep -q 'btmode AA:BB:CC:DD:EE:01 calls' art/test-settings.py \
  && [ "$(bash $d/reaper-settings nope 2>&1 | tail -1 | tr -s ' ')" = " the new one, a line each on stdin" ]; then
    ok "sound: a Bluetooth headset switches between music and calls, and the usage prints whole"
else bad "Bluetooth headset modes"; fi
# A saved network or the hotspot as a code a phone's camera joins, its
# password escaped and handed to qrencode on stdin.
if bash tests/test-wifiqr.sh >/dev/null 2>&1 \
  && grep -q "'qrencode'" $d/PKGBUILD && grep -q 'wifi-qr) wifi_qr' $d/reaper-settings && grep -q 'hotspot-qr) wifi_qr "$hs"' $d/reaper-settings \
  && grep -q 'qrencode -t ASCII -m 0 -l M' $d/reaper-settings \
  && grep -q 'objectName: "wifi-code"' $q/SettingsPanel.qml && grep -q 'if (key === Qt.Key_Escape && qr) qrClosed()' $q/SettingsPanel.qml \
  && grep -q 'onWifiShare: name => root.readCode(\["wifi-qr", name\])' $q/SettingsWindow.qml && grep -q 'onHotspotShare: root.readCode(\["hotspot-qr"\])' $q/SettingsWindow.qml \
  && grep -q 'hotspotOn: Hotspot.on' $q/SettingsWindow.qml && grep -q '"share Graveyard"' art/test-settings.py \
  && grep -q "settings: wifi code" profile/airootfs/usr/local/bin/reaper-vmreport \
  && grep -q 'else if (id === "wificode") wifiCodeRequested()' $q/Launcher.qml && grep -q 'onWifiCodeRequested: prefs.show("wificode")' $q/shell.qml \
  && grep -q 'if (code) readCode(\["wifi-qr"\])' $q/SettingsWindow.qml; then
  ok "Wi-Fi codes: a saved network or the hotspot shows as a code a phone joins"
else bad "Wi-Fi codes in Settings"; fi
# Hush an app: its notifications skip the screen, the chime and the reaper,
# land in the dashboard's list, and critical ones still come through.
if node tests/test-hush.js $q/Hush.qml >/dev/null \
  && grep -q '^pragma Singleton' $q/Hush.qml && grep -q 'if (Hush.holds(n.appName, root.urgencyOf(n))) return' $q/Notifications.qml \
  && [ "$(grep -n 'History.add(n.appName' $q/Notifications.qml | cut -d: -f1)" -lt "$(grep -n 'Hush.holds(n.appName' $q/Notifications.qml | cut -d: -f1)" ] \
  && grep -q 'onHushed: root.hush(modelData)' $q/Notifications.qml && grep -q 'signal hushed()' $q/NotificationCard.qml \
  && grep -q 'else if (id.indexOf("unhush ") === 0) Hush.set(id.slice(7), false)' $q/Launcher.qml && grep -q 'hushActions, hotspotActions' $q/Launcher.qml; then
  ok "hush an app: its notifications go only to the dashboard, and the launcher lets it back in"
else bad "hushing an app's notifications"; fi
# Every file of the shell is in the package, both where it's fetched and where
# it's installed: one left out is a ReferenceError on the desktop.
left=""
for f in $q/*; do
  b=$(basename "$f")
  grep -q "'quickshell/$b'" $d/PKGBUILD && grep -qE "[ ]$b( |\\\\|$)" $d/PKGBUILD || left="$left $b"
done
[ -z "$left" ] && ok "the package carries every file of the shell" || bad "the package leaves out of the shell:$left"
# A word before memory runs out: the app holding the most, and a button that
# asks only that app's windows to close.
if node tests/test-memory.js $q/Memory.qml \
  && grep -q '^pragma Singleton' $q/Memory.qml && grep -q 'readonly property bool memoryLow: Memory.low' $q/shell.qml \
  && grep -q 'path: "/proc/meminfo"' $q/Memory.qml && grep -q 'path: "/proc/pressure/memory"' $q/Memory.qml \
  && grep -q 'cmd.push("-A", "busy=What.s busy")' $q/Memory.qml && grep -q '"close=Close " + name' $q/Memory.qml && grep -q 'if (answer.text.trim() !== "close" || !mem.heavy) return' $q/Memory.qml \
  && grep -q "hl.dsp.window.close({ window = 'address:\" + a + \"' })" $q/Memory.qml \
  && grep -q 'echo "memory: ' profile/airootfs/usr/local/bin/reaper-vmreport \
  && grep -q "'quickshell/Memory.qml'" $d/PKGBUILD && grep -q 'Portal.qml Memory.qml' $d/PKGBUILD; then
  ok "memory nearly full: says which app holds the most, closes it only on your press"
else bad "memory nearly full"; fi
# Touchpad gestures: three fingers for workspaces, the overview, the launcher
# and the magnifier, four for the window under them. Each one Hyprland 0.57
# takes, and each on the key sheet's touchpad column.
if grep -qF 'hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })' $d/hyprland.lua \
  && grep -qF 'hl.gesture({ fingers = 3, direction = "up", action = function()' $d/hyprland.lua \
  && grep -A1 -F 'hl.gesture({ fingers = 3, direction = "down", action = function()' $d/hyprland.lua | grep -qF 'hl.dsp.global("reaper:launcher")' \
  && grep -A1 -F 'hl.gesture({ fingers = 4, direction = "left", action = function()' $d/hyprland.lua | grep -qF 'cycle_next({ next = false })' \
  && grep -qF 'hl.gesture({ fingers = 4, direction = "up", action = "fullscreen", mode = "maximize" })' $d/hyprland.lua \
  && grep -qF 'hl.gesture({ fingers = 4, direction = "down", action = "close" })' $d/hyprland.lua \
  && grep -qF 'hl.gesture({ fingers = 3, direction = "pinchout", action = function() magnify(zoom * 1.5) end })' $d/hyprland.lua \
  && ! grep -q 'fingers = 2' $d/hyprland.lua \
  && grep -qF '{ name: "the touchpad", keys: [' $q/KeysPanel.qml \
  && grep -qF '["4 fingers down", "close the window"]' $q/KeysPanel.qml && grep -qF '["3 fingers up", "every open window"]' $q/KeysPanel.qml; then
  ok "touchpad gestures: three and four fingers, a pinch for the magnifier, on the key sheet"
else bad "touchpad gestures"; fi
# Getting an app: "+" in the launcher looks in Arch's packages through
# reaper-get, and only Enter on one opens pacman in a terminal.
if bash tests/test-get.sh >/dev/null 2>&1 \
  && grep -q 'seek.command = \["reaper-get", "search", getter.words\]' $q/Launcher.qml \
  && grep -qF 'Quickshell.execDetached(["reaper-terminal", "--title", "Get " + name.replace(/^flathub:/, ""), "reaper-get", "install", name])' $q/Launcher.qml \
  && grep -q '{ id: "get", name: "Get an app"' $q/Launcher.qml && grep -q 'r.kind === "get") getApp(r.pkg)' $q/LauncherPanel.qml \
  && grep -q 'r.id === "get") { input.text = "+"' $q/LauncherPanel.qml \
  && grep -q 'r.kind === "remove") removeApp(r.index)' $q/LauncherPanel.qml && grep -q 'r.id === "remove") { input.text = "-"' $q/LauncherPanel.qml \
  && grep -qF '"reaper-get", "remove", e.id])' $q/Launcher.qml && grep -q 'sudo "$pacman" -Rns -- "$pkg"' $d/reaper-get \
  && grep -q 'sudo "$pacman" -S --needed -- "$name"' $d/reaper-get && grep -q 'echo "get: ' profile/airootfs/usr/local/bin/reaper-vmreport \
  && grep -q "'reaper-get'" $d/PKGBUILD && grep -q 'install -Dm755 reaper-get "$pkgdir/usr/bin/reaper-get"' $d/PKGBUILD; then
  ok "getting and removing apps: + and - in the launcher, pacman asks first"
else bad "getting an app"; fi
# Arch's own updates and firmware: > update takes Arch's updates even when
# Reaper OS is current, offers firmware (fwupd asks itself), and the daily
# look mentions both at most once a week.
I=profile/airootfs/usr/local/share/reaper-os/install
if grep -q 'timeout 120 checkupdates' $d/reaper-update && grep -q 'fwupdmgr get-updates --json --no-unreported-check --no-metadata-check' $d/reaper-update \
  && grep -q '(( now - last >= 7 \* 86400 )) || exit 0' $d/reaper-update && grep -q 'fwupdmgr update || warn' $d/reaper-update \
  && grep -q 'pack("firmware updates", \["fwupd"\])' $I/plan.py && grep -q 'systemctl enable fwupd-refresh.timer' $I/plan.py \
  && grep -q 'echo "updates: arch ' profile/airootfs/usr/local/bin/reaper-vmreport \
  && grep -q -- '--others) mode=others' $d/reaper-update && grep -q 'command: \["reaper-update", "--others"\]' $q/SettingsWindow.qml \
  && grep -q 'w.updState === "others" ? "You have the newest' $q/SettingsPanel.qml \
  && GPU= USES= LOC=en_US UI=0 python3 -I $I/plan.py $I/user_configuration.json /tmp/rs-fw.json >/dev/null 2>&1 \
  && grep -q 'fwupd-refresh.timer' /tmp/rs-fw.json; then
  ok "Arch's own updates and firmware: > update takes them, fwupd installed, weekly notice"
else bad "Arch updates and firmware"; fi
# Flathub in "+": apps Arch doesn't carry, by their own names, installed and
# removed through flatpak (which asks), updated with everything else.
I=profile/airootfs/usr/local/share/reaper-os/install
if grep -q '"$flatpak" install flathub "$id"' $d/reaper-get && grep -q '"$flatpak" uninstall "$scope" "$id"' $d/reaper-get \
  && grep -q 'const flat = f\[4\] === "flathub"' $q/LauncherPanel.qml && grep -q 'flatpak update -y --noninteractive' $d/reaper-update \
  && grep -q '"nss-mdns", "sane-airscan", "simple-scan",' $I/plan.py && grep -q '"flatpak"\],' $I/plan.py \
  && grep -q 'flatpak remote-add --if-not-exists flathub' $I/plan.py \
  && grep -q '/var/lib/flatpak/exports/share' $d/reaper-session \
  && GPU= USES=everyday LOC=en_US UI=0 python3 -I $I/plan.py $I/user_configuration.json /tmp/rs-fp.json >/dev/null 2>&1 \
  && grep -q 'remote-add --if-not-exists flathub' /tmp/rs-fp.json \
  && REAPER_SYSROOT=/nonexistent XDG_DATA_DIRS=/usr/share PATH="/tmp/rs-fpbin:$PATH" sh -c 'mkdir -p /tmp/rs-fpbin; printf "#!/bin/sh\n" > /tmp/rs-fpbin/flatpak; chmod +x /tmp/rs-fpbin/flatpak; sed -n "/^if command -v flatpak/,/^fi/p" '"$d"'/reaper-session > /tmp/rs-fp.sh; . /tmp/rs-fp.sh; case ":$XDG_DATA_DIRS:" in *:/var/lib/flatpak/exports/share:*/usr/share:*) ;; *) exit 1 ;; esac'; then
  ok "Flathub in +: Spotify and the like by name, flatpak asks, updated with the rest"
else bad "Flathub in +"; fi
# What GitHub's installer package check reads from plan.py: every
# "pacman -S --noconfirm --needed ... ||" holds only package names.
I=profile/airootfs/usr/local/share/reaper-os/install
if USES="everyday coding gaming creative accessibility phone" GPU=nvidia INTEL=1 AMD=1 LOC=ja_JP UI=0 \
     python3 -I $I/plan.py $I/user_configuration.json /tmp/rs-names.json >/dev/null 2>&1 \
  && python3 -I - /tmp/rs-names.json <<'PY'
import json, re, sys
c = json.load(open(sys.argv[1]))
names = [n for cmd in c["custom_commands"] for m in re.finditer(r"pacman -S --noconfirm --needed ([^|]+?) \|\|", cmd) for n in m.group(1).split()]
bad = [n for n in names if not re.fullmatch(r"[a-z0-9@._+-]+", n)]
sys.exit(1 if bad or not names else 0)
PY
then ok "installer: every pacman line the package check reads holds only package names"
else bad "installer: a pacman line the package check reads holds something else"; fi
# The magnifier: Super+= and Super+- zoom around the pointer, Super+0 back.
if grep -q 'hl.config({ cursor = { zoom_factor = zoom } })' $d/hyprland.lua \
  && grep -qF 'hl.bind(key("equal"), function() magnify(zoom * 1.5) end)' $d/hyprland.lua \
  && grep -qF 'hl.bind(key("0"), function() magnify(1) end)' $d/hyprland.lua \
  && grep -q '\["Super =", "zoom in"\]' $q/KeysPanel.qml; then
  ok "magnifier: Super+= and Super+- around the pointer, Super+0 back"
else bad "magnifier"; fi
# Drives from anywhere: NTFS, exFAT and network shares in Everyday.
if grep -q '"ntfs-3g", "exfatprogs", "gvfs-smb"' profile/airootfs/usr/local/share/reaper-os/install/plan.py; then
  ok "everyday: NTFS, exFAT and network shares"
else bad "everyday drives"; fi
# Super+M and the mic key mute the microphone, and the popup says so.
if grep -qF 'hl.bind(key("M"), hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), { locked = true })' $d/hyprland.lua \
  && grep -q 'Pipewire.defaultAudioSource' $q/Osd.qml \
  && grep -q 'root.show("mic"' $q/Osd.qml; then
  ok "microphone: Super+M mutes it, and the popup says which way"
else bad "microphone mute popup"; fi
# The key sheet fits a 1280x720 screen and a 1080p laptop at 125% (864
# lines, 2.4 screen pixels to an art pixel): three columns, each at most 24
# rows, headings included.
if python3 - "$q/KeysPanel.qml" <<'PY'
import re, sys
src = open(sys.argv[1]).read()
groups = re.findall(r'\{ name: "[^"]+", keys: \[(.*?)\] \]? ?\}', src, re.S)
rows = [len(re.findall(r'\["[^"]+", "', g)) + 1 for g in groups]
cols = rows[0] + rows[1], rows[2] + rows[3], rows[4]
print("key sheet rows:", *cols)
sys.exit(0 if len(rows) == 5 and max(cols) <= 24 else 1)
PY
then ok "key sheet fits a 720-line screen and 1080p at 125%"
else bad "key sheet is too tall for 1080p at 125%: move a few keys to the shorter column"; fi
# Force close: Super+Shift+Q ends a window that stopped answering, and the
# launcher's "Force close a window" lets you click one.
if grep -qF 'hl.bind(key("SHIFT + Q"), hl.dsp.window.kill())' $d/hyprland.lua \
  && grep -q 'id: "force-close"' $q/Launcher.qml \
  && grep -q 'exec hyprctl kill' $q/Launcher.qml; then
  ok "force close: Super+Shift+Q, or click a window from the launcher"
else bad "force close"; fi
# VPNs in Settings > Wi-Fi: on, off, forget, and a WireGuard or OpenVPN file
# from Downloads added switched off (tests/test-settings.sh runs them).
if grep -q '^    vpn-add) vpn_add' $d/reaper-settings \
  && grep -q 'connection.autoconnect no' $d/reaper-settings \
  && grep -q 'text: "add this VPN"' $q/SettingsPanel.qml \
  && grep -q 'onVpnAdd: path => root.run(\["vpn-add", path\]' $q/SettingsWindow.qml \
  && grep -q '"networkmanager-openvpn"' profile/airootfs/usr/local/share/reaper-os/install/plan.py; then
  ok "VPNs: switch on and off in Settings, add a file from Downloads"
else bad "VPNs in Settings"; fi
# A VPN switched on shows as a key in the bar, and the launcher switches
# each one on or off; one nmcli monitor (Portal.qml's) tells Vpn.qml to look.
if node tests/test-vpn.js $q/Vpn.qml >/dev/null \
  && grep -q 'vpnOn: Vpn.on' $q/Bar.qml \
  && grep -q 'Connections { target: Portal; function onChanged() { soon.restart() } }' $q/Vpn.qml \
  && grep -q 'Vpn.toggle(id.slice(4))' $q/Launcher.qml \
  && grep -q "'quickshell/Vpn.qml'" $d/PKGBUILD \
  && [ "$(grep -c 'nmcli", "monitor"' $q/*.qml | awk -F: '{ n += $2 } END { print n }')" = 1 ]; then
  ok "VPN: a key in the bar while one is on; the launcher switches them"
else bad "VPN in the bar and launcher"; fi
if node tests/test-hotspot.js $q/Hotspot.qml >/dev/null \
   && grep -q 'hotspotOn: Hotspot.on ? Hotspot.name : ""' $q/Bar.qml \
   && grep -q 'objectName: "privacy-hotspot"' $q/BarContent.qml \
   && grep -q 'else if (id === "hotspot") Hotspot.toggle()' $q/Launcher.qml \
   && grep -q "'quickshell/Hotspot.qml'" $d/PKGBUILD && grep -q ' Hotspot.qml ' $d/PKGBUILD && grep -q ' beam[ )]' $d/PKGBUILD \
   && grep -q 'connection.autoconnect no' <(sed -n '/^hotspot_on()/,/^}/p' $d/reaper-settings) \
   && grep -q 'hotspot-on) hotspot_on' $d/reaper-settings; then
  ok "hotspot: the launcher shares your internet, says the name and password, and a mast shows in the bar"
else bad "hotspot"; fi
# Airplane mode: the laptop's key, a tile, the launcher, a plane in the bar
# and the popup; rfkill wakes it only when a radio changes.
if node tests/test-airplane.js $q/Airplane.qml >/dev/null \
   && grep -qF 'hl.bind("XF86RFKill", hl.dsp.exec_cmd("reaper-settings airplane toggle"), { locked = true })' $d/hyprland.lua \
   && grep -q 'command: \["rfkill", "event"\]' $q/Airplane.qml \
   && grep -q 'airplaneOn: Airplane.on' $q/Bar.qml && grep -q 'objectName: "privacy-airplane"' $q/BarContent.qml \
   && grep -q 'onAirplaneToggled: Airplane.toggle()' $q/QuickSettings.qml \
   && grep -q 'else if (id === "airplane") Airplane.toggle()' $q/Launcher.qml \
   && grep -q 'root.show("airplane", 0, Airplane.on)' $q/Osd.qml \
   && grep -q "'quickshell/Airplane.qml'" $d/PKGBUILD && grep -q ' Airplane.qml ' $d/PKGBUILD && grep -q ' plane[ )]' $d/PKGBUILD \
   && grep -q 'airplane-bluetooth' <(sed -n '/^airplane_set()/,/^}/p' $d/reaper-settings); then
  ok "airplane mode: the key, a tile, the launcher, a plane in the bar, and Bluetooth back only if it was on"
else bad "airplane mode"; fi
# The touchpad key: every touchpad off by its own name while a mouse does the
# work, with a popup and a switch in Settings, never saved past sign-out.
if grep -qF 'hl.bind("XF86TouchpadToggle", hl.dsp.exec_cmd("reaper-settings touchpad toggle"), { locked = true })' $d/hyprland.lua \
   && grep -qF 'hl.bind("SUPER + CTRL + XF86TouchpadToggle"' $d/hyprland.lua \
   && grep -q 'XDG_RUNTIME_DIR' <(grep '^pad_state=' $d/reaper-settings) \
   && grep -q "hl.device({ name = '\$name', enabled = \$on })" <(sed -n '/^touchpad_set()/,/^}/p' $d/reaper-settings) \
   && grep -q 'function touchpad(on: bool): void { root.show("touchpad", 0, !on) }' $q/Osd.qml \
   && grep -q '"/pad.png"' $q/OsdPanel.qml && grep -q ' pad[ )]' $d/PKGBUILD \
   && grep -q 'objectName: "pad-toggle"' $q/SettingsPanel.qml \
   && grep -q 'onTouchpadSet: on => root.run(\["touchpad"' $q/SettingsWindow.qml \
   && node tests/test-touchpad.js $q/Touchpad.qml >/dev/null \
   && grep -q 'else if (id === "touchpad") Touchpad.toggle()' $q/Launcher.qml && grep -q 'Touchpad.look();' $q/Launcher.qml \
   && grep -q "'quickshell/Touchpad.qml'" $d/PKGBUILD && grep -q ' Touchpad.qml ' $d/PKGBUILD; then
  ok "touchpad key: off while a mouse works, a popup, Settings and the launcher, back on at the next sign-in"
else bad "touchpad key"; fi
# A 2-in-1 laptop: its screen, touchscreen and pen turn with it, the lock
# holds it, and a computer with no accelerometer is left alone.
if bash tests/test-rotate.sh >/dev/null && node tests/test-screenturn.js $q/ScreenTurn.qml >/dev/null \
   && grep -qF 'hl.exec_cmd("reaper-rotate")' $d/hyprland.lua \
   && grep -qF 'hl.bind("XF86RotationLockToggle", hl.dsp.exec_cmd("reaper-rotate toggle"), { locked = true })' $d/hyprland.lua \
   && grep -q "'iio-sensor-proxy'" $d/PKGBUILD && grep -q 'install -Dm755 reaper-rotate' $d/PKGBUILD \
   && grep -q "'quickshell/ScreenTurn.qml'" $d/PKGBUILD && grep -q ' ScreenTurn.qml ' $d/PKGBUILD && grep -q ' turn[ )]' $d/PKGBUILD \
   && grep -q 'else if (id === "rotation") ScreenTurn.toggle()' $q/Launcher.qml \
   && grep -q 'function rotation(locked: bool)' $q/Osd.qml && grep -q '"/turn.png"' $q/OsdPanel.qml \
   && grep -q 'objectName: "tile-rotate"' $q/QuickPanel.qml && grep -q 'onRotateToggled: ScreenTurn.toggle()' $q/QuickSettings.qml; then
  ok "2-in-1 laptops: the screen, touch and pen turn with it, a lock holds it, nothing runs without an accelerometer"
else bad "screen rotation"; fi
# Battery health on the Power page: from energy or charge, in words.
if grep -q 'objectName: "battery-health"' $q/SettingsPanel.qml && grep -q 'b.health = Number(f\[1\])' $q/SettingsWindow.qml \
   && grep -q 'for k in energy charge' $d/reaper-settings && grep -q 'health from charge, no count' tests/test-settings.sh \
   && grep -q "the battery's health in words" art/test-settings.py; then
  ok "battery health: what it holds against new and its charges, on the Power page"
else bad "battery health"; fi
# Caps Lock and Num Lock on the popup: the bind lets the key through, and the
# main keyboard's state is read after the key comes up.
if bash tests/test-lockkeys.sh >/dev/null \
   && grep -qF 'hl.bind("Caps_Lock", hl.dsp.exec_cmd("reaper-lockkeys caps"), { non_consuming = true, release = true, ignore_mods = true })' $d/hyprland.lua \
   && grep -qF 'hl.bind("Num_Lock", hl.dsp.exec_cmd("reaper-lockkeys num")' $d/hyprland.lua \
   && grep -q 'install -Dm755 reaper-lockkeys' $d/PKGBUILD && grep -q "'reaper-lockkeys'" $d/PKGBUILD && grep -q ' caps[ )]' $d/PKGBUILD \
   && grep -q 'function lockkey(which: string, on: bool)' $q/Osd.qml && grep -q '"CAPS LOCK ON"' $q/OsdPanel.qml; then
  ok "Caps Lock and Num Lock say which way they went, for keyboards with no light"
else bad "lock keys popup"; fi

# Recordings hear the computer's sound, or your voice from the launcher:
# stand-ins for wpctl and wf-recorder show which device wf-recorder gets.
( set -e; d=packages/reaper-os-desktop; q=$d/quickshell; t=$(mktemp -d); mkdir "$t/bin"
  cat >"$t/bin/wpctl" <<'W'
#!/bin/sh
case "$2" in
  @DEFAULT_AUDIO_SINK@) printf 'id 52, type PipeWire:Interface:Node\n  * node.description = "Speakers"\n  * node.name = "alsa_output.pci-0000_00_1f.3.analog-stereo"\n' ;;
  @DEFAULT_AUDIO_SOURCE@) printf 'id 53, type PipeWire:Interface:Node\n    node.name = "alsa_input.usb-Mic-00.mono-fallback"\n' ;;
esac
W
  printf '#!/bin/sh\nprintf "%%s\\n" "$@" >"%s/args"\n' "$t" >"$t/bin/wf-recorder"
  printf '#!/bin/sh\necho "Monitor DP-1 (ID 0):"; echo "  focused: yes"\n' >"$t/bin/hyprctl"
  chmod +x "$t"/bin/*
  run() { HOME=$t XDG_CONFIG_HOME=$t PATH=$t/bin:$PATH sh $d/reaper-shot record screen "$@" >/dev/null; }
  run; grep -qx -- '--audio=alsa_output.pci-0000_00_1f.3.analog-stereo.monitor' "$t/args"; grep -qx -- '-o' "$t/args"
  run mic; grep -qx -- '--audio=alsa_input.usb-Mic-00.mono-fallback' "$t/args"
  run quiet; ! grep -q -- '--audio' "$t/args"
  cat >"$t/bin/pactl" <<P
#!/bin/sh
echo "\$*" >>"$t/pactl"
case "\$1" in load-module) echo \$\$ ;; get-default-sink) echo alsa_output.speakers ;; esac
P
  chmod +x "$t/bin/pactl"
  run both; grep -qx -- '--audio=reaper-record.monitor' "$t/args"
  [ "$(grep -c '^load-module module-loopback' "$t/pactl")" = 2 ] && grep -q 'source=alsa_input.usb-Mic-00.mono-fallback sink=reaper-record' "$t/pactl"
  [ "$(grep -c '^unload-module' "$t/pactl")" = 3 ]
  ! grep -q set-default-sink "$t/pactl"
  rm "$t/bin/pactl"; run both; grep -qx -- '--audio=alsa_input.usb-Mic-00.mono-fallback' "$t/args"
  printf '#!/bin/sh\nexit 1\n' >"$t/bin/wpctl"
  run; ! grep -q -- '--audio' "$t/args"
  grep -q 'function recordVoice(): void' $q/Capture.qml
  grep -q 'rec.command = \["reaper-shot", "record"\].concat(id.slice(7).split("-"))' $q/Capture.qml
  grep -q '"record-voice": \["capture", "recordVoice"\]' $q/Launcher.qml; grep -q 'root.take("record-screen-both")' $q/Capture.qml
  grep -q "'libpulse'" $d/PKGBUILD
  rm -rf "$t" ) && ok "recordings: the computer's sound by default, mixed with your voice from the launcher, none without sound" || bad "recording sound"

# The ISO build doesn't stop when Docker Hub turns the runner away: it falls
# back to Arch's own copy of the image on GitHub's registry.
if grep -qF 'for i in archlinux:latest ghcr.io/archlinux/archlinux:latest archlinux:latest ghcr.io/archlinux/archlinux:latest; do' .github/workflows/build.yml \
  && grep -qF '"$img" bash /src/.github/ci-build.sh' .github/workflows/build.yml; then
  ok "ISO build: falls back to Arch's image on GitHub's registry"
else bad "ISO build image fallback"; fi
# Pick up where you left off: last session's apps, offered back once.
if node tests/test-resume.js $q/Resume.qml \
  && grep -q '^pragma Singleton' $q/Resume.qml && grep -q 'readonly property bool resume: Resume.enabled' $q/shell.qml \
  && grep -q 'if (id === "logout" || id === "restart" || id === "poweroff") Resume.keep()' $q/SessionMenu.qml \
  && grep -q 'DesktopEntries.heuristicLookup(cls)' $q/Resume.qml && grep -q 'if (!now || now === written) return' $q/Resume.qml \
  && grep -q '"-A", "open=Open them"' $q/Resume.qml && grep -q 'onExited: if (answer.text.trim() === "open") resume.openAll()' $q/Resume.qml \
  && grep -qF '", { workspace = \"" + Number(ws) + " silent\" })"' $q/Resume.qml \
  && grep -q '"resume " + (resume ? "on" : "off")' $q/Look.qml && grep -q 'else if (k === "resume") look.resume = v !== "off"' $q/Look.qml \
  && grep -q 'objectName: "resume-toggle"' $q/SettingsPanel.qml && grep -q 'resume: Look.resume' $q/SettingsWindow.qml \
  && grep -q "'quickshell/Resume.qml'" $d/PKGBUILD && grep -q 'addon.js Resume.qml' $d/PKGBUILD; then
  ok "pick up where you left off: the apps kept a line each, offered back once, onto their workspaces"
else bad "pick up where you left off"; fi
# Super+K: a window kept on top floats first (Hyprland pins floating windows only).
python3 - $d/hyprland.lua <<'PY' && ok "keep on top: Super+K floats the window, pins it, and lets it go" || bad "keep on top"
import re, sys
s = open(sys.argv[1]).read()
m = re.search(r'hl\.bind\(key\("K"\), function\(\)\n(.*?)\nend\)', s, re.S)
assert m, "no Super+K"
b = m.group(1)
assert b.index('hl.dsp.window.float({ action = "on" })') < b.index('hl.dsp.window.pin({ action = "on" })')
assert 'if not w.floating then' in b and 'if w.pinned then' in b and 'hl.dsp.window.pin({ action = "off" })' in b
# Every block the function opens is closed: if/function against end.
assert len(re.findall(r'\b(if|function)\b', b)) == len(re.findall(r'\bend\b', b))
PY
# Names in the shell mean one thing: the lock's session isn't its own IPC verb,
# and each bar slot has its own name.
grep -q '^        id: session$' $q/LockScreen.qml && grep -q 'return session.secure' $q/LockScreen.qml \
    && ! grep -qE '^\s*id: lock$' $q/LockScreen.qml && [[ $(grep -c 'id: slot$' $q/BarContent.qml) == 1 ]] \
    && ok "shell names: the lock's session and the tray's slots stand apart" || bad "shell names"
# The clipboard keeps a copy after the app it came from closes: only when the
# clipboard is really empty, never after an explicit clear, never from nothing.
ck=$(mktemp -d); mkdir -p "$ck/bin"
printf '#!/bin/sh\n[ "$1" = --list-types ] && cat "%s/types" 2>/dev/null\n' "$ck" > "$ck/bin/wl-paste"
printf '#!/bin/sh\ncase "$1" in list) cat "%s/hist" 2>/dev/null;; decode) cut -f2-;; esac\n' "$ck" > "$ck/bin/cliphist"
printf '#!/bin/sh\ncat >> "%s/copied"\n' "$ck" > "$ck/bin/wl-copy"
chmod +x "$ck"/bin/*
crun() { PATH=$ck/bin:$PATH REAPER_CLIP_WAIT=0 CLIPBOARD_STATE=$1 sh $d/reaper-clip-keep; }
printf '7\tsecond copy\n6\tfirst copy\n' > "$ck/hist"
crun data && crun clear && crun sensitive && [[ ! -e $ck/copied ]] \
  && echo text/plain > "$ck/types" && crun nil && [[ ! -e $ck/copied ]] \
  && : > "$ck/types" && crun nil && [[ $(cat "$ck/copied") == "second copy" ]] \
  && rm "$ck/copied" && : > "$ck/hist" && crun nil && [[ ! -e $ck/copied ]] \
  && grep -q '"wl-paste", "--watch", "reaper-clip-keep"' $q/Clipboard.qml \
  && grep -q "'reaper-clip-keep'" $d/PKGBUILD && grep -q 'install -Dm755 reaper-clip-keep' $d/PKGBUILD \
  && ok "clipboard: a copy stays after its app closes; a clear or a secret stays gone" || bad "clipboard keep"
rm -rf "$ck"
# A USB drive plugged in mounts and opens: Thunar waits in the background and
# hands it to thunar-volman, whose defaults (from its own source's names) say so.
python3 - "$d/xfconf" <<'PY' && grep -q "exec thunar --daemon" $d/hyprland.lua \
  && grep -q "'xfconf/thunar-volman.xml' 'xfconf/thunar.xml'" $d/PKGBUILD \
  && grep -q 'reaper-os/xdg/xfce4/xfconf/xfce-perchannel-xml/thunar-volman.xml' $d/PKGBUILD && grep -q 'dbus-update-activation-environment --systemd .*XDG_CONFIG_DIRS' $d/hyprland.lua && grep -q '"thunar-volman"' $I/plan.py \
  && ok "USB drives: mounted and opened when plugged in (thunar-volman defaults)" || bad "USB drives"
import sys, xml.etree.ElementTree as ET
v = ET.parse(sys.argv[1] + "/thunar-volman.xml").getroot()
assert v.get("name") == "thunar-volman"
for k in ("automount-drives", "automount-media", "autobrowse"):
    e = v.find(f"property[@name='{k}']/property[@name='enabled']")
    assert e is not None and e.get("type") == "bool" and e.get("value") == "true", k
t = ET.parse(sys.argv[1] + "/thunar.xml").getroot()
assert t.get("name") == "thunar" and t.find("property[@name='misc-volume-management']").get("value") == "true"
PY
# Dialogs and small tools float; a picture-in-picture video sits pinned in the
# corner (rule and match names from Hyprland's own source).
grep -q 'name = "reaper-float-dialogs"' $d/hyprland.lua && grep -q 'Save As|' $d/hyprland.lua \
  && grep -q 'xdg-desktop-portal-gtk|' $d/hyprland.lua \
  && python3 -c 'import re,sys; s=open(sys.argv[1]).read(); r=re.search(r"title = \"(\^\(Open\|Save[^\"]*)\"", s).group(1).replace("\\\\","\\"); assert all(re.match(r, t) for t in ("Open", "Save As", "File Upload", "Open File…", "Export...")) and not re.match(r, "Opened.txt - Mousepad")' $d/hyprland.lua \
  && awk '/name = "reaper-picture-in-picture"/,/^}\)/' $d/hyprland.lua | grep -q 'pin = true' \
  && awk '/name = "reaper-picture-in-picture"/,/^}\)/' $d/hyprland.lua | grep -q 'keep_aspect_ratio = true' \
  && ok "dialogs float over their app; picture-in-picture stays pinned in the corner" || bad "floating dialogs"
# Steam's small windows float, its toasts sit in the corner without focus; the
# patterns match Steam's real titles and leave the library and a game alone.
python3 - $d/hyprland.lua <<'PY' && ok "Steam's friends, settings and toasts float instead of tiling" || bad "Steam window rules"
import re, sys
s = open(sys.argv[1]).read()
def rule(name):
    m = re.search(r'hl\.window_rule\(\{\n    name = "' + name + r'",\n(.*?)\n\}\)', s, re.S)
    assert m, name
    return m.group(1)
def title(body):
    return re.search(r'title = "([^"]*)"', body).group(1).replace("\\\\", "\\")
small, toast = rule("reaper-steam-small-windows"), rule("reaper-steam-toasts")
assert 'class = "^steam$"' in small and 'class = "^steam$"' in toast and "float = true" in small
r = title(small)
for t in ("Friends List", "Steam Settings", "Properties - Hades", "Install - Celeste", "Steam - News (1 of 3)"):
    assert re.match(r, t), t
for t in ("Steam", "Hades", "Friends List - Chat"):
    assert not re.match(r, t), t
r = title(toast)
assert re.match(r, "notificationtoasts_17_desktop") and not re.match(r, "Steam")
assert "no_initial_focus = true" in toast and "pin = true" in toast
PY
# Default apps: links and PDFs in Firefox, folders in Thunar, pictures in imv,
# songs and videos in mpv, text in Mousepad; each one from the Everyday pack.
python3 - $d/mimeapps.list $I/plan.py <<'PY' && grep -q 'reaper-os/xdg/mimeapps.list' $d/PKGBUILD && grep -q "'mimeapps.list'" $d/PKGBUILD \
  && ok "default apps: a link, a folder, a picture, a song and a text file each open somewhere" || bad "default apps"
import configparser, re, sys
c = configparser.ConfigParser(interpolation=None, delimiters=("=",)); c.optionxform = str
c.read(sys.argv[1])
d = c["Default Applications"]
first = lambda m: d[m].split(";")[0]
assert first("x-scheme-handler/https") == "firefox.desktop" and first("inode/directory") == "thunar.desktop"
assert first("image/png") == "imv.desktop" and first("video/mp4") == "mpv.desktop" and first("text/plain") == "org.xfce.mousepad.desktop"
assert all(v.endswith(";") for v in d.values())
plan = open(sys.argv[2]).read()
every = re.search(r'"everyday": \[(.*?)\]', plan, re.S).group(1)
for p in ("firefox", "thunar", "imv", "mpv", "mousepad", "xarchiver"):
    assert f'"{p}"' in every, p
PY
# How full the battery charges: Settings > Power, a root helper that takes only
# 60, 80 or 100 (tests/test-settings.sh), polkit for the person at the computer.
python3 - $d/org.reaperos.battery-limit.policy <<'PY' && grep -q "exec pkexec /usr/lib/reaper-os/reaper-battery-limit restore" $d/hyprland.lua \
  && grep -q 'install -Dm755 reaper-battery-limit "$pkgdir/usr/lib/reaper-os/reaper-battery-limit"' $d/PKGBUILD \
  && grep -q 'usr/share/polkit-1/actions/org.reaperos.battery-limit.policy' $d/PKGBUILD \
  && grep -q '\["power", "Power"\]' $q/SettingsPanel.qml && grep -q '"reaper-settings", "battery"' $q/SettingsWindow.qml \
  && ok "battery limit: Settings > Power, through polkit, kept after a restart" || bad "battery limit"
import sys, xml.etree.ElementTree as ET
a = ET.parse(sys.argv[1]).getroot().find("action[@id='org.reaperos.battery-limit']")
d = a.find("defaults")
assert d.findtext("allow_active") == "yes" and d.findtext("allow_any") == "no" and d.findtext("allow_inactive") == "no"
assert a.find("annotate[@key='org.freedesktop.policykit.exec.path']").text == "/usr/lib/reaper-os/reaper-battery-limit"
PY
# Apps set to start at sign-in: systemd's autostart target, started only once
# the session's display is in the user manager's environment.
grep -qF "systemctl --user import-environment WAYLAND_DISPLAY DISPLAY XDG_CURRENT_DESKTOP XDG_CONFIG_DIRS; exec systemctl --user start xdg-desktop-autostart.target" $d/hyprland.lua \
  && ok "apps set to start at sign-in start, after the session is known" || bad "autostart"
# Idle times: Settings > Power writes ~/.config/reaper-os/idle, reaper-idle builds
# hypridle's rules from it and starts again (both run in tests/test-settings.sh).
grep -q '"reaper-settings", "idle"' $q/SettingsWindow.qml && grep -q 'reaper-idle restart' $d/reaper-settings \
  && grep -q 'sleep-plugged) on_battery || go_to_sleep' $d/reaper-idle \
  && grep -q '"lock-stepper"' $q/SettingsPanel.qml && grep -q '"plugged-stepper"' $q/SettingsPanel.qml \
  && ok "idle: lock, screen off and sleep times set from Settings > Power" || bad "idle times"
grep -q 'hide_on_key_press = \$on' $d/reaper-settings && grep -q '"hide-toggle"' $q/SettingsPanel.qml \
  && grep -q '"pointer-hide"' $q/SettingsWindow.qml \
  && ok "mouse: the pointer can hide while you type" || bad "pointer hiding"

# The time: Settings > Time moves the time zone and the hardware clock through
# timedated (tests/test-settings.sh), and every clock on the desktop follows
# Look's 12 or 24 hours: no clock is left with a fixed format.
python3 - $q <<'PY' && grep -q '"reaper-settings", "time"' $q/SettingsWindow.qml && grep -q 'timedatectl set-timezone' $d/reaper-settings \
  && ok "time: the zone, the hardware clock for Windows, and 12 or 24 hours on every clock" || bad "time"
import pathlib, re, sys
q = pathlib.Path(sys.argv[1])
assert '["time", "Time"]' in (q / "SettingsPanel.qml").read_text()
look = (q / "Look.qml").read_text()
assert 'k === "clock") look.clock12 = v === "12"' in look and '"clock " + (clock12 ? "12" : "24")' in look
for f in q.glob("*.qml"):
    for line in f.read_text().splitlines():
        if re.search(r'"(hh|HH):mm"', line):
            assert "clock12" in line or "timeFormat" in line, f"{f.name}: {line.strip()}"
for f, use in (("Bar.qml", "timeFormat: Look.timeFormat"), ("Dashboard.qml", "clock12: Look.clock12"),
               ("Notes.qml", "timeFormat: Look.timeFormat"), ("LockScreen.qml", "clock12: Look.clock12")):
    assert use in (q / f).read_text(), f
PY
# Games: adaptive sync in fullscreen by default; tearing only when asked, only
# for the game in front, and off again when it leaves.
gwin steam_app_570 2 >/dev/null; : > "$gm/log"
( HOME=$gm XDG_CONFIG_HOME=$gm/.config XDG_STATE_HOME=$gm PATH=$gm:$PATH sh $d/reaper-game on && ! grep -q immediate "$gm/log" \
  && mkdir -p "$gm/.config/reaper-os" && printf 'font pixel\ntearing on\n' > "$gm/.config/reaper-os/look" && : > "$gm/log" \
  && HOME=$gm XDG_CONFIG_HOME=$gm/.config XDG_STATE_HOME=$gm PATH=$gm:$PATH sh $d/reaper-game on && HOME=$gm XDG_CONFIG_HOME=$gm/.config XDG_STATE_HOME=$gm PATH=$gm:$PATH sh $d/reaper-game off \
  && grep -q 'general = { allow_tearing = true }' "$gm/log" \
  && grep -q "set_prop({ window = 'active', prop = 'immediate', value = '1' })" "$gm/log" \
  && [[ $(grep -n 'allow_tearing = false' "$gm/log" | cut -d: -f1) -gt $(grep -n 'allow_tearing = true' "$gm/log" | cut -d: -f1) ]] \
  && grep -q '^        vrr = 3,' $d/hyprland.lua && grep -q '^        allow_tearing = false,' $d/hyprland.lua \
  && grep -q '"sync " + (sync ? "on" : "off"), "tearing " + (tearing ? "on" : "off")' $q/Look.qml \
  && grep -q 'misc = { vrr = " + (sync ? 3 : 0)' $q/Look.qml \
  && grep -q 'sync: Look.sync, tearing: Look.tearing' $q/SettingsWindow.qml \
  && grep -q 'onToggled: w.lookSet("tearing", !on)' $q/SettingsPanel.qml && grep -q 'onToggled: w.lookSet("sync", !on)' $q/SettingsPanel.qml ) \
  && ok "games: adaptive sync in fullscreen, tearing only when asked and only for the game" || bad "game sync and tearing"
rm -rf "$gm"
# The website shows the desktop's own art, and its script parses.
same=1
for d in scene scene-day scene-dusk scene-dawn; do
    diff -rq packages/reaper-os-desktop/$d site/assets/$d >/dev/null 2>&1 || same=0
done
diff -q packages/reaper-os-desktop/lock/font.png site/assets/font.png >/dev/null 2>&1 || same=0
[ "$same" = 1 ] && node --check site/hill.js 2>/dev/null \
    && grep -q 'data-follow="x"' site/index.html && grep -q 'prefers-reduced-motion' site/hill.js \
    && grep -q 'data-pixel="MADE FOR YOUR LAPTOP"' site/index.html && ! grep -q 'coming next' site/index.html \
    && [ -f site/shots/busy-dec22.png ] && [ -f site/shots/lock-keys-dec22.png ] && grep -q 'src="shots/busy-dec22.png"' site/index.html \
    && grep -q '<ol class="steps">' site/index.html && grep -q 'Turn Secure Boot off' site/index.html && grep -q 'ol.steps li::before' site/style.css \
    && python3 -c "import json;json.load(open('site/vercel.json'))" \
    && ok "website: the living hill from the desktop's own scenes; run art/site-assets.sh after changing them" || bad "website"
exit $fail
