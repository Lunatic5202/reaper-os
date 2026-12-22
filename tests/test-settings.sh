#!/usr/bin/env bash
# reaper-settings against stand-ins for nmcli, bluetoothctl and hyprctl:
# what it reads, the password going over stdin, what it saves, and what it refuses.
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
S="$here/packages/reaper-os-desktop/reaper-settings"
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
mkdir -p "$t/bin"
cat >"$t/bin/nmcli" <<'EOF'
#!/bin/bash
case "$*" in
  "-t -f TYPE device") printf 'ethernet\nwifi\n' ;;
  "-t -f WIFI general") echo enabled ;;
  *"NAME,TYPE,ACTIVE connection show"*) cat "$VPNS" 2>/dev/null || true ;;
  *"connection import type"*) echo "nmcli $*" >>"$LOG"; f=${*##* }; n=$(basename "$f"); printf '%s:%s:no\n' "${n%.*}" "$( [ "${f##*.}" = conf ] && echo wireguard || echo vpn )" >>"$VPNS" ;;
  *"802-11-wireless.ssid connection show"*) echo Reaper-box ;;
  *"802-11-wireless-security.psk connection show"*) echo "ash and ember" ;;
  *"device wifi hotspot"*) echo "nmcli $*" >>"$LOG"; printf 'Reaper hotspot:802-11-wireless:yes\n' >>"$VPNS" ;;
  *"NAME,TYPE connection show"*) printf 'Home\\:Net:802-11-wireless\nWired:802-3-ethernet\nCafe:802-11-wireless\n' ;;
  *"device wifi list"*) printf '*:70:WPA2:Home\\:Net\n :82:WPA2:Home\\:Net\n :40::Cafe\n :55:WPA2 802.1X:Uni\n :30:WPA3:Crypt\n :20:WPA2:\n' ;;
  *"--ask device wifi connect"*) read -r p; echo "argv: $*" >>"$LOG"; [ "$p" = "bone dust" ] || { echo "Error: Secrets were required, but not provided." >&2; exit 4; } ;;
  *) echo "nmcli $*" >>"$LOG" ;;
esac
EOF
cat >"$t/bin/bluetoothctl" <<'EOF'
#!/bin/bash
case "$*" in
  show) printf 'Controller 00:11:22:33:44:55 (public)\n\tPowered: %s\n' "${BTPOWER:-yes}" ;;
  "devices Paired") printf 'Device AA:BB:CC:DD:EE:01 Buds\n' ;;
  "devices Connected") printf 'Device AA:BB:CC:DD:EE:01 Buds\n' ;;
  devices) printf 'Device AA:BB:CC:DD:EE:01 Buds\nDevice 11:22:33:44:55:66 11-22-33-44-55-66\nDevice 11:22:33:44:55:77 Bell\n' ;;
  "info AA:BB:CC:DD:EE:01") printf '\tIcon: audio-headset\n' ;;
  *pair*) echo "Pairing successful" ;;
  *connect*) echo "Connection successful" ;;
  *) echo "bt $*" >>"$LOG" ;;
esac
EOF
printf '#!/bin/bash\necho "hyprctl $*" >>"$LOG"; echo ok\n' >"$t/bin/hyprctl"
# rfkill over a file of "type soft hard" lines.
cat >"$t/bin/rfkill" <<'EOF'
#!/bin/bash
echo "rfkill $*" >>"$LOG"
case "$*" in
  "-n -o SOFT,HARD") awk '{ print $2, $3 }' "$RF" ;;
  "block all") awk '{ $2 = "blocked"; print }' "$RF" >"$RF.n" && mv "$RF.n" "$RF" ;;
  "unblock all") awk '{ $2 = "unblocked"; print }' "$RF" >"$RF.n" && mv "$RF.n" "$RF" ;;
  "block "*|"unblock "*) awk -v t="$2" -v w="$1" '$1 == t { $2 = (w == "block" ? "blocked" : "unblocked") } { print }' "$RF" >"$RF.n" && mv "$RF.n" "$RF" ;;
esac
EOF
chmod +x "$t/bin/"*
export PATH="$t/bin:$PATH" HOME="$t/home" XDG_CONFIG_HOME="$t/home/.config" LOG="$t/log" VPNS="$t/vpns" RF="$t/rf" XDG_RUNTIME_DIR="$t/run"
: >"$LOG"
tab=$(printf '\t')
fail() { echo "FAIL: $*" >&2; exit 1; }

w=$(bash "$S" wifi)
[ "$(sed -n 1p <<<"$w")" = "radio${tab}on" ] || fail "radio line: $w"
grep -qx "net${tab}1${tab}82${tab}1${tab}1${tab}0${tab}Home:Net" <<<"$w" || fail "the network in use, strongest, colon kept: $w"
[ "$(sed -n 2p <<<"$w" | cut -f7)" = "Home:Net" ] || fail "in use first"
grep -qx "net${tab}0${tab}55${tab}1${tab}0${tab}1${tab}Uni" <<<"$w" || fail "work network marked"
grep -qx "net${tab}0${tab}40${tab}0${tab}1${tab}0${tab}Cafe" <<<"$w" || fail "open saved network"
[ "$(grep -c '^net' <<<"$w")" = 4 ] || fail "duplicates and hidden networks left out: $w"

