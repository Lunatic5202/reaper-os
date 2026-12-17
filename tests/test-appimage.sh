#!/bin/bash
# reaper-appimage: asks once, marks the file runnable and starts it, with
# notify-send standing in: bash tests/test-appimage.sh
set -u
s="$(cd "$(dirname "$0")/.." && pwd)/packages/reaper-os-desktop/reaper-appimage"
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
mkdir -p "$t/bin" "$t/dl"
cat >"$t/bin/notify-send" <<S
#!/bin/sh
echo "\$*" >>"$t/notices"
cat "$t/answer" 2>/dev/null
S
printf '#!/bin/sh\necho ran "${APPIMAGE_EXTRACT_AND_RUN:-fuse}" >"%s/ran"\n' "$t" >"$t/dl/Tool.AppImage"
chmod +x "$t/bin/notify-send"
r() { PATH="$t/bin:$PATH" sh "$s" "$@" 2>&1; }
n=0; fails=0
want() { n=$((n + 1)); [ "$1" = "$2" ] || { echo "FAIL $3: got [$1] want [$2]"; fails=$((fails + 1)); }; }

want "$(r "$t/nothing"; echo "rc $?")" "$(printf 'reaper-appimage: give it an AppImage file\nrc 2')" "no file"
echo no >"$t/answer"
want "$(r "$t/dl/Tool.AppImage"; echo "rc $?")" "rc 0" "not now"
want "$([ -x "$t/dl/Tool.AppImage" ] && echo x || echo plain)" plain "left as it was"
want "$(ls "$t/ran" 2>/dev/null)" "" "and not run"
grep -q -- '-A run=Run -A no=Not now Run Tool.AppImage?' "$t/notices" || { echo "FAIL the question"; fails=$((fails + 1)); }
echo run >"$t/answer"
r "$t/dl/Tool.AppImage" >/dev/null
want "$([ -x "$t/dl/Tool.AppImage" ] && echo x || echo plain)" x "marked runnable"
want "$(cat "$t/ran" 2>/dev/null)" "ran $(command -v fusermount >/dev/null && echo fuse || echo 1)" "and run"
rm -f "$t/ran" "$t/notices"; echo no >"$t/answer"
r "$t/dl/Tool.AppImage" >/dev/null
want "$(ls "$t/notices" 2>/dev/null)" "" "the second time it doesn't ask"
want "$([ -e "$t/ran" ] && echo ran)" ran "it just starts"
echo "$((n - fails))/$n AppImage checks passed"
[ "$fails" = 0 ]
