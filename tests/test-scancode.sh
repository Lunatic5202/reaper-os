#!/bin/bash
# reaper-shot code: a QR code or barcode read off the screen, with slurp,
# grim, zbarimg, wl-copy, notify-send, xdg-open and reaper-settings standing in:
# bash tests/test-scancode.sh
set -u
s="$(cd "$(dirname "$0")/.." && pwd)/packages/reaper-os-desktop/reaper-shot"
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
mkdir -p "$t/bin"
printf '#!/bin/sh\necho "10,20 200x200"\n' >"$t/bin/slurp"
printf '#!/bin/sh\nfor a; do f=$a; done; printf png >"$f"\n' >"$t/bin/grim"
# zbarimg prints what's in $t/code, and fails when there's nothing.
cat >"$t/bin/zbarimg" <<Z
#!/bin/sh
for a; do f=\$a; done; [ -s "\$f" ] || exit 2
[ -s "$t/code" ] || exit 4
cat "$t/code"; echo
Z
printf '#!/bin/sh\ncat >"%s/copied"\n' "$t" >"$t/bin/wl-copy"
# notify-send notes each notice and answers the action in $t/answer.
cat >"$t/bin/notify-send" <<N
#!/bin/sh
printf '%s|' "\$@" >>"$t/notes"; echo >>"$t/notes"
case " \$* " in *" -A "*) cat "$t/answer" 2>/dev/null ;; esac
N
printf '#!/bin/sh\necho "$1" >"%s/opened"\n' "$t" >"$t/bin/xdg-open"
printf '#!/bin/sh\necho "$1 $2" >"%s/settings"; cat >"%s/stdin"; echo ok\n' "$t" "$t" >"$t/bin/reaper-settings"
chmod +x "$t"/bin/*
r() { : >"$t/notes"; rm -f "$t/copied" "$t/opened" "$t/settings" "$t/stdin"; XDG_RUNTIME_DIR=$t PATH="$t/bin:$PATH" sh "$s" code 2>&1; echo "=$?"; }
settle() { for _ in $(seq 1 40); do [ -e "$t/$1" ] && return 0; sleep 0.05; done; return 1; }
n=0; fails=0
want() { n=$((n + 1)); [ "$1" = "$2" ] || { echo "FAIL $3: got [$1] want [$2]"; fails=$((fails + 1)); }; }

printf 'https://example.org/menu?t=4' >"$t/code"; echo open >"$t/answer"
want "$(r)" $'https://example.org/menu?t=4\n=0' "a link prints"
want "$(cat "$t/copied")" "https://example.org/menu?t=4" "a link is copied"
settle opened; want "$(cat "$t/opened" 2>/dev/null)" "https://example.org/menu?t=4" "Open opens it"
want "$(ls "$t" | grep -c reaper-code)" 0 "the picture is gone"
echo >"$t/answer"
r >/dev/null; sleep 0.3; want "$(cat "$t/opened" 2>/dev/null)" "" "no Open, nothing opens"

printf 'ITEM-4006381333931' >"$t/code"
want "$(r)" $'ITEM-4006381333931\n=0' "text prints"
want "$(cat "$t/copied")" "ITEM-4006381333931" "text is copied"
grep -q "Copied the code's text|ITEM-4006381333931" "$t/notes" || { echo "FAIL text notice"; fails=$((fails + 1)); }

printf 'WIFI:T:WPA;S:Back\\;room \\"2\\";P:p\\,w\\:d\\\\x;H:true;;' >"$t/code"; echo join >"$t/answer"
want "$(r)" $'wifi\tBack;room "2"\n=0' "a Wi-Fi code names its network"
want "$(cat "$t/copied" 2>/dev/null)" "" "the password isn't copied"
settle settings; sleep 0.1
want "$(cat "$t/settings" 2>/dev/null)" 'wifi-join Back;room "2"' "Join joins it"
want "$(cat "$t/stdin" 2>/dev/null)" 'p,w:d\x' "with its password on stdin"
printf 'WIFI:S:Cafe;T:nopass;;' >"$t/code"
r >/dev/null; settle settings; sleep 0.1
want "$(cat "$t/settings" 2>/dev/null)|$(cat "$t/stdin" 2>/dev/null)" "wifi-join Cafe|" "an open network joins with no password"
echo no >"$t/answer"; r >/dev/null; sleep 0.3
want "$(cat "$t/settings" 2>/dev/null)" "" "no Join, nothing joins"
printf 'WIFI:T:WPA;P:secret;;' >"$t/code"
want "$(r)" "=4" "a Wi-Fi code with no name"

: >"$t/code"
want "$(r)" "=4" "no code there"
grep -q "No code found there" "$t/notes" || { echo "FAIL no code notice"; fails=$((fails + 1)); }
printf '#!/bin/sh\nexit 1\n' >"$t/bin/slurp"; chmod +x "$t/bin/slurp"
want "$(r)" "=1" "Esc while picking"
want "$(PATH="$t/bin:/usr/bin:/bin" XDG_RUNTIME_DIR=$t sh -c 'command -v zbarimg >/dev/null && echo has')" "has" "stand-in found"
mv "$t/bin/zbarimg" "$t/zb"
want "$(XDG_RUNTIME_DIR=$t PATH="$t/bin:/usr/bin:/bin" sh "$s" code >/dev/null 2>&1; echo $?)" 3 "no zbar"
echo "$n checks, $fails failed"
[ "$fails" = 0 ]