[ "$(printf 'wrong\n' | bash "$S" wifi-join Crypt)" = "fail${tab}wrong password" ] || fail "a wrong password says so"
grep -q 'connection delete id Crypt' "$LOG" || fail "a failed join leaves no half profile"
[ "$(printf 'bone dust\n' | bash "$S" wifi-join Crypt)" = ok ] || fail "joining with the password"
! grep -q 'bone dust' "$LOG" || fail "the password never goes on a command line"
[ "$(bash "$S" wifi-join Cafe </dev/null)" = ok ] && grep -q 'connection up id Cafe' "$LOG" || fail "a saved network comes up by name"

# VPNs: the ones NetworkManager keeps, and the files in Downloads not added yet.
printf 'Office:wireguard:yes\nHome\\:VPN:vpn:no\n' >"$VPNS"
mkdir -p "$HOME/Downloads"
printf '[Interface]\nPrivateKey = x\nAddress = 10.0.0.2/32\n[Peer]\n' >"$HOME/Downloads/my laptop (2).conf"
printf '[Interface]\nPrivateKey = y\n' >"$HOME/Downloads/Office.conf"
printf 'just some settings\n' >"$HOME/Downloads/app.conf"
w=$(bash "$S" wifi)
grep -qx "vpn${tab}1${tab}wireguard${tab}Office" <<<"$w" || fail "a WireGuard VPN that's on: $w"
grep -qx "vpn${tab}0${tab}vpn${tab}Home:VPN" <<<"$w" || fail "another VPN, off, colon kept: $w"
grep -qx "vpnfile${tab}wireguard${tab}$HOME/Downloads/my laptop (2).conf" <<<"$w" || fail "a WireGuard file in Downloads: $w"
! grep -q 'Office.conf\|app.conf' <<<"$w" || fail "an added VPN's file and a file that isn't one stay out: $w"
[ "$(bash "$S" vpns)" = "vpn${tab}1${tab}wireguard${tab}Office
vpn${tab}0${tab}vpn${tab}Home:VPN" ] || fail "vpns lists just the VPNs: $(bash "$S" vpns)"
[ "$(bash "$S" vpn-add "$HOME/Downloads/my laptop (2).conf")" = ok ] || fail "adding a VPN file"
grep -q 'connection import type wireguard file .*/my-laptop--2-.conf' "$LOG" || fail "the file is added under a plain name: $(cat "$LOG")"
grep -q 'connection modify id my-laptop--2- connection.autoconnect no' "$LOG" && grep -q 'connection down id my-laptop--2-' "$LOG" \
  || fail "a new VPN is added switched off"
! bash "$S" wifi | grep -q '^vpnfile' || fail "an added file isn't offered again"
printf '[Interface]\nPrivateKey = z\n' >"$t/elsewhere.conf"
[ "$(bash "$S" vpn-add "$t/elsewhere.conf")" = "fail${tab}only a file in Downloads" ] || fail "only Downloads"
[ "$(bash "$S" vpn-add "$HOME/Downloads/app.conf")" = "fail${tab}that isn't a WireGuard or OpenVPN file" ] || fail "not a VPN file"
[ "$(bash "$S" vpn-up Office)" = ok ] && grep -q 'connection up id Office' "$LOG" || fail "switch a VPN on"
[ "$(bash "$S" vpn-down 'Home:VPN')" = ok ] && grep -q 'connection down id Home:VPN' "$LOG" || fail "switch a VPN off"
[ "$(bash "$S" vpn-forget Cafe)" = "fail${tab}no VPN by that name" ] || fail "vpn-forget only forgets VPNs"
[ "$(bash "$S" vpn-forget Office)" = ok ] && grep -q 'connection delete id Office' "$LOG" || fail "forget a VPN"
rm -f "$VPNS"

# The hotspot: made once with a name of its own, then the same profile each time.
[ "$(bash "$S" hotspot)" = "hotspot${tab}off${tab}${tab}" ] || fail "no hotspot yet: $(bash "$S" hotspot)"
[ "$(bash "$S" hotspot-on)" = ok ] || fail "hotspot on"
grep -q "device wifi hotspot con-name Reaper hotspot ssid Reaper-" "$LOG" && grep -q 'connection modify id Reaper hotspot connection.autoconnect no' "$LOG" \
  || fail "a new hotspot is made, and only starts when asked: $(cat "$LOG")"
[ "$(bash "$S" hotspot)" = "hotspot${tab}on${tab}Reaper-box${tab}ash and ember" ] || fail "the hotspot's name and password: $(bash "$S" hotspot)"
: >"$LOG"; [ "$(bash "$S" hotspot-on)" = ok ] && grep -q 'connection up id Reaper hotspot' "$LOG" && ! grep -q 'device wifi hotspot' "$LOG" || fail "the same hotspot again"
[ "$(bash "$S" hotspot-off)" = ok ] && grep -q 'connection down id Reaper hotspot' "$LOG" || fail "hotspot off"
! bash "$S" vpns | grep -q hotspot || fail "the hotspot isn't a VPN"
# Airplane mode: every radio off, and Bluetooth back only if it was on.
: >"$RF"; [ "$(bash "$S" airplane)" = "airplane${tab}none" ] || fail "no radios: $(bash "$S" airplane)"
printf 'wlan unblocked unblocked\nbluetooth unblocked unblocked\n' >"$RF"
[ "$(bash "$S" airplane)" = "airplane${tab}off" ] || fail "radios on: $(bash "$S" airplane)"
[ "$(bash "$S" airplane on)" = ok ] && [ "$(bash "$S" airplane)" = "airplane${tab}on" ] || fail "airplane on: $(cat "$RF")"
[ "$(bash "$S" airplane off)" = ok ] && ! grep -q ' blocked ' "$RF" || fail "airplane off brings Bluetooth back when it was on: $(cat "$RF")"
printf 'wlan unblocked unblocked\nbluetooth blocked unblocked\n' >"$RF"
[ "$(bash "$S" airplane)" = "airplane${tab}off" ] || fail "Wi-Fi still on is not airplane mode"
[ "$(BTPOWER=no bash "$S" airplane toggle)" = ok ] && [ "$(bash "$S" airplane)" = "airplane${tab}on" ] || fail "toggle on"
[ "$(bash "$S" airplane toggle)" = ok ] && grep -q '^wlan unblocked' "$RF" && grep -q '^bluetooth blocked' "$RF" \
  || fail "Bluetooth that was off stays off after airplane mode: $(cat "$RF")"
printf 'wlan unblocked blocked\n' >"$RF"; [ "$(bash "$S" airplane)" = "airplane${tab}on" ] || fail "a switch on the side counts"
case "$(bash "$S" airplane sideways || true)" in fail*) ;; *) fail "airplane takes on, off or toggle" ;; esac
rm -f "$VPNS"

