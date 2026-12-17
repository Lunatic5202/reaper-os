#!/bin/bash
# reaper-rotate against a stand-in hyprctl, monitor-sensor and accelerometer:
# the laptop's screen turns with its mode, place and scale kept, the touch and
# pen follow, a screen set in Settings keeps its rule, the lock holds it, and a
# computer with no accelerometer is left alone.
#   bash tests/test-rotate.sh
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
R="$here/packages/reaper-os-desktop/reaper-rotate"
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
fail() { echo "FAIL: $*"; exit 1; }
mkdir -p "$t/bin" "$t/cfg/reaper-os"
cat >"$t/bin/hyprctl" <<'EOF'
#!/bin/bash
if [ "$1" = -j ]; then cat <<'J'
[{
    "id": 0,
    "name": "HDMI-A-1",
    "width": 2560,
    "height": 1440,
    "refreshRate": 143.97,
    "x": 1600,
    "y": 0,
    "activeWorkspace": { "id": 1, "name": "eDP-1" },
    "scale": 1.00,
    "transform": 0
},{
    "id": 1,
    "name": "eDP-1",
    "width": 2560,
    "height": 1600,
    "refreshRate": 60.00100,
    "x": 0,
    "y": 0,
    "activeWorkspace": { "id": 2, "name": "2" },
    "scale": 1.60,
    "transform": 0
}]
J
else echo "hyprctl $*" >>"$LOG"; echo ok; fi
EOF
cat >"$t/bin/monitor-sensor" <<'EOF'
#!/bin/bash
printf '    Waiting for iio-sensor-proxy to appear\n+++ iio-sensor-proxy appeared\n=== Has accelerometer (orientation: normal, tilt: vertical)\n'
printf '    Accelerometer orientation changed: left-up\n    Accelerometer orientation changed: bottom-up\n'
EOF
chmod +x "$t/bin/"*
export PATH="$t/bin:$PATH" XDG_CONFIG_HOME="$t/cfg" LOG="$t/log" REAPER_SYSROOT="$t/root"
tab=$(printf '\t')

# No accelerometer: nothing runs, nothing turns.
[ "$(sh "$R" status)" = "rotation${tab}none" ] || fail "status with no accelerometer"
: >"$LOG"; sh "$R"; [ ! -s "$LOG" ] || fail "turned with no accelerometer: $(cat "$LOG")"

mkdir -p "$t/root/sys/bus/iio/devices/iio:device0"; : >"$t/root/sys/bus/iio/devices/iio:device0/in_accel_x_raw"
[ "$(sh "$R" status)" = "rotation${tab}free" ] || fail "status free"
: >"$LOG"; sh "$R"
grep -qF 'hyprctl eval hl.monitor({ output = "eDP-1", mode = "2560x1600@60.00", position = "0x0", scale = "1.60", transform = 1 })' "$LOG" \
    || fail "left-up turns the laptop's screen a quarter, its mode, place and scale kept: $(cat "$LOG")"
grep -qF 'transform = 2 })' "$LOG" || fail "bottom-up turns it upside down"
grep -qF 'hyprctl eval hl.monitor({ output = "eDP-1", mode = "2560x1600@60.00", position = "0x0", scale = "1.60", transform = 0 })' "$LOG" \
    || fail "the way it starts counts too"
! grep -q 'HDMI' "$LOG" || fail "only the laptop's own screen turns"
grep -qF 'hyprctl eval hl.config({ input = { touchdevice = { transform = 1 }, tablet = { transform = 1 } } })' "$LOG" || fail "touch and pen follow"

# Set in Settings > Screens: only the turn, so Hyprland keeps the rest.
echo 'hl.monitor({ output = "eDP-1", mode = "2560x1600@60", position = "0x0", scale = "1.333333", transform = 0 }) -- screen eDP-1' >"$t/cfg/reaper-os/settings.lua"
: >"$LOG"; sh "$R" turn right-up
grep -qxF 'hyprctl eval hl.monitor({ output = "eDP-1", transform = 3 })' "$LOG" || fail "a saved screen keeps its rule: $(cat "$LOG")"
rm "$t/cfg/reaper-os/settings.lua"

# The lock: held as it is, then free again.
sh "$R" lock; [ "$(sh "$R" status)" = "rotation${tab}locked" ] || fail "locked"
: >"$LOG"; sh "$R"; [ ! -s "$LOG" ] || fail "turned while locked: $(cat "$LOG")"
sh "$R" toggle; [ "$(sh "$R" status)" = "rotation${tab}free" ] || fail "toggle frees it"
sh "$R" toggle; [ "$(sh "$R" status)" = "rotation${tab}locked" ] || fail "toggle locks it"
sh "$R" unlock; [ "$(sh "$R" status)" = "rotation${tab}free" ] || fail "unlock"
: >"$LOG"; sh "$R" turn sideways; [ ! -s "$LOG" ] || fail "an odd way is ignored"
if sh "$R" spin 2>/dev/null; then fail "an odd word is refused"; fi
echo "reaper-rotate: turns with the laptop, keeps mode, place and scale, touch and pen follow, the lock holds"
