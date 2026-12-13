#!/usr/bin/env bash
# Copies the desktop's scenes, the reaper's sprites and the pixel font into the
# website, so the site always shows the same art as the desktop.
set -euo pipefail
cd "$(dirname "$0")/.."
src=packages/reaper-os-desktop
dst=site/assets
for d in scene scene-day scene-dusk scene-dawn; do
    rm -rf "${dst:?}/$d"; mkdir -p "$dst/$d"
    cp "$src/$d"/*.png "$src/$d/scene.json" "$dst/$d/"
done
rm -rf "${dst:?}/reaper"; mkdir -p "$dst/reaper"
cp "$src"/companion/reaper-*.png "$src/companion/reaper.json" "$dst/reaper/"
cp "$src/lock/font.png" "$dst/font.png"
echo "site assets refreshed"
