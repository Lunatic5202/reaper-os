#!/usr/bin/env bash
# Put the Reaper OS desktop (the "rice") on an Arch install you already have,
# without reinstalling anything. It adds a "Reaper OS" session beside what you
# have: pick it at your login screen, or run reaper-session from a TTY. Your
# own ~/.config/hypr, display manager, bootloader and packages stay as they are.
#
#   ./install-rice.sh            asks what to add, shows the plan, then installs
#   ./install-rice.sh --yes      the defaults, no questions (desktop, plus the
#                                companion if a deathreaper checkout is found)
#   ./install-rice.sh --splash   also set the Reaper boot splash (Plymouth)
#   ./install-rice.sh --remove   take back everything this script added
#
# Run it as your normal user from a clone of this repo; it asks for sudo only
# to install and remove packages.
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
state="${XDG_STATE_HOME:-$HOME/.local/state}/reaper-os"
record="$state/rice-installed"
banner="$here/profile/airootfs/usr/local/share/reaper-os/install/banner.ans"

# The moodboard palette, when the terminal can show it.
if [[ -t 1 && ${COLORTERM:-} =~ ^(truecolor|24bit)$ ]]; then
    bone=$'\e[38;2;235;207;177m'; stone=$'\e[38;2;135;119;109m'; rust=$'\e[38;2;199;88;46m'
    ochre=$'\e[38;2;189;142;89m'; off=$'\e[0m'
else
    bone=""; stone=""; rust=""; ochre=""; off=""
fi
say() { printf '  %s\n' "$*"; }
note() { printf '  %s%s%s\n' "$stone" "$*" "$off"; }
warn() { printf '  %s%s%s\n' "$rust" "$*" "$off" >&2; }
step() { printf '\n  %s%s%s\n' "$ochre" "$*" "$off"; }
ask() {   # ask "question" default(y|n) -> 0 for yes
    local a d=$2
    if [[ $yes == 1 ]]; then [[ $d == y ]]; return; fi
    read -r -p "  $1 [$([[ $d == y ]] && echo Y/n || echo y/N)] " a || true
    a=${a:-$d}
    [[ ${a,,} == y* ]]
}

yes=0; splash=ask; mode=install
for arg in "$@"; do
    case $arg in
        --yes|-y) yes=1 ;;
        --splash) splash=y ;;
        --no-splash) splash=n ;;
        --remove|--uninstall) mode=remove ;;
        -h|--help) sed -n '2,15p' "$0"; exit 0 ;;
        *) warn "Unknown option: $arg"; sed -n '2,15p' "$0"; exit 2 ;;
    esac
done

banner_show() {
    echo
    if [[ -n $off && -f $banner ]]; then cat "$banner"; else say "${bone}REAPER OS${off}"; fi
    echo
}

if [[ $EUID -eq 0 ]]; then
    warn "Run this as your normal user, not root; it asks for sudo when it needs it."
    exit 1
fi
if [[ ! -f /etc/arch-release ]] || ! command -v pacman >/dev/null; then
    warn "This puts the rice on Arch Linux, and this doesn't look like Arch."
    exit 1
fi

