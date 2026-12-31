#!/bin/bash
# Builds dist/TrumdorPolice_stageN_vX.Y.zip from a fresh export. Usage: tools/release/make_zip.sh stage1 0.2 [--quick]
# Before the zip: unit tests, content check, and the exported pack itself (every mission with the bot, tools/ci/play_pack.sh).
# --quick leaves out the unit tests and the missions (only when they just passed on this very commit).
set -eu
cd "$(dirname "$0")/../.."
godot --headless --path . --import
python3 tools/content_check.py
mkdir -p build dist
godot --headless --path . --export-release "Windows Desktop" build/TrumdorPolice.exe
godot --headless --path . --export-pack "Windows Desktop" build/game.pck
if [ "${3:-}" != "--quick" ]; then
	tools/ci/test_parallel.sh 4
	tools/ci/play_pack.sh build/game.pck 3 all
fi
python3 tools/release/pack_zip.py "dist/TrumdorPolice_$1_v$2.zip"
sha256sum "dist/TrumdorPolice_$1_v$2.zip"
