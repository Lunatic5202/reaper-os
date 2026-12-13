#!/usr/bin/env bash
# Names the next release: ./bump-release.sh 0.2 Gravebloom
# Writes release.conf, the live and installed os-release, the ISO's name,
# and starts a CHANGELOG.md section for it. With no arguments it only
# rewrites those from release.conf (what check.sh's "release name" expects).
set -euo pipefail
cd "$(dirname "$0")"

if [[ $# -eq 2 ]]; then
    [[ $1 =~ ^[0-9]+(\.[0-9]+){1,2}$ ]] || { echo "version looks like 0.2 or 1.0.1" >&2; exit 1; }
    [[ $2 =~ ^[A-Z][a-z]+$ ]] || { echo "name is one capitalised word, like Gravebloom" >&2; exit 1; }
    sed -i "s/^VERSION_ID=.*/VERSION_ID=$1/; s/^VERSION_NAME=.*/VERSION_NAME=$2/" release.conf
elif [[ $# -ne 0 ]]; then
    echo "usage: $0 [version Name]" >&2; exit 1
fi
# shellcheck source=release.conf
. ./release.conf
code=${VERSION_NAME,,}

python3 - "$VERSION_ID" "$VERSION_NAME" "$code" <<'PY'
import json, re, sys
ver, name, code = sys.argv[1:]
osr = "profile/airootfs/usr/local/share/reaper-os/os-release"
lines = [l for l in open(osr).read().splitlines()
         if not re.match(r"(PRETTY_NAME|VERSION|VERSION_ID|VERSION_CODENAME)=", l)]
i = lines.index('NAME="Reaper OS"') + 1
lines[i:i] = [f'PRETTY_NAME="Reaper OS {ver} {name}"', f'VERSION="{ver} ({name})"',
              f'VERSION_ID={ver}', f'VERSION_CODENAME={code}']
text = "\n".join(lines) + "\n"
open(osr, "w").write(text)

cfg = "profile/airootfs/usr/local/share/reaper-os/install/user_configuration.json"
c = json.load(open(cfg))
head = "install -Dm644 /dev/stdin /etc/reaper-os/os-release <<'OSREL'\n"
c["custom_commands"] = [head + text + "OSREL" if x.startswith(head) else x
                        for x in c["custom_commands"]]
with open(cfg, "w") as f:
    json.dump(c, f, indent=2, ensure_ascii=False); f.write("\n")

pd = "profile/profiledef.sh"
s = open(pd).read()
s = re.sub(r'^iso_application=.*$', f'iso_application="Reaper OS {ver} {name} live medium"', s, flags=re.M)
s = re.sub(r'^iso_version=.*$',
           f'iso_version="{ver}-{code}-$(date --date="@${{SOURCE_DATE_EPOCH:-$(date +%s)}}" +%Y.%m.%d)"',
           s, flags=re.M)
open(pd, "w").write(s)

log = "CHANGELOG.md"
s = open(log).read()
if not re.search(rf"^## {re.escape(ver)} ", s, flags=re.M):
    s = s.replace("\n## ", f"\n## {ver} {name}\n\n- \n\n## ", 1)
    open(log, "w").write(s)
PY
echo "Next release: Reaper OS $VERSION_ID $VERSION_NAME. Fill in its CHANGELOG.md section."
