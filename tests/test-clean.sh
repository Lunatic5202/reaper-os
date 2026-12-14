#!/usr/bin/env bash
# reaper-clean: finds what an old rice left behind, fixes it without deleting
# anything, leaves what's fine alone, notices once, and --undo puts it back.
# gsettings and systemctl are stubbed; / is a pretend root.
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
t="$(mktemp -d)"; trap 'rm -rf "$t"' EXIT
H=$t/home R=$t/root c=$t/home/.config
mkdir -p "$c"/systemd/user/{graphical-session,default}.target.wants "$c"/xdg-desktop-portal "$c"/environment.d \
         "$c"/gtk-3.0 "$c"/gtk-4.0 "$c"/foot "$R"/usr/share/dbus-1/services "$R"/usr/share/icons/Reaper "$t"/bin "$H"/dotfiles
cat >"$t/bin/gsettings" <<GS
#!/bin/sh
db=$t/gs; touch \$db
case \$1 in
  get) v=\$(grep "^\$3=" \$db | cut -d= -f2-); echo "\${v:-'Adwaita'}" ;;
  set) grep -v "^\$3=" \$db > \$db.n || true; echo "\$3='\$4'" >> \$db.n; mv \$db.n \$db ;;
  reset) grep -v "^\$3=" \$db > \$db.n || true; mv \$db.n \$db ;;
esac
GS
cat >"$t/bin/systemctl" <<SC
#!/bin/sh
echo "\$*" >> $t/systemctl.log
case "\$*" in *disable*) rm -f $c/systemd/user/*.target.wants/\$4 ;; esac
SC
printf '#!/bin/sh\necho "$*" >> %s/notify.log\n' "$t" > "$t/bin/notify-send"
chmod +x "$t"/bin/*

# The old rice: its links, services, portal, notices, theme variable, icons and colours.
ln -s "$H/dotfiles/waybar" "$c/waybar"
ln -s "$H/dotfiles/foot.ini" "$c/foot/foot.ini"
ln -s "$H/dotfiles" "$c/still-here"                     # fine: the target exists
ln -s /usr/lib/systemd/user/waybar.service "$c/systemd/user/graphical-session.target.wants/waybar.service"
ln -s /usr/lib/systemd/user/hypridle.service "$c/systemd/user/default.target.wants/hypridle.service"
ln -s /usr/lib/systemd/user/pipewire.service "$c/systemd/user/default.target.wants/pipewire.service"   # fine
printf '[preferred]\ndefault=wlr;gtk\n' > "$c/xdg-desktop-portal/portals.conf"
printf '[preferred]\ndefault=hyprland;gtk\n' > "$c/xdg-desktop-portal/hyprland-portals.conf"            # fine
printf 'GTK_THEME=Catppuccin-Mocha\nEDITOR=nvim\n' > "$c/environment.d/theme.conf"
printf 'EDITOR=nvim\n' > "$c/environment.d/editor.conf"                                               # fine
printf '@import url("file://%s/.cache/wal/colors-gtk.css");\n' "$H" > "$c/gtk-3.0/gtk.css"
printf '@import "colors.css";\n' > "$c/gtk-4.0/gtk.css"; : > "$c/gtk-4.0/colors.css"                  # fine
printf '[D-BUS Service]\nName=org.freedesktop.Notifications\nExec=/usr/bin/mako\n' > "$R/usr/share/dbus-1/services/fr.emersion.mako.service"
printf "icon-theme='Papirus-Dark'\ncursor-theme='Reaper'\n" > "$t/gs"                                  # Reaper is installed

run() { env -i HOME="$H" PATH="$t/bin:/usr/bin:/bin" REAPER_CLEAN_ROOT="$R" bash "$here/packages/reaper-os-desktop/reaper-clean" "$@"; }
out="$(run || true)"
for w in "/waybar points at" "foot/foot.ini points at" "portals.conf sends the file picker" "start mako" \
         "service waybar," "service hypridle," "theme.conf sets GTK_THEME" "icon theme is Papirus-Dark" "gtk-3.0/gtk.css loads"; do
    grep -qF -- "$w" <<<"$out" || { echo "not found: $w"; echo "$out"; exit 1; }
done
for w in still-here pipewire hyprland-portals editor.conf gtk-4.0 cursor; do
    ! grep -qF -- "$w" <<<"$out" || { echo "flagged something fine: $w"; exit 1; }
done
run >/dev/null && { echo "check should say something was found"; exit 1; }

run --fix >/dev/null
run >/dev/null || { echo "still finds things after --fix:"; run; exit 1; }
[[ ! -L $c/waybar && -L $(echo "$H"/.local/state/reaper-os/clean/*/files"$c"/waybar) ]]
grep -qx '# reaper-clean: GTK_THEME=Catppuccin-Mocha' "$c/environment.d/theme.conf" && grep -qx 'EDITOR=nvim' "$c/environment.d/theme.conf"
grep -qx 'Exec=/usr/bin/false' "$H/.local/share/dbus-1/services/org.freedesktop.Notifications.service"
grep -q 'disable --now waybar.service' "$t/systemctl.log" && grep -q 'disable --now hypridle.service' "$t/systemctl.log"
! grep -q icon-theme "$t/gs" && grep -q "cursor-theme='Reaper'" "$t/gs"
[[ -f $c/xdg-desktop-portal/hyprland-portals.conf && -f $c/gtk-4.0/gtk.css && -L $c/still-here ]]

run --undo >/dev/null
[[ -L $c/waybar && -f $c/xdg-desktop-portal/portals.conf && -f $c/gtk-3.0/gtk.css ]]
grep -qx 'GTK_THEME=Catppuccin-Mocha' "$c/environment.d/theme.conf"
[[ ! -e $H/.local/share/dbus-1/services/org.freedesktop.Notifications.service ]]
grep -q 'enable waybar.service' "$t/systemctl.log" && grep -q "icon-theme='Papirus-Dark'" "$t/gs"
[[ $(run --undo) == "Nothing to undo." ]]

# One notice for the same leftovers, however many logins.
run --notify; run --notify
[[ $(wc -l < "$t/notify.log") == 1 ]] && grep -q 'Type >clean in the launcher' "$t/notify.log"
echo "reaper-clean finds, fixes and undoes an old rice's leftovers"