b=$(bash "$S" bt)
grep -qx "dev${tab}AA:BB:CC:DD:EE:01${tab}1${tab}1${tab}audio-headset${tab}Buds" <<<"$b" || fail "paired device: $b"
grep -qx "dev${tab}11:22:33:44:55:77${tab}0${tab}0${tab}${tab}Bell" <<<"$b" || fail "new device: $b"
! grep -q '11-22-33' <<<"$b" || fail "nameless devices left out"
[ "$(bash "$S" bt-pair 11:22:33:44:55:77)" = ok ] && grep -q 'bt trust 11:22:33:44:55:77' "$LOG" || fail "pairing trusts it"
[ "$(bash "$S" bt-pair 'x; rm -rf /')" = "fail${tab}which device?" ] || fail "bad address refused"

[ "$(bash "$S" screen DP-1 2560x1440@143.97 auto-right 1.25 1 1)" = ok ] || fail "screen try"
[ ! -e "$XDG_CONFIG_HOME/reaper-os/settings.lua" ] || fail "a try isn't saved"
bash "$S" screen DP-1 2560x1440@143.97 auto-right 1.25 1 1 save >/dev/null
bash "$S" screen DP-10 preferred auto 1 0 1 save >/dev/null
bash "$S" screen DP-1 1920x1080 0x0 1 0 1 save >/dev/null
bash "$S" keyboard us,de save >/dev/null
c="$XDG_CONFIG_HOME/reaper-os/settings.lua"
[ "$(grep -c -- '-- screen DP-1$' "$c")" = 1 ] && grep -qF 'mode = "1920x1080"' "$c" || fail "a screen's line is replaced, not added: $(cat "$c")"
grep -q -- '-- screen DP-10$' "$c" || fail "DP-10 kept apart from DP-1"
grep -qF 'kb_layout = "us,de", kb_variant = "", kb_options = "grp:alt_shift_toggle"' "$c" || fail "keyboard saved"
grep -qF "hyprctl eval hl.monitor({ output = \"DP-1\", mode = \"2560x1440@143.97\", position = \"auto-right\", scale = \"1.25\", transform = 1 })" "$LOG" || fail "live screen change"
for bad in 'DP-1"; os.exit() --' ; do
    [ "$(bash "$S" screen "$bad" preferred auto 1 0 1)" = "fail${tab}which screen?" ] || fail "odd screen name refused"
done
[ "$(bash "$S" screen HDMI-A-1 preferred mirror:eDP-1 1 0 1 save)" = ok ] \
  && grep -qF 'hl.monitor({ output = "HDMI-A-1", mode = "preferred", position = "auto", scale = "1", transform = 0, mirror = "eDP-1" }) -- screen HDMI-A-1' "$c" || fail "mirror a screen"
