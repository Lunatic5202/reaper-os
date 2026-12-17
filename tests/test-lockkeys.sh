#!/bin/bash
# reaper-lockkeys against a stand-in hyprctl and qs: the main keyboard's Caps
# Lock and Num Lock reach the popup, another keyboard's never do.
#   bash tests/test-lockkeys.sh
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
K="$here/packages/reaper-os-desktop/reaper-lockkeys"
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
fail() { echo "FAIL: $*"; exit 1; }
mkdir -p "$t/bin"
cat >"$t/bin/hyprctl" <<'EOF'
#!/bin/bash
cat <<J
{
    "mice": [ { "address": "0x1", "name": "synps/2-synaptics-touchpad", "defaultSpeed": 0.0 } ],
    "keyboards": [ {
        "address": "0x2",
        "name": "power-button",
        "capsLock": true,
        "numLock": true,
        "main": false
    },{
        "address": "0x3",
        "name": "at-translated-set-2-keyboard",
        "capsLock": ${CAPS:-false},
        "numLock": false,
        "main": true
    } ]
}
J
EOF
printf '#!/bin/bash\necho "qs $*" >>"$LOG"\n' >"$t/bin/qs"
chmod +x "$t/bin/"*
export PATH="$t/bin:$PATH" LOG="$t/log"
: >"$LOG"; CAPS=true sh "$K" caps
grep -qx 'qs -p /usr/share/reaper-os/quickshell ipc call osd lockkey caps true' "$LOG" || fail "caps lock on: $(cat "$LOG")"
: >"$LOG"; sh "$K" caps
grep -qx 'qs -p /usr/share/reaper-os/quickshell ipc call osd lockkey caps false' "$LOG" || fail "caps lock off: $(cat "$LOG")"
: >"$LOG"; sh "$K" num
grep -qx 'qs -p /usr/share/reaper-os/quickshell ipc call osd lockkey num false' "$LOG" || fail "num lock from the main keyboard, not the power button: $(cat "$LOG")"
if sh "$K" scroll 2>/dev/null; then fail "an odd key is refused"; fi
printf '#!/bin/bash\nexit 1\n' >"$t/bin/hyprctl"
: >"$LOG"; sh "$K" caps; [ ! -s "$LOG" ] || fail "no answer from Hyprland, no popup"
echo "reaper-lockkeys: the main keyboard's Caps Lock and Num Lock reach the popup"
