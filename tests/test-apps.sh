#!/bin/bash
# reaper-settings apps and app-default, against a made-up home and system:
# bash tests/test-apps.sh
set -u
s="$(cd "$(dirname "$0")/.." && pwd)/packages/reaper-os-desktop/reaper-settings"
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
mkdir -p "$t/home/.config" "$t/home/.local/share/applications" "$t/usr/share/applications" "$t/etc/xdg/reaper"
app() { printf '[Desktop Entry]\nName=%s\n%s\n[Desktop Action new]\nName=Other\n' "$2" "$3" > "$t/$1"; }
app usr/share/applications/firefox.desktop Firefox 'MimeType=text/html;x-scheme-handler/http;x-scheme-handler/https;application/pdf;'
app usr/share/applications/chromium.desktop Chromium 'MimeType=x-scheme-handler/https;text/html;'
app usr/share/applications/hidden.desktop Hidden $'NoDisplay=true\nMimeType=x-scheme-handler/https;'
app usr/share/applications/thunar.desktop 'Thunar File Manager' 'MimeType=inode/directory;'
# Yours hides the system's of the same name.
app home/.local/share/applications/chromium.desktop 'My Chromium' 'MimeType=x-scheme-handler/https;'
printf '[Default Applications]\nx-scheme-handler/https=gone.desktop;firefox.desktop;\ninode/directory=thunar.desktop;\n' > "$t/etc/xdg/reaper/mimeapps.list"
run() { env -i PATH="$PATH" HOME="$t/home" XDG_DATA_DIRS="$t/usr/share" XDG_CONFIG_DIRS="$t/etc/xdg/reaper" bash "$s" "$@"; }
bad=0
want() { if ! eval "$1"; then echo "FAIL $2"; bad=1; fi; }
out=$(run apps)
want '[[ $(grep -c "^kind" <<<"$out") -eq 8 ]]' "eight kinds"
want 'grep -qxP "kind\tbrowser\tfirefox.desktop" <<<"$out"' "the first default that's installed: $(head -n1 <<<"$out")"
want 'grep -qxP "app\tbrowser\tchromium.desktop\tMy Chromium" <<<"$out"' "yours hides the system's"
want '! grep -q hidden.desktop <<<"$out"' "a hidden app isn't offered"
want 'grep -qxP "kind\tpdf\t" <<<"$out" && grep -qxP "app\tpdf\tfirefox.desktop\tFirefox" <<<"$out"' "none set, one to pick"
want '[[ $(run app-default browser hidden.desktop) == fail* ]]' "a hidden app can't be set"
want '[[ $(run app-default nope firefox.desktop) == fail* ]]' "an unknown kind can't be set"
want '[[ $(run app-default browser ../x.desktop) == fail* ]]' "an odd name can't be set"
want '[ ! -e "$t/home/.config/mimeapps.list" ]' "nothing written for a refusal"
printf '[Added Associations]\ntext/plain=a.desktop;\n[Default Applications]\nx-scheme-handler/https=firefox.desktop;\ntext/plain=mousepad.desktop;\n[Removed Associations]\nimage/png=b.desktop;\n' > "$t/home/.config/mimeapps.list"
want '[[ $(run app-default browser chromium.desktop) == ok ]]' "setting the browser"
m="$t/home/.config/mimeapps.list"
want 'grep -qx "x-scheme-handler/http=chromium.desktop;" "$m" && grep -qx "text/html=chromium.desktop;" "$m" && [[ $(grep -c "^x-scheme-handler/https=" "$m") -eq 1 ]]' "every type of the kind, once"
want 'grep -qx "text/plain=a.desktop;" "$m" && grep -qx "text/plain=mousepad.desktop;" "$m" && grep -qx "image/png=b.desktop;" "$m"' "the rest of the file is kept"
want '[[ $(awk "/^\\[Default Applications\\]/{d=1;next} /^\\[/{d=0} d && /chromium/" "$m" | wc -l) -eq 4 ]]' "inside Default Applications"
want 'run apps | grep -qxP "kind\tbrowser\tchromium.desktop"' "read back as set"
rm -f "$m"
want '[[ $(run app-default files thunar.desktop) == ok ]] && grep -qx "inode/directory=thunar.desktop;" "$m" && grep -qx "\[Default Applications\]" "$m"' "a new file gets its section"
want '! ls -a "$t/home/.config" | grep -q "^\.mimeapps"' "no temporary file left"
exit $bad