[ "$(bash "$S" screen HDMI-A-1 preferred mirror:HDMI-A-1 1 0 1)" = "fail${tab}a screen can't show itself" ] || fail "no mirror of itself"
[ "$(bash "$S" screen HDMI-A-1 preferred 'mirror:eDP-1" })' 1 0 1)" = "fail${tab}that place isn't one" ] || fail "odd mirror refused"
[ "$(bash "$S" screen DP-1 preferred auto 1 0 0 save)" = ok ] && grep -qF 'hl.monitor({ output = "DP-1", disabled = true }) -- screen DP-1' "$c" || fail "switch a screen off"
[ "$(bash "$S" keyboard 'us"')" = "fail${tab}those aren't layouts" ] || fail "odd layout refused"
[ "$(bash "$S" keyboard us,de,fr,ru,in)" = "fail${tab}those aren't layouts" ] || fail "four layouts at most"
if [ -r /usr/share/X11/xkb/rules/base.lst ]; then
    bash "$S" keyboard-layouts | grep -qx "layout${tab}de${tab}German" || fail "layout names from xkeyboard-config"
fi
# About: Reaper OS's own name on the whole OS, the host's under just the rice.
r="$t/root"; mkdir -p "$r/etc/reaper-os"
printf 'NAME="Reaper OS"\nVERSION="0.1 (Ashfall)"\n' > "$r/etc/reaper-os/os-release"; cp "$r/etc/reaper-os/os-release" "$r/etc/os-release"
printf '#!/bin/bash\necho "Hyprland 0.57.1 built from branch main"\n' >"$t/bin/hyprctl"
printf '#!/bin/bash\necho "reaper-os-desktop 0.32.0-1"\n' >"$t/bin/pacman"; chmod +x "$t/bin/pacman"
a=$(REAPER_ROOT="$r" bash "$S" about)
grep -qx "name${tab}Reaper OS" <<<"$a" && grep -qx "version${tab}0.1 Ashfall" <<<"$a" && grep -qx "kind${tab}os" <<<"$a" \
  && grep -qx "desktop${tab}Hyprland 0.57.1" <<<"$a" && grep -qx "shell${tab}0.32.0-1" <<<"$a" || fail "about on Reaper OS: $a"
rm -r "$r/etc/reaper-os"; printf 'NAME="Fedora Linux"\nVERSION="42 (Workstation Edition)"\n' > "$r/etc/os-release"
a=$(REAPER_ROOT="$r" bash "$S" about)
grep -qx "name${tab}Fedora Linux" <<<"$a" && grep -qx "kind${tab}rice" <<<"$a" || fail "about under just the rice: $a"
# The pointer: defaults, then what was saved; the touchpad found by name.
p=$(bash "$S" pointer)
[ "$p" = "$(printf 'speed\t0\nnatural\t1\ntap\t1\ntouchpad\t0\nhide\t0\nenabled\t1')" ] || fail "pointer defaults: $p"
[ "$(bash "$S" pointer -0.5 0 1 save)" = ok ] || fail "pointer set"
grep -qF 'hl.config({ input = { sensitivity = -0.5, touchpad = { natural_scroll = false, tap_to_click = true } } }) -- pointer' "$XDG_CONFIG_HOME/reaper-os/settings.lua" || fail "pointer saved"
grep -q 'kb_layout = "us,de"' "$XDG_CONFIG_HOME/reaper-os/settings.lua" || fail "the keyboard line kept beside it"
printf '#!/bin/bash\necho "hyprctl $*" >>"$LOG"; [ "$1" = devices ] && printf "mice:\\n\\tMouse at 0x1:\\n\\t\\tsynps/2-synaptics-touchpad\\n"; echo ok\n' >"$t/bin/hyprctl"
p=$(bash "$S" pointer)
[ "$p" = "$(printf 'speed\t-0.5\nnatural\t0\ntap\t1\ntouchpad\t1\nhide\t0\nenabled\t1')" ] || fail "pointer read back: $p"
# The touchpad off and on: every touchpad by its own name, not the mouse,
# and only until sign-out (a file in the runtime directory).
printf '#!/bin/bash\necho "hyprctl $*" >>"$LOG"; [ "$1" = devices ] && printf "mice:\\n\\tMouse at 0x1:\\n\\t\\tsynps/2-synaptics-touchpad\\n\\t\\t\\tdefault speed: 0\\n\\tMouse at 0x2:\\n\\t\\tlogitech-usb-receiver\\nkeyboards:\\n\\tKeyboard at 0x3:\\n\\t\\ttouchpad-hotkeys\\n"; echo ok\n' >"$t/bin/hyprctl"
printf '#!/bin/bash\necho "qs $*" >>"$LOG"\n' >"$t/bin/qs"; chmod +x "$t/bin/qs"
[ "$(bash "$S" touchpad)" = "touchpad${tab}on" ] || fail "touchpad on at first: $(bash "$S" touchpad)"
: >"$LOG"; [ "$(bash "$S" touchpad toggle)" = ok ] && [ "$(bash "$S" touchpad)" = "touchpad${tab}off" ] || fail "touchpad toggle off"
grep -qF "hyprctl eval hl.device({ name = 'synps/2-synaptics-touchpad', enabled = false })" "$LOG" || fail "the touchpad switched off by name: $(cat "$LOG")"
! grep -q 'logitech\|hotkeys' "$LOG" || fail "only the touchpad, not the mouse or a keyboard: $(cat "$LOG")"
grep -q 'qs .*ipc call osd touchpad false' "$LOG" || fail "the popup told"
[ -e "$XDG_RUNTIME_DIR/reaper-os-touchpad-off" ] && [ ! -e "$XDG_CONFIG_HOME/reaper-os/touchpad" ] || fail "off only until sign-out"
bash "$S" pointer | grep -qx "enabled${tab}0" || fail "Settings sees it off"
[ "$(bash "$S" touchpad on)" = ok ] && [ "$(bash "$S" touchpad)" = "touchpad${tab}on" ] && grep -qF "enabled = true" "$LOG" || fail "touchpad on"
case "$(bash "$S" touchpad sideways || true)" in fail*) ;; *) fail "touchpad takes on, off or toggle" ;; esac
printf '#!/bin/bash\necho "hyprctl $*" >>"$LOG"; echo ok\n' >"$t/bin/hyprctl"
[ "$(bash "$S" touchpad)" = "touchpad${tab}none" ] || fail "no touchpad: $(bash "$S" touchpad)"
case "$(bash "$S" touchpad off || true)" in fail*) ;; *) fail "no touchpad to switch off" ;; esac
# rfkill over a file of "type soft hard" lines.
cat >"$t/bin/rfkill" <<'EOF'
#!/bin/bash
echo "rfkill $*" >>"$LOG"
case "$*" in
  "-n -o SOFT,HARD") awk '{ print $2, $3 }' "$RF" ;;
  "block all") awk '{ $2 = "blocked"; print }' "$RF" >"$RF.n" && mv "$RF.n" "$RF" ;;
  "unblock all") awk '{ $2 = "unblocked"; print }' "$RF" >"$RF.n" && mv "$RF.n" "$RF" ;;
  "block "*|"unblock "*) awk -v t="$2" -v w="$1" '$1 == t { $2 = (w == "block" ? "blocked" : "unblocked") } { print }' "$RF" >"$RF.n" && mv "$RF.n" "$RF" ;;
