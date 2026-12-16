#!/usr/bin/env bash
# reaper-disk against a stand-in df, notify-send and terminal: what it reads,
# when it warns and when it stays quiet, and "Make room" opening the tidy-up.
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
D="$here/packages/reaper-os-desktop/reaper-disk"
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
mkdir -p "$t/bin" "$t/u/home"
# df -Pk: kilobyte blocks. $T/root and $T/home hold "size free" in kB.
cat >"$t/bin/df" <<'EOF'
#!/bin/sh
f=rootfs; m=/
case "$2" in */home*) [ -f "$T/homefs" ] && { f=homefs; m=/home; } ;; esac
read -r size free <"$T/$f"
echo "Filesystem 1024-blocks Used Available Capacity Mounted on"
echo "/dev/x $size $((size - free)) $free 50% $m"
EOF
printf '#!/bin/sh\necho "notify $*" >>"$LOG"; cat "$T/answer" 2>/dev/null\n' >"$t/bin/notify-send"
printf '#!/bin/sh\necho "terminal $*" >>"$LOG"\n' >"$t/bin/reaper-terminal"
chmod +x "$t/bin/"*
export PATH="$t/bin:$PATH" HOME="$t/u/home" XDG_STATE_HOME="$t/state" T="$t" LOG="$t/log"
: >"$LOG"
tab=$(printf '\t')
fail() { echo "FAIL: $*" >&2; exit 1; }

# 100 GB with 40 GB free: one disk, plenty of room, no word.
echo "100000000 40000000" >"$t/rootfs"
[ "$(sh "$D")" = "/${tab}40960000000${tab}102400000000" ] || fail "one disk: $(sh "$D")"
sh "$D" --notify
[ ! -s "$LOG" ] || fail "no notice with room to spare"

# 3 GB free: under 10% and under 5 GB, so it says so, once.
echo "100000000 3000000" >"$t/rootfs"
sh "$D" --notify
grep -q 'notify .*The disk is nearly full 3.1 GB left on the system disk' "$LOG" || fail "the notice: $(cat "$LOG")"
grep -q 'tidy=Make room' "$LOG" || fail "with a Make room button"
: >"$LOG"; sh "$D" --notify
[ ! -s "$LOG" ] || fail "not again straight away"

# Half of that gone: said again, and Make room opens the tidy-up.
echo "100000000 1400000" >"$t/rootfs"; echo tidy >"$t/answer"
sh "$D" --notify
grep -q 'left on the system disk' "$LOG" && grep -q 'terminal reaper-disk --tidy' "$LOG" || fail "again when halved, and Make room: $(cat "$LOG")"
rm -f "$t/answer"

# Three days later at the same level: said again.
: >"$LOG"; awk -F'\t' -v OFS='\t' '{ $3 -= 4 * 86400; print }' "$t/state/reaper-os/disk-warned" >"$t/w" && mv "$t/w" "$t/state/reaper-os/disk-warned"
sh "$D" --notify
grep -q 'nearly full' "$LOG" || fail "again after three days"

# Room again: forgotten, so filling up again is said at once.
echo "100000000 30000000" >"$t/rootfs"; sh "$D" --notify
! grep -q '^/	' "$t/state/reaper-os/disk-warned" || fail "warning forgotten once there's room"

# A small disk: 32 GB with 4 GB free is over 10%, so no word; 2 GB is.
: >"$LOG"; echo "32000000 4000000" >"$t/rootfs"; sh "$D" --notify
[ ! -s "$LOG" ] || fail "12% free on a small disk is fine"
echo "32000000 2000000" >"$t/rootfs"; sh "$D" --notify
grep -q 'nearly full' "$LOG" || fail "6% on a small disk"

# A home on its own disk is looked at too, and named.
: >"$LOG"; echo "100000000 50000000" >"$t/rootfs"; echo "500000000 1000000" >"$t/homefs"
[ "$(sh "$D" | wc -l)" = 2 ] && sh "$D" | grep -q "^/home${tab}" || fail "home's own disk listed: $(sh "$D")"
sh "$D" --notify
grep -q 'left on /home' "$LOG" || fail "home named: $(cat "$LOG")"

[ "$(sh "$D" --bogus 2>&1 >/dev/null | head -1)" = "A word before the disk fills up, and a way to make room." ] || fail "usage"
echo "reaper-disk: reads, warns once, again when halved or days on, forgets when there's room, home's own disk, Make room"
