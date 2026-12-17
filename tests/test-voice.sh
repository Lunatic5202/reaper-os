#!/bin/bash
# reaper-settings voice: the microphone with noise and echo taken out, with
# systemctl and pactl standing in: bash tests/test-voice.sh
set -u
s="$(cd "$(dirname "$0")/.." && pwd)/packages/reaper-os-desktop/reaper-settings"
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
mkdir -p "$t/bin" "$t/home" "$t/spa/aec"
cat >"$t/bin/systemctl" <<S
#!/bin/sh
echo "\$*" >>"$t/restarts"
# PipeWire comes back with the cleaned-up microphone when the file is there.
[ -e "$t/home/.config/pipewire/pipewire.conf.d/reaper-voice.conf" ] && [ ! -e "$t/broken" ] && echo up >"$t/voice-node" || rm -f "$t/voice-node"
exit 0
S
cat >"$t/bin/pactl" <<P
#!/bin/sh
case "\$*" in
"list short sources") printf '55\talsa_input.pci\tPipeWire\n'; [ -e "$t/voice-node" ] && printf '91\treaper_voice\tPipeWire\n' ;;
"set-default-source reaper_voice") [ -e "$t/voice-node" ] && echo reaper_voice >"$t/default" ;;
*) exit 1 ;;
esac
P
chmod +x "$t"/bin/*
r() { HOME="$t/home" XDG_CONFIG_HOME= REAPER_SPA="$t/spa" PATH="$t/bin:$PATH" bash "$s" "$@" 2>&1; }
n=0; fails=0
want() { n=$((n + 1)); [ "$1" = "$2" ] || { echo "FAIL $3: got [$1] want [$2]"; fails=$((fails + 1)); }; }
conf="$t/home/.config/pipewire/pipewire.conf.d/reaper-voice.conf"

want "$(r voice)" "$(printf 'voice\tnone')" "no WebRTC module, none"
want "$(r voice on)" "$(printf "fail\tPipeWire's echo cancelling isn't installed")" "can't switch on without it"
touch "$t/spa/aec/libspa-aec-webrtc.so"
want "$(r voice)" "$(printf 'voice\toff')" "off at first"
want "$(r voice on)" ok "on"
want "$(r voice)" "$(printf 'voice\ton')" "then reads on"
grep -q 'name = libpipewire-module-echo-cancel' "$conf" && grep -q 'webrtc.noise_suppression = true' "$conf" \
    && grep -q 'node.name = "reaper_voice"' "$conf" && grep -q 'monitor.mode = true' "$conf" || { echo "FAIL the file"; fails=$((fails + 1)); }
want "$(tail -n1 "$t/restarts")" "--user restart pipewire.service pipewire-pulse.service wireplumber.service" "PipeWire starts again"
want "$(cat "$t/default" 2>/dev/null)" reaper_voice "and apps hear the cleaned-up one"
want "$(ls "${conf%/*}")" reaper-voice.conf "no half-written file left"
want "$(r voice off)" ok "off"
want "$(r voice)" "$(printf 'voice\toff')" "then reads off"
[ -e "$conf" ] && { echo "FAIL the file stayed"; fails=$((fails + 1)); }
want "$(r voice loud)" "$(printf 'fail\ton or off')" "on or off only"
touch "$t/broken"; rm -f "$t/default"
want "$(r voice on)" "$(printf "fail\tit's set, but the cleaned-up microphone didn't show")" "says when the microphone doesn't show"
echo "$n checks, $fails failed"
[ "$fails" = 0 ]