esac
EOF
[ "$(bash "$S" pointer 3 1 1)" = "fail${tab}speed is -1 to 1 in quarter steps" ] || fail "odd speed refused"
[ "$(bash "$S" pointer 0 yes 1)" = "fail${tab}natural scrolling and tapping are 0 or 1" ] || fail "odd switch refused"
[ "$(bash "$S" pointer-hide 1 save)" = ok ] && grep -qF 'hl.config({ cursor = { hide_on_key_press = true } }) -- hide' "$XDG_CONFIG_HOME/reaper-os/settings.lua" || fail "hide while typing saved"
[ "$(bash "$S" pointer | grep "^hide")" = "hide${tab}1" ] || fail "hide while typing read back"
[ "$(bash "$S" pointer-hide 0 save)" = ok ] && [ "$(grep -c ' -- hide$' "$XDG_CONFIG_HOME/reaper-os/settings.lua")" = 1 ] && [ "$(bash "$S" pointer | grep "^hide")" = "hide${tab}0" ] || fail "hide while typing off again, one line"
[ "$(bash "$S" pointer-hide yes)" = "fail${tab}0 or 1" ] || fail "odd hide refused"
# Typing: normal and Num Lock off until set; a held key's speed and Num Lock
# applied at once, kept beside the other lines and read back.
[ "$(bash "$S" keys)" = "$(printf 'repeat\tnormal\nnumlock\t0')" ] || fail "keys defaults"
[ "$(bash "$S" keys fast 1 save)" = ok ] || fail "keys set"
grep -qF 'hyprctl eval hl.config({ input = { repeat_rate = 40, repeat_delay = 300, numlock_by_default = true } })' "$LOG" || fail "keys live"
grep -qF 'numlock_by_default = true } }) -- keys' "$XDG_CONFIG_HOME/reaper-os/settings.lua" && grep -q ' -- pointer$' "$XDG_CONFIG_HOME/reaper-os/settings.lua" || fail "keys saved beside the pointer"
[ "$(bash "$S" keys)" = "$(printf 'repeat\tfast\nnumlock\t1')" ] || fail "keys read back"
[ "$(bash "$S" keys slow 0 save)" = ok ] && [ "$(bash "$S" keys)" = "$(printf 'repeat\tslow\nnumlock\t0')" ] || fail "keys slow"
[ "$(grep -c ' -- keys$' "$XDG_CONFIG_HOME/reaper-os/settings.lua")" = 1 ] || fail "one keys line"
[ "$(bash "$S" keys quick 1)" = "fail${tab}repeat is slow, normal or fast" ] || fail "odd repeat refused"
# The battery: none on a desktop; on a laptop, how full it charges, set
# through pkexec and the root helper, which writes only the thresholds.
[ "$(REAPER_SYSROOT=$t/none bash "$S" battery)" = "$(printf 'battery\t0\nlimitable\t0\nlimit\t100\nhealth\t-1\ncycles\t-1')" ] || fail "no battery"
bs=$t/bsys; mkdir -p "$bs/sys/class/power_supply/BAT0" "$bs/etc"
[ "$(REAPER_SYSROOT=$bs bash "$S" battery)" = "$(printf 'battery\t1\nlimitable\t0\nlimit\t100\nhealth\t-1\ncycles\t-1')" ] || fail "a battery that can't be limited"
[ "$(REAPER_SYSROOT=$bs bash "$S" battery 80)" = "fail${tab}this battery can't be limited" ] || fail "refused without thresholds"
echo 100 > "$bs/sys/class/power_supply/BAT0/charge_control_end_threshold"
echo 0 > "$bs/sys/class/power_supply/BAT0/charge_control_start_threshold"
printf '#!/bin/bash\necho "pkexec $*" >>"$LOG"; [ "$1" = /usr/lib/reaper-os/reaper-battery-limit ] && REAPER_SYSROOT=%s exec sh %s "$2"\n' "$bs" "$(dirname "$S")/reaper-battery-limit" >"$t/bin/pkexec"; chmod +x "$t/bin/pkexec"
[ "$(REAPER_SYSROOT=$bs bash "$S" battery 80)" = ok ] || fail "limit set"
grep -qx 'pkexec /usr/lib/reaper-os/reaper-battery-limit 80' "$LOG" || fail "through pkexec"
[ "$(cat "$bs/sys/class/power_supply/BAT0/charge_control_end_threshold")" = 80 ] && [ "$(cat "$bs/sys/class/power_supply/BAT0/charge_control_start_threshold")" = 75 ] || fail "thresholds written"
[ "$(REAPER_SYSROOT=$bs bash "$S" battery)" = "$(printf 'battery\t1\nlimitable\t1\nlimit\t80\nhealth\t-1\ncycles\t-1')" ] || fail "limit read back"
# Its health: what it holds now against new, in energy or in charge.
echo 41600000 > "$bs/sys/class/power_supply/BAT0/energy_full"; echo 52000000 > "$bs/sys/class/power_supply/BAT0/energy_full_design"; echo 312 > "$bs/sys/class/power_supply/BAT0/cycle_count"
REAPER_SYSROOT=$bs bash "$S" battery | grep -qx "health${tab}80" && REAPER_SYSROOT=$bs bash "$S" battery | grep -qx "cycles${tab}312" || fail "health from energy: $(REAPER_SYSROOT=$bs bash "$S" battery)"
rm "$bs/sys/class/power_supply/BAT0/energy_full"*; echo 0 > "$bs/sys/class/power_supply/BAT0/cycle_count"
echo 4500000 > "$bs/sys/class/power_supply/BAT0/charge_full"; echo 5000000 > "$bs/sys/class/power_supply/BAT0/charge_full_design"
REAPER_SYSROOT=$bs bash "$S" battery | grep -qx "health${tab}90" && REAPER_SYSROOT=$bs bash "$S" battery | grep -qx "cycles${tab}-1" || fail "health from charge, no count: $(REAPER_SYSROOT=$bs bash "$S" battery)"
echo 0 > "$bs/sys/class/power_supply/BAT0/charge_full_design"
REAPER_SYSROOT=$bs bash "$S" battery | grep -qx "health${tab}-1" || fail "a design of nothing is unknown"
rm "$bs/sys/class/power_supply/BAT0/charge_full"* "$bs/sys/class/power_supply/BAT0/cycle_count"
echo 100 > "$bs/sys/class/power_supply/BAT0/charge_control_end_threshold"   # a laptop that forgets at boot
REAPER_SYSROOT=$bs sh "$(dirname "$S")/reaper-battery-limit" restore && [ "$(cat "$bs/sys/class/power_supply/BAT0/charge_control_end_threshold")" = 80 ] || fail "restored"
[ "$(REAPER_SYSROOT=$bs bash "$S" battery 100)" = ok ] && [ "$(cat "$bs/sys/class/power_supply/BAT0/charge_control_start_threshold")" = 0 ] || fail "back to full"
[ "$(REAPER_SYSROOT=$bs bash "$S" battery 75)" = "fail${tab}the limit is 60, 80 or 100" ] || fail "odd limit refused"
! REAPER_SYSROOT=$bs sh "$(dirname "$S")/reaper-battery-limit" '100; reboot' 2>/dev/null || fail "helper refuses anything else"

