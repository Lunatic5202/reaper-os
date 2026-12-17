#!/bin/bash
# reaper-settings bt-audio: a headset's music or calls, with pactl standing in:
# bash tests/test-btaudio.sh
set -u
s="$(cd "$(dirname "$0")/.." && pwd)/packages/reaper-os-desktop/reaper-settings"
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
mkdir -p "$t/bin"
# A built-in sound card, a headset playing music, one in a call, a speaker
# that only plays (no microphone, so nothing to switch), and a headset whose
# best music codec can't be used now.
cat >"$t/cards" <<'CARDS'
Card #40
	Name: alsa_card.pci-0000_00_1f.3
	Driver: alsa
	Profiles:
		output:analog-stereo+input:analog-stereo: Analog Stereo Duplex (sinks: 1, sources: 1, priority: 6565, available: yes)
		off: Off (sinks: 0, sources: 0, priority: 0, available: yes)
	Active Profile: output:analog-stereo+input:analog-stereo
	Ports:
		analog-output-headphones: Headphones (type: Headphones, priority: 9900, availability unknown)
Card #52
	Name: bluez_card.AA_BB_CC_DD_EE_01
	Driver: module-bluez5-device.c
	Properties:
		device.description = "Raven headphones"
	Profiles:
		off: Off (sinks: 0, sources: 0, priority: 0, available: yes)
		a2dp-sink-sbc: High Fidelity Playback (A2DP Sink, codec SBC) (sinks: 1, sources: 0, priority: 18, available: yes)
		a2dp-sink: High Fidelity Playback (A2DP Sink, codec AAC) (sinks: 1, sources: 0, priority: 19, available: yes)
		headset-head-unit-cvsd: Headset Head Unit (HSP/HFP, codec CVSD) (sinks: 1, sources: 1, priority: 1, available: yes)
		headset-head-unit: Headset Head Unit (HSP/HFP, codec mSBC) (sinks: 1, sources: 1, priority: 2, available: yes)
	Active Profile: a2dp-sink
	Ports:
		headset-output: Headset (type: Headset, priority: 0, latency offset: 0 usec, availability unknown)
			Part of profile(s): a2dp-sink, headset-head-unit
Card #53
	Name: bluez_card.AA_BB_CC_DD_EE_02
	Driver: module-bluez5-device.c
	Profiles:
		a2dp-sink: High Fidelity Playback (A2DP Sink, codec SBC) (sinks: 1, sources: 0, priority: 16, available: yes)
		headset-head-unit-cvsd: Headset Head Unit (HSP/HFP, codec CVSD) (sinks: 1, sources: 1, priority: 1, available: yes)
		off: Off (sinks: 0, sources: 0, priority: 0, available: yes)
	Active Profile: headset-head-unit-cvsd
Card #54
	Name: bluez_card.AA_BB_CC_DD_EE_03
	Driver: module-bluez5-device.c
	Profiles:
		a2dp-sink: High Fidelity Playback (A2DP Sink, codec SBC) (sinks: 1, sources: 0, priority: 16, available: yes)
		off: Off (sinks: 0, sources: 0, priority: 0, available: yes)
	Active Profile: a2dp-sink
Card #55
	Name: bluez_card.AA_BB_CC_DD_EE_04
	Driver: module-bluez5-device.c
	Profiles:
		a2dp-sink-aptx_hd: High Fidelity Playback (A2DP Sink, codec aptX HD) (sinks: 1, sources: 0, priority: 25, available: no)
		a2dp-sink-sbc: High Fidelity Playback (A2DP Sink, codec SBC) (sinks: 1, sources: 0, priority: 18, available: yes)
		headset-head-unit: Headset Head Unit (HSP/HFP, codec mSBC) (sinks: 1, sources: 1, priority: 2, available: yes)
		off: Off (sinks: 0, sources: 0, priority: 0, available: yes)
	Active Profile: off
CARDS
cat >"$t/bin/pactl" <<P
#!/bin/sh
[ "\$LC_ALL" = C ] || { echo "not in C"; exit 1; }
case "\$1 \$2" in
"list cards") cat "$t/cards" ;;
"set-card-profile ") ;;
*) [ "\$1" = set-card-profile ] && echo "\$2 \$3" >"$t/set" ;;
esac
P
chmod +x "$t/bin/pactl"
r() { LC_ALL= LANG=de_DE.UTF-8 PATH="$t/bin:$PATH" bash "$s" "$@" 2>&1; }
n=0; fails=0
want() { n=$((n + 1)); if [ "$1" = "$2" ]; then :; else echo "FAIL $3: got [$1] want [$2]"; fails=$((fails + 1)); fi; }

want "$(r bt-audio)" "$(printf 'btaudio\tAA:BB:CC:DD:EE:01\tmusic\nbtaudio\tAA:BB:CC:DD:EE:02\tcalls\nbtaudio\tAA:BB:CC:DD:EE:04\toff')" \
    "lists the headsets that do both, not the built-in card or a speaker"
rm -f "$t/set"; want "$(r bt-audio AA:BB:CC:DD:EE:01 calls)" ok "calls"
want "$(cat "$t/set")" "bluez_card.AA_BB_CC_DD_EE_01 headset-head-unit" "calls takes the best call codec (mSBC over CVSD)"
want "$(r bt-audio aa:bb:cc:dd:ee:02 music)" ok "music, address in small letters"
want "$(cat "$t/set")" "bluez_card.AA_BB_CC_DD_EE_02 a2dp-sink" "music on the other headset"
want "$(r bt-audio AA:BB:CC:DD:EE:01 music; cat "$t/set")" "ok
bluez_card.AA_BB_CC_DD_EE_01 a2dp-sink" "music takes AAC over SBC"
want "$(r bt-audio AA:BB:CC:DD:EE:04 music; cat "$t/set")" "ok
bluez_card.AA_BB_CC_DD_EE_04 a2dp-sink-sbc" "skips a codec it can't use now"
rm -f "$t/set"
want "$(r bt-audio AA:BB:CC:DD:EE:03 calls)" "$(printf 'fail\tthat headset isn'"'"'t connected, or can'"'"'t do both')" "a speaker with no microphone"
want "$(r bt-audio AA:BB:CC:DD:EE:09 music)" "$(printf 'fail\tthat headset isn'"'"'t connected, or can'"'"'t do both')" "not connected"
want "$(r bt-audio AA:BB:CC:DD:EE:01 loud)" "$(printf 'fail\tmusic or calls')" "an unknown mode"
want "$(r bt-audio 'x;rm' music)" "$(printf 'fail\twhich headset?')" "a made-up address"
[ -e "$t/set" ] && { echo "FAIL a refused switch still changed something"; fails=$((fails + 1)); }
echo "$n checks, $fails failed"
[ "$fails" = 0 ]
