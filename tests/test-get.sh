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
-Qoq) case "$3" in */sys/applications/gimp.desktop) echo gimp ;; */sys/applications/reaper-settings.desktop) echo reaper-os-desktop ;; *) exit 1 ;; esac ;;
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
mkdir -p "$t/home/applications" "$t/sys/applications" "$t/flat/flatpak/exports/share/applications"
printf '[Desktop Entry]\nName=GIMP\n' >"$t/sys/applications/gimp.desktop"
printf '[Desktop Entry]\nName=Settings\n' >"$t/sys/applications/reaper-settings.desktop"
printf '[Desktop Entry]\nName=My script\n' >"$t/home/applications/mine.desktop"
printf '[Desktop Entry]\nName=Spotify\n' >"$t/flat/flatpak/exports/share/applications/com.spotify.Client.desktop"
rm_() { printf '\n' | XDG_DATA_HOME="$t/home" XDG_DATA_DIRS="$t/flat/flatpak/exports/share:$t/sys" REAPER_PACMAN="$t/pacman" sh "$get" remove "$1" 2>&1; }
want 'rm_ ghost | grep -q "no app called"' "an app that isn't there says so"
want 'rm_ "../../etc/passwd" | grep -q "no app called"' "a path is never looked up"
want 'rm_ mine | grep -q "didn.t come from pacman"' "your own entry isn't pacman's to remove"
# Flathub, through a pretend flatpak that knows it.
cat >"$t/flatpak" <<'FP'
#!/bin/sh
echo "$*" >>"$(dirname "$0")/flatpak-calls"
case "$1" in
remotes) echo flathub ;;
list) echo org.gimp.Extra ;;
search) printf 'com.spotify.Client\tSpotify\t1.2.5\tOnline music streaming service\tflathub\n'
        printf 'org.gimp.Extra\tGimp extra\t1\tMore for GIMP\tflathub\n'
        printf 'org.other.App\tOther\t1\tFrom elsewhere\tsomewhere\n'
        printf 'org.gimp.Extra.Locale\tLocale\t1\tTranslations\tflathub\n' ;;
info) [ "$3" = org.gimp.Extra ] ;;
install|uninstall) exit 0 ;;
esac
FP
chmod +x "$t/flatpak"
export REAPER_FLATPAK="$t/flatpak"
out=$(REAPER_PACMAN="$t/pacman" sh "$get" search gimp)
want '[ "$(printf "%s\n" "$out" | head -n1 | cut -f1)" = gimp ]' "Arch's exact name still comes first"
want 'printf "%s\n" "$out" | grep -q "^flathub:com.spotify.Client	1.2.5	0	Online music streaming service	flathub	Spotify$"' "Flathub's apps come too, with their own names: $out"
want 'printf "%s\n" "$out" | grep -q "^flathub:org.gimp.Extra	1	1	"' "and say when one is installed"
want '! printf "%s\n" "$out" | grep -q "org.other.App\|Locale"' "only Flathub's apps, never their parts"
o=$(printf '\n' | sh "$get" install flathub:com.spotify.Client)
want 'grep -q "^install flathub com.spotify.Client$" "$t/flatpak-calls"' "a Flathub app installs through flatpak"
o=$(printf '\n' | sh "$get" install 'flathub:com.x; rm -rf ~')
want 'printf "%s" "$o" | grep -q "no app called"' "a strange Flathub id is never installed"
o=$(printf '\n' | sh "$get" install flathub:org.gimp.Extra)
want 'printf "%s" "$o" | grep -q "already installed"' "an installed Flathub app says so"
want 'rm_ com.spotify.Client | grep -q "Removing Spotify, a Flatpak"' "a Flatpak goes through flatpak"
want 'grep -q "^uninstall --system com.spotify.Client$" "$t/flatpak-calls"' "the computer's Flatpak, from the system"
want 'rm_ reaper-settings.desktop | grep -q "part of Reaper OS itself"' "Reaper OS's own stays"
exit $bad