# The time: the zone and the hardware clock through timedatectl, any zone
# reaper-settings can find in zoneinfo and nothing else.
cat >"$t/bin/timedatectl" <<'EOF'
#!/bin/bash
echo "timedatectl $*" >>"$LOG"
case "$*" in
  "show -p Timezone --value") cat "$T/zone" 2>/dev/null || echo Asia/Kolkata ;;
  "show -p LocalRTC --value") cat "$T/rtc" 2>/dev/null || echo no ;;
  list-timezones) printf 'Asia/Kolkata\nEurope/Paris\n' ;;
  "set-timezone "*) echo "$2" >"$T/zone" ;;
  "set-local-rtc 1") echo yes >"$T/rtc" ;;
  "set-local-rtc 0") echo no >"$T/rtc" ;;
  *) exit 1 ;;
esac
EOF
chmod +x "$t/bin/timedatectl"
zs="$t/zroot"; mkdir -p "$zs/usr/share/zoneinfo/Europe" "$zs/usr/share/zoneinfo/America/Argentina"
: >"$zs/usr/share/zoneinfo/Europe/Paris"; : >"$zs/usr/share/zoneinfo/America/Argentina/Salta"
export T="$t"
[ "$(bash "$S" time)" = "$(printf 'zone\tAsia/Kolkata\nwindows\t0')" ] || fail "the time zone now"
[ "$(bash "$S" time-zones | head -1)" = Asia/Kolkata ] || fail "zones from timedatectl"
[ "$(REAPER_SYSROOT=$zs bash "$S" time-zone Europe/Paris)" = ok ] || fail "move to Paris"
[ "$(REAPER_SYSROOT=$zs bash "$S" time-zone America/Argentina/Salta)" = ok ] || fail "a zone three deep"
[ "$(bash "$S" time | head -1)" = "zone${tab}America/Argentina/Salta" ] || fail "read back"
for bad in 'Mars/Olympus' '../../etc/passwd' 'Europe/Paris; reboot' '-h' ''; do
    [ "$(REAPER_SYSROOT=$zs bash "$S" time-zone "$bad")" = "fail${tab}no time zone called that" ] || fail "odd zone refused: $bad"
