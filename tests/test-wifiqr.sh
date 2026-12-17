#!/bin/bash
# reaper-settings wifi-qr and hotspot-qr, with nmcli and qrencode standing in:
# bash tests/test-wifiqr.sh
set -u
s="$(cd "$(dirname "$0")/.." && pwd)/packages/reaper-os-desktop/reaper-settings"
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
mkdir -p "$t/bin"
# Saved networks: id|ssid|hidden|key-mgmt|psk|wep. Secrets only with -s.
cat >"$t/nets" <<'NETS'
Home|Home|no|wpa-psk|hunter 22|
Cafe;1|Cafe;1|no||| 
Back:room|Back\room "2"|yes|sae|p,w:d;x|
Old|Old|no|none||abcde
Work|Work|no|wpa-eap||
Reaper hotspot|Reaper-box|no|wpa-psk|s3cretpw|
Locked|Locked|no|wpa-psk||
NETS
cat >"$t/bin/nmcli" <<NM
#!/bin/bash
sec=0; field=""; id=""
[[ " \$* " == *" --active "* ]] && { cat "$t/active" 2>/dev/null; exit 0; }
while [ \$# -gt 0 ]; do
    case "\$1" in
    -s) sec=1 ;;
    -e) shift ;;
    -g) field=\$2; shift ;;
    id) id=\$2; shift ;;
    esac
    shift
done
line=\$(awk -F'|' -v id="\$id" '\$1 == id' "$t/nets")
[ -n "\$line" ] || exit 10
IFS='|' read -r _ ssid hidden km psk wep <<<"\$line"
case "\$field" in
connection.type) echo 802-11-wireless ;;
802-11-wireless.ssid) echo "\$ssid" ;;
802-11-wireless.hidden) echo "\$hidden" ;;
802-11-wireless-security.key-mgmt) echo "\$km" ;;
802-11-wireless-security.psk) [ \$sec = 1 ] && echo "\$psk" || echo ;;
802-11-wireless-security.wep-key0) [ \$sec = 1 ] && echo "\$wep" || echo ;;
esac
NM
# qrencode notes what it was given and draws 21 rows: a border of dark, light inside.
cat >"$t/bin/qrencode" <<QR
#!/bin/bash
cat >"$t/text"; echo "\$*" >"$t/args"
for r in \$(seq 1 21); do
    if [ \$r = 1 ] || [ \$r = 21 ]; then printf '##%.0s' \$(seq 1 21); else printf '##'; printf '  %.0s' \$(seq 1 19); printf '##'; fi
    echo
done
QR
chmod +x "$t/bin/nmcli" "$t/bin/qrencode"
run() { env -i PATH="$t/bin:$PATH" HOME="$t/home" bash "$s" "$@"; }
bad=0
want() { if ! eval "$1"; then echo "FAIL $2"; bad=1; fi; }
out=$(run wifi-qr Home)
want '[ "$(head -n1 <<<"$out")" = "qr	21	Home" ]' "the head line: $out"
want '[ "$(sed -n 2p <<<"$out")" = "111111111111111111111" ] && [ "$(sed -n 3p <<<"$out")" = "100000000000000000001" ]' "rows of 1 and 0"
want '[ "$(wc -l <<<"$out")" = 22 ]' "21 rows"
want '[ "$(cat "$t/text")" = "WIFI:T:WPA;S:Home;P:hunter 22;;" ]' "the WIFI text: $(cat "$t/text")"
want '[ "$(cat "$t/args")" = "-t ASCII -m 0 -l M" ]' "qrencode's options"
run wifi-qr 'Cafe;1' >/dev/null
want '[ "$(cat "$t/text")" = "WIFI:T:nopass;S:Cafe\;1;;" ]' "an open one: $(cat "$t/text")"
run wifi-qr 'Back:room' >/dev/null
want '[ "$(cat "$t/text")" = "WIFI:T:WPA;S:Back\\\\room \\\"2\\\";P:p\\,w\\:d\\;x;H:true;;" ]' "escaped, WPA3, hidden: $(cat "$t/text")"
run wifi-qr Old >/dev/null
want '[ "$(cat "$t/text")" = "WIFI:T:WEP;S:Old;P:abcde;;" ]' "WEP"
out=$(run hotspot-qr)
want '[ "$(head -n1 <<<"$out")" = "qr	21	Reaper-box" ] && [ "$(cat "$t/text")" = "WIFI:T:WPA;S:Reaper-box;P:s3cretpw;;" ]' "the hotspot"
want '[[ $(run wifi-qr Work) == fail*"user name"* ]]' "enterprise refused"
# With no name, the network you're on, else the hotspot while it's on.
printf 'Reaper hotspot:802-11-wireless\nWired:802-3-ethernet\nBack\\:room:802-11-wireless\n' >"$t/active"
want '[ "$(run wifi-qr | head -n1)" = "qr	21	Back\\room \"2\"" ]' "the network you're on: $(run wifi-qr | head -n1)"
printf 'Wired:802-3-ethernet\nReaper hotspot:802-11-wireless\n' >"$t/active"
want '[ "$(run wifi-qr | head -n1)" = "qr	21	Reaper-box" ]' "else the hotspot"
printf 'Wired:802-3-ethernet\n' >"$t/active"
want '[[ $(run wifi-qr) == fail*"not on a Wi-Fi"* ]]' "on a cable only"
want '[[ $(run wifi-qr Locked) == fail*"password"* ]]' "no readable password"
want '[[ $(run wifi-qr Nowhere) == fail*"saved Wi-Fi"* ]]' "not saved"
[ $bad = 0 ] && echo "wifi-qr: ok"
exit $bad
