#!/usr/bin/env bash
# Builds the SKULLRUN website into ./build:
#   build/index.html ...  the landing page (copied from website/)
#   build/play/           the game, exported for the web by Godot
#                         (plus play/fullscreen.js, the full screen button for phones)
# Usage: website/build.sh [path-to-godot]   (needs Godot 4.3 + its web export templates)
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${1:-godot}"

rm -rf build
mkdir -p build/play
# First run imports fonts/images (it may print errors before the import is done).
"$GODOT" --headless --path . --import || true
"$GODOT" --headless --path . --export-release "Web" build/play/index.html
test -s build/play/index.wasm
test -s build/play/index.pck
# give the game data a new name for every version so browsers don't keep an old copy
python3 website/cache_bust.py build/play
# the music as MP3s for the browser's own player (website/play/music.js), so game lag can't stutter it
python3 website/web_music.py build/play

cp -r website/. build/
rm -f build/build.sh build/.gdignore build/gen_levels.py build/cache_bust.py build/web_music.py
python3 website/gen_levels.py build/index.html
touch build/.nojekyll
echo "Website built in ./build"