done
! grep -q 'set-timezone .*\(Mars\|passwd\|reboot\|-h\)' "$LOG" || fail "an odd zone never reaches timedatectl"
[ "$(bash "$S" time-windows 1)" = ok ] && [ "$(bash "$S" time | tail -1)" = "windows${tab}1" ] || fail "local time for Windows"
[ "$(bash "$S" time-windows yes)" = "fail${tab}0 or 1" ] || fail "odd answer refused"
# No timedated answering (a container, a broken system): the zones are the files.
mv "$t/bin/timedatectl" "$t/timedatectl.real"; printf '#!/bin/sh\nexit 1\n' >"$t/bin/timedatectl"; chmod +x "$t/bin/timedatectl"
[ "$(REAPER_SYSROOT=$zs bash "$S" time-zones)" = "$(printf 'America/Argentina/Salta\nEurope/Paris')" ] || fail "zones from zoneinfo without timedated"
mv "$t/timedatectl.real" "$t/bin/timedatectl"

# Idle times: read with defaults, set one, refused when odd, and the rules
# reaper-idle builds from them.
printf '#!/bin/sh\necho "reaper-idle $*" >>"$LOG"\n' >"$t/bin/reaper-idle"; chmod +x "$t/bin/reaper-idle"
[ "$(bash "$S" idle)" = "$(printf 'lock\t10\noff\t15\nsleep\t20\nplugged\t0\nown\t0')" ] || fail "idle defaults"
[ "$(bash "$S" idle lock 5)" = ok ] && grep -qx 'reaper-idle restart' "$LOG" || fail "lock after 5 restarts the idle rules"
[ "$(bash "$S" idle plugged 30)" = ok ] && [ "$(bash "$S" idle | sed -n '1p;4p')" = "$(printf 'lock\t5\nplugged\t30')" ] || fail "idle read back"
[ "$(bash "$S" idle off 7)" = "fail${tab}minutes: 0 (never), 1, 2, 3, 5, 10, 15, 20, 30, 45, 60 or 120" ] || fail "odd minutes refused"
[ "$(bash "$S" idle nap 5)" = "fail${tab}lock, off, sleep or plugged" ] || fail "odd idle rule refused"
[ "$(bash "$S" idle lock '5; reboot')" != ok ] || fail "idle minutes are only digits"
I="$here/packages/reaper-os-desktop/reaper-idle"
c=$(REAPER_IDLE_BASE="$here/packages/reaper-os-desktop/hypridle.conf" sh "$I" conf)
grep -B1 -q 'on-timeout = loginctl lock-session' <<<"$c" && [ "$(grep -B1 'on-timeout = loginctl lock-session' <<<"$c" | head -1)" = "    timeout = 300" ] || fail "lock after 5 minutes: $c"
[ "$(grep -B1 'on-timeout = reaper-idle dim' <<<"$c" | head -1)" = "    timeout = 270" ] || fail "dims before the lock"
[ "$(grep -B1 'on-timeout = reaper-idle sleep-plugged' <<<"$c" | head -1)" = "    timeout = 1800" ] || fail "sleep plugged in after 30"
bash "$S" idle off 0 >/dev/null && bash "$S" idle sleep 0 >/dev/null
c=$(REAPER_IDLE_BASE="$here/packages/reaper-os-desktop/hypridle.conf" sh "$I" conf)
! grep -q 'action = "off"' <<<"$c" && ! grep -q 'reaper-idle sleep$' <<<"$c" || fail "never leaves those rules out: $c"
grep -q 'ipc call reaper doze' <<<"$c" && grep -q '^general {' <<<"$c" || fail "the rest stays"
rm -f "$XDG_CONFIG_HOME/reaper-os/idle"
[ "$(REAPER_IDLE_BASE="$here/packages/reaper-os-desktop/hypridle.conf" sh "$I" conf)" = "$(cat "$here/packages/reaper-os-desktop/hypridle.conf")" ] || fail "no settings, the shipped rules as they are"
: >"$XDG_CONFIG_HOME/reaper-os/hypridle.conf"; [ "$(bash "$S" idle | tail -1)" = "own${tab}1" ] || fail "your own hypridle.conf noticed"
rm -f "$XDG_CONFIG_HOME/reaper-os/hypridle.conf"

# Your own password: passwd, through script for its terminal, stood in for by
# one that asks the way Arch's does and keeps the password in a file.
cat >"$t/bin/script" <<'EOF'
#!/bin/bash
[ "$*" = "-qfec passwd /dev/null" ] || { echo "script $*" >>"$LOG"; exit 9; }
cur=$(cat "$PWFILE")
printf 'Changing password for reaper.\r\nCurrent password: '; IFS= read -r o; printf '\r\n'
[ "$o" = "$cur" ] || { printf 'passwd: Authentication token manipulation error\r\npasswd: password unchanged\r\n'; exit 10; }
for _ in 1 2 3; do
  printf 'New password: '; IFS= read -r n; printf '\r\n'
  [ "$n" = "$cur" ] && { printf 'Password unchanged\r\n'; continue; }
  [ "${#n}" -lt 4 ] && { printf 'You must choose a longer password.\r\n'; continue; }
  printf 'Retype new password: '; IFS= read -r a; printf '\r\n'
  [ "$n" = "$a" ] || { printf 'Sorry, passwords do not match.\r\npasswd: password unchanged\r\n'; exit 10; }
  printf '%s\n' "$n" >"$PWFILE"; printf 'passwd: password updated successfully\r\n'; exit 0
