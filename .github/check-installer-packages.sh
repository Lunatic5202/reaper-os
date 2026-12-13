#!/usr/bin/env bash
# Runs in the Arch container before the build: every package the installer can
# ask for (its own list and everything plan.py adds for the three questions)
# must exist in the Arch repos, multilib included, and foot must accept the
# terminal theme. A renamed package fails here instead of on someone's install.
set -euo pipefail
cd /src
inst=profile/airootfs/usr/local/share/reaper-os/install
conf=/tmp/pacman-multilib.conf
cp /etc/pacman.conf "$conf"
grep -q '^\[multilib\]' "$conf" || printf '\n[multilib]\nInclude = /etc/pacman.d/mirrorlist\n' >> "$conf"
pacman -S --noconfirm --needed python foot >/dev/null
grep -n -A1 "multilib\]" "$conf"
pacman --config "$conf" -Sy --noconfirm | { grep -i multilib || true; }

names=()
while read -r n; do names+=("$n"); done < <(
    for combo in "GPU=nvidia INTEL=1 AMD=1 LOC=ja_JP" "GPU=nouveau LOC=zh_CN" "GPU= LOC=ko_KR" "GPU= INTEL=1 LOC=hi_IN UI=1"; do
        env $combo USES="everyday coding gaming creative accessibility phone" \
            python3 "$inst/plan.py" "$inst/user_configuration.json" /tmp/plan.json
        python3 - /tmp/plan.json <<'PY'
import json, re, sys
c = json.load(open(sys.argv[1]))
for p in c["packages"]:
    print(p)
for cmd in c["custom_commands"]:
    for m in re.finditer(r"pacman -S --noconfirm --needed ([^|]+?) \|\|", cmd):
        print("\n".join(m.group(1).split()))
PY
    done | sort -u)

# Reaper OS's own packages come from the local repo, not Arch.
missing=()
for n in "${names[@]}"; do
    case $n in deathreaper|reaper-os-*) continue ;; esac
    pacman --config "$conf" -Si "$n" >/dev/null 2>&1 \
        || pacman --config "$conf" -Sg "$n" >/dev/null 2>&1 \
        || missing+=("$n")
done
echo "== Installer packages: ${#names[@]} checked"
if (( ${#missing[@]} )); then
    echo "::error::Not in the Arch repos: ${missing[*]}"
    exit 1
fi


foot --check-config --config=packages/reaper-os-desktop/foot/reaper-os.ini \
    || { echo "::error::foot rejects the Reaper OS terminal theme"; exit 1; }
echo "== foot accepts the terminal theme"