remove() {
    banner_show
    if [[ ! -f $record ]]; then
        warn "Nothing to take back: this script hasn't installed the rice for $USER."
        exit 1
    fi
    local pkgs=() theme=""
    while IFS='=' read -r key val; do
        case $key in
            package) pacman -Qq "$val" >/dev/null 2>&1 && pkgs+=("$val") ;;
            plymouth_before) theme=$val ;;
        esac
    done < "$record"
    step "Taking the rice back off"
    if [[ ${#pkgs[@]} -gt 0 ]]; then
        say "Removing: ${pkgs[*]}"
        sudo pacman -Rns "${pkgs[@]}"
    fi
    if [[ -n $theme ]] && command -v plymouth-set-default-theme >/dev/null; then
        say "Putting the boot splash back to $theme"
        sudo plymouth-set-default-theme -R "$theme" || warn "Couldn't reset the splash; run: sudo plymouth-set-default-theme -R $theme"
    fi
    rm -f "$record"
    note "Done. Anything you put in ~/.config/reaper-os is still there for you to delete."
}

install() {
    banner_show
    say "${bone}Just the rice.${off} This adds a Reaper OS session beside your own."
    note "Your ~/.config/hypr, login screen, bootloader and packages stay as they are."

    local companion=n src="${DEATHREAPER_SRC:-$HOME/deathreaper}"
    step "What to add"
    say "The desktop: the living graveyard, bar, launcher, quick settings, lock, notifications."
    if [[ -d $src/.git ]]; then
        ask "Add the reaper companion too (built from $src)?" y && companion=y
    else
        note "The reaper companion needs a deathreaper checkout (set DEATHREAPER_SRC); skipping it."
    fi
    if [[ $splash == ask ]]; then
        splash=n
        if [[ $yes == 0 ]]; then
            ask "Set the Reaper boot splash too? (Plymouth; rebuilds your initramfs)" n && splash=y
        fi
    fi
    local bt=n
    if ! systemctl is-enabled bluetooth.service >/dev/null 2>&1; then
        ask "Turn on Bluetooth (quick settings has a tile for it)?" n && bt=y
    fi

    # What an earlier rice left behind (its bar's service, a dead dotfiles
    # link, a portal setting) breaks a new one more often than anything else.
    local clean=n
    step "Left over from another rice"
    if bash "$here/packages/reaper-os-desktop/reaper-clean" >/tmp/reaper-clean.$$ 2>&1; then
        note "Nothing found."
    else
        sed 1d /tmp/reaper-clean.$$ | sed '$d'
        note "Say no if you still use that rice: these stay as they are."
        if [[ $yes == 0 ]]; then ask "Clear them away? Files are moved, not deleted." y && clean=y; fi
    fi
    rm -f /tmp/reaper-clean.$$

    local pkgs=(reaper-os-desktop)
    [[ $companion == y ]] && pkgs=(deathreaper "${pkgs[@]}")
    [[ $splash == y ]] && pkgs+=(reaper-os-plymouth)
    step "The plan"
    say "Build and install: ${pkgs[*]}"
    say "Bring your system up to date first (pacman -Syu), as Arch needs before adding packages."
    say "pacman pulls in what they need from your repos (hyprland, quickshell, hyprlock, ...),"
    say "and the file picker apps ask for (xdg-desktop-portal-gtk), if you don't have it."
    [[ $splash == y ]] && say "Make the Reaper splash the default, keeping a note of yours to put back."
    [[ $bt == y ]] && say "Enable bluetooth.service."
    [[ $clean == y ]] && say "Clear away what the old rice left (reaper-clean --undo puts it back)."
    say "Undo it all later with ./install-rice.sh --remove"
    if [[ $yes == 0 ]]; then
        ask "Go ahead?" y || { note "Nothing changed."; exit 0; }
    fi

    [[ $clean == y ]] && bash "$here/packages/reaper-os-desktop/reaper-clean" --fix
    step "Building"
    # The portal's file picker: without it, picking a file in many apps does nothing.
    sudo pacman -Syu --needed base-devel git xdg-desktop-portal-gtk
    # Global on purpose: the EXIT trap runs after this function has returned.
    dest="$(mktemp -d)"
    trap 'rm -rf "${dest:-}"' EXIT
    if [[ $companion == y ]]; then
        (cd "$here/packages/deathreaper" && DEATHREAPER_SRC="$src" PKGDEST="$dest" \
            makepkg --syncdeps --clean --cleanbuild --force --noconfirm)
    fi
    for p in reaper-os-desktop reaper-os-plymouth; do
        [[ $p == reaper-os-plymouth && $splash != y ]] && continue
        (cd "$here/packages/$p" && PKGDEST="$dest" makepkg --nodeps --clean --cleanbuild --force --noconfirm)
    done

    step "Installing"
    local before=""
    if [[ $splash == y ]] && command -v plymouth-set-default-theme >/dev/null; then
        before="$(plymouth-set-default-theme 2>/dev/null || true)"
    fi
    sudo pacman -U --needed "$dest"/*.pkg.tar.zst
    mkdir -p "$state"
    {
        for p in "${pkgs[@]}"; do echo "package=$p"; done
        echo "src=$here"   # reaper-update rebuilds from this checkout
        [[ -n $before && $before != reaper ]] && echo "plymouth_before=$before"
        echo "installed=$(date -Iseconds)"
    } > "$record"
    if [[ $splash == y ]]; then
        if grep -Eq '^HOOKS=.*\bplymouth\b' /etc/mkinitcpio.conf 2>/dev/null \
           || grep -Eqs '\bplymouth\b' /etc/mkinitcpio.conf.d/*.conf; then
            sudo plymouth-set-default-theme -R reaper || warn "Couldn't set the splash; run: sudo plymouth-set-default-theme -R reaper"
        else
            sudo plymouth-set-default-theme reaper || true
            warn "Plymouth isn't in your initramfs hooks, so the splash won't show yet."
            note "Add plymouth to HOOKS in /etc/mkinitcpio.conf, add 'splash' to your kernel line, then: sudo mkinitcpio -P"
        fi
    fi
    [[ $bt == y ]] && sudo systemctl enable --now bluetooth.service

    step "The reaper is waiting"
    say "Log out and pick ${bone}Reaper OS${off} at your login screen, or run ${bone}reaper-session${off} from a TTY."
    note "To change the Reaper session's Hyprland config, make ~/.config/reaper-os/hyprland.lua"
    note "(it can require(\"/usr/share/reaper-os/hypr/hyprland\") and add to it); your own Hyprland setup is not touched."
}

if [[ $mode == remove ]]; then remove; else install; fi