done
printf 'passwd: Have exhausted maximum number of retries for service\r\n'; exit 10
EOF
chmod +x "$t/bin/script"
export PWFILE="$t/pw"; echo "bone dust" >"$PWFILE"
[ "$(printf 'bone dust\nash: and ember\n' | bash "$S" password | tail -1)" = ok ] && [ "$(cat "$PWFILE")" = "ash: and ember" ] \
    || fail "a password with a colon in it changes"
[ "$(printf 'bone dust\nnew one\n' | bash "$S" password | tail -1)" = "fail${tab}the current password isn't right" ] \
    && [ "$(cat "$PWFILE")" = "ash: and ember" ] || fail "a wrong current password changes nothing"
[ "$(printf 'ash: and ember\nab\n' | bash "$S" password | tail -1)" = "fail${tab}you must choose a longer password" ] \
    || fail "too short says so"
[ "$(printf 'ash: and ember\nash: and ember\n' | bash "$S" password | tail -1)" = "fail${tab}the new one is the same as the old one" ] \
    || fail "the same one says so"
[ "$(printf 'ash: and ember\n\n' | bash "$S" password | tail -1)" = "fail${tab}type a new password" ] || fail "an empty new one isn't sent"
! grep -q 'ash' "$LOG" 2>/dev/null || fail "no password in the log"

# Printers, through stand-ins for CUPS's own commands: one on the network
# with two jobs waiting, one over USB that's paused.
cat >"$t/bin/lpstat" <<'EOF'
#!/bin/bash
case "$*" in
  -r) [ -n "${CUPSDOWN:-}" ] && echo "scheduler is not running" || echo "scheduler is running" ;;
  -e) printf 'HP_ENVY_6000\nBrother_HL\n' ;;
  -d) cat "$HOME/.lpdef" 2>/dev/null || echo "no system default destination" ;;
  "-o HP_ENVY_6000") printf 'HP_ENVY_6000-3 reaper 1024 x\nHP_ENVY_6000-4 reaper 2048 x\n' ;;
  "-o "*) ;;
esac
EOF
cat >"$t/bin/lpoptions" <<'EOF'
#!/bin/bash
case "$1" in
  -d) echo "lpoptions $*" >>"$LOG"; echo "system default destination: $2" >"$HOME/.lpdef" ;;
  -p) case "$2" in
        HP_ENVY_6000) echo "copies=1 device-uri=ipps://HP0A1B2C.local:443/ipp/print printer-info='HP ENVY 6000 series' printer-state=3" ;;
        Brother_HL) echo "device-uri=ipp://localhost:60000/ipp/print printer-make-and-model='Brother HL-L2350DW' printer-state=5" ;;
      esac ;;
esac
EOF
printf '#!/bin/bash\necho "lp $*" >>"$LOG"; cat >>"$t/printed"\n' | sed "s#\$t#$t#" >"$t/bin/lp"
printf '#!/bin/bash\necho "cancel $*" >>"$LOG"\n' >"$t/bin/cancel"
chmod +x "$t/bin/lpstat" "$t/bin/lpoptions" "$t/bin/lp" "$t/bin/cancel"
pr=$(bash "$S" printers)
[ "$(sed -n 1p <<<"$pr")" = "printing${tab}on" ] || fail "printing on: $pr"
grep -qx "printer${tab}0${tab}ready${tab}network${tab}2${tab}http://HP0A1B2C.local/${tab}HP_ENVY_6000${tab}HP ENVY 6000 series" <<<"$pr" \
    || fail "the network printer, its jobs and its own page: $pr"
grep -qx "printer${tab}0${tab}paused${tab}usb${tab}0${tab}${tab}Brother_HL${tab}Brother HL-L2350DW" <<<"$pr" || fail "the USB one, paused: $pr"
[ "$(bash "$S" printer-default Brother_HL)" = ok ] || fail "making one yours"
bash "$S" printers | grep -q "^printer${tab}1${tab}paused${tab}usb" || fail "the default one marked"
[ "$(bash "$S" printer-default Nope)" = "fail${tab}there's no printer called that" ] || fail "an unknown printer refused"
[ "$(bash "$S" printer-test HP_ENVY_6000)" = ok ] && grep -q "If you can read this, it prints." "$t/printed" \
    && grep -q "lp -d HP_ENVY_6000 -t Reaper OS test page" "$LOG" || fail "a test page"
[ "$(bash "$S" printer-clear HP_ENVY_6000)" = ok ] && grep -q "cancel -a HP_ENVY_6000" "$LOG" || fail "clearing the jobs"
[ "$(CUPSDOWN=1 bash "$S" printers)" = "printing${tab}off" ] || fail "CUPS not answering"
mkdir -p "$t/nobin"; [ "$(PATH="$t/nobin" XDG_RUNTIME_DIR=/x "$BASH" "$S" printers)" = "printing${tab}none" ] || fail "CUPS not installed"

echo "reaper-settings: Wi-Fi, a wrong and a right password, Bluetooth, screens, keyboard, pointer, typing, battery, time, idle times, about, your password, printers, refusals"
