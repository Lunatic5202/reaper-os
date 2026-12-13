#!/usr/bin/env bash
# reaper-apptheme: paints apps on first login, keeps what you made yourself,
# and "off" puts back exactly what it changed. gsettings is stubbed.
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
t="$(mktemp -d)"; trap 'rm -rf "$t"' EXIT
mkdir -p "$t/bin" "$t/home"
cat >"$t/bin/gsettings" <<'GS'
#!/bin/sh
db="$GS_DB"; touch "$db"
case "$1" in
  get) v="$(grep "^$2 $3 " "$db" | tail -n1 | cut -d' ' -f3-)"
       if [ -n "$v" ]; then echo "$v"; else case "$3" in gtk-theme) echo "'Adwaita'";; color-scheme) echo "'default'";; esac; fi ;;
  set) echo "$2 $3 '$4'" >>"$db" ;;
  reset) grep -v "^$2 $3 " "$db" >"$db.n" || true; mv "$db.n" "$db" ;;
esac
GS
chmod +x "$t/bin/gsettings"
export PATH="$t/bin:$PATH" HOME="$t/home" GS_DB="$t/gs" XDG_CONFIG_HOME="$t/home/.config"
run() { sh "$here/packages/reaper-os-desktop/reaper-apptheme" "$@"; }
get() { gsettings get org.gnome.desktop.interface "$1"; }
fail() { echo "FAIL: $*"; exit 1; }

[ "$(run status)" = on ] || fail "on by default"
run init
grep -q 'gtk/gtk3.css' "$HOME/.config/gtk-3.0/gtk.css" || fail "gtk3 css"
grep -q 'gtk/gtk4.css' "$HOME/.config/gtk-4.0/gtk.css" || fail "gtk4 css"
[ "$(get gtk-theme)" = "'adw-gtk3-dark'" ] || fail "theme"
[ "$(get color-scheme)" = "'prefer-dark'" ] || fail "dark"
# init only acts once: a theme you pick afterwards stays.
gsettings set org.gnome.desktop.interface gtk-theme Mine
run init
[ "$(get gtk-theme)" = "'Mine'" ] || fail "init changed a theme you picked"
# off undoes only its own changes: your theme stays, the dark scheme goes.
run off
[ "$(run status)" = off ] || fail "status off"
[ ! -e "$HOME/.config/gtk-3.0/gtk.css" ] && [ ! -e "$HOME/.config/gtk-4.0/gtk.css" ] || fail "css left behind"
[ "$(get gtk-theme)" = "'Mine'" ] || fail "off touched your theme"
[ "$(get color-scheme)" = "'default'" ] || fail "dark not undone"
# A gtk.css of your own is never replaced, and survives off.
printf 'window { background: red; }\n' >"$HOME/.config/gtk-4.0/gtk.css"
run on 2>/dev/null
grep -q red "$HOME/.config/gtk-4.0/gtk.css" || fail "your gtk.css replaced"
grep -q 'gtk/gtk3.css' "$HOME/.config/gtk-3.0/gtk.css" || fail "gtk3 css on again"
run off
grep -q red "$HOME/.config/gtk-4.0/gtk.css" || fail "off removed your gtk.css"
# The colour files themselves: every name GTK 3 sees, GTK 4 sees too.
css="$here/packages/reaper-os-desktop/gtk"
n3=$(grep -c '^@define-color' "$css/colors.css"); n4=$(grep -c '^  --' "$css/gtk4.css")
[ "$n3" -ge 40 ] && [ "$n3" = "$n4" ] || fail "colour lists differ ($n3 vs $n4)"
grep -q '^@import url("colors.css");' "$css/gtk3.css" || fail "gtk3.css import"
echo ok
