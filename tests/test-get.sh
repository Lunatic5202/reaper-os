#!/bin/bash
# reaper-get (the launcher's "+"), against a pretend pacman:
# bash tests/test-get.sh
set -u
here=$(cd "$(dirname "$0")/.." && pwd)
get="$here/packages/reaper-os-desktop/reaper-get"
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
cat >"$t/pacman" <<'PAC'
#!/bin/sh
case "$1" in
-Ss) shift; [ "$1" = "--" ] && shift
    echo "$*" >"$(dirname "$0")/asked"
    cat <<'OUT'
extra/libgimp 3.0.4-1
    Library parts of GIMP
extra/gimp 3.0.4-1 [installed]
    GNU Image Manipulation Program
extra/gimp-help-en 2.10-1
    English help for GIMP
extra/python-gimpformats 1.0-1
    Read gimp files from python
extra/krita 5.2-1
    Edit and paint images, like gimp
OUT
    ;;
-Si) [ "$3" = krita ] || [ "$3" = gimp ] ;;
-Qq) [ "$3" = gimp ] ;;
*) exit 1 ;;
esac
PAC
chmod +x "$t/pacman"
mkdir -p "$t/db/sync" && : >"$t/db/sync/extra.db"
export REAPER_PACMAN_DB="$t/db"
bad=0
want() { if ! eval "$1"; then echo "FAIL $2"; bad=1; fi; }
out=$(REAPER_PACMAN="$t/pacman" sh "$get" search gimp)
want '[ "$(printf "%s\n" "$out" | head -n1 | cut -f1)" = gimp ]' "the exact name comes first: $(printf '%s' "$out" | head -n1)"
want '[ "$(printf "%s\n" "$out" | head -n1 | cut -f3)" = 1 ]' "and says it's installed"
want '[ "$(printf "%s\n" "$out" | sed -n 2p | cut -f1)" = gimp-help-en ]' "then names that start with it"
want '[ "$(printf "%s\n" "$out" | tail -n1 | cut -f1)" = python-gimpformats ] || [ "$(printf "%s\n" "$out" | tail -n1 | cut -f1)" = libgimp ]' "parts of other things come last"
want '[ "$(printf "%s\n" "$out" | grep -c .)" = 5 ]' "every match, one line each"
want '[ "$(printf "%s\n" "$out" | grep "^krita" | cut -f4)" = "Edit and paint images, like gimp" ]' "with what it is"
REAPER_PACMAN="$t/pacman" sh "$get" search 'c++ lib' >/dev/null
want '[ "$(cat "$t/asked")" = "c\+\+ lib" ]' "+ and . are taken literally: $(cat "$t/asked")"
want '[ -z "$(REAPER_PACMAN="$t/pacman" sh "$get" search "\$(id)")" ]' "anything else isn't searched"
want '[ -z "$(REAPER_PACMAN="$t/pacman" sh "$get" search g)" ]' "one letter isn't searched"
o=$(printf '\n' | REAPER_PACMAN="$t/pacman" sh "$get" install 'gimp; rm -rf ~')
want 'printf "%s" "$o" | grep -q "no package called"' "a strange name is never installed"
o=$(printf '\n' | REAPER_PACMAN="$t/pacman" sh "$get" install nothere)
want 'printf "%s" "$o" | grep -q "no package called"' "a name that isn't in the repositories says so"
o=$(printf '\n' | REAPER_PACMAN="$t/pacman" sh "$get" install gimp)
want 'printf "%s" "$o" | grep -q "already installed"' "one that's installed says so"
want '[ "$(REAPER_PACMAN_DB="$t/none" REAPER_PACMAN="$t/pacman" sh "$get" search gimp)" = "#nolists" ]' "no package lists yet says so"
exit $bad
