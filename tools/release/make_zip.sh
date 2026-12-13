#!/bin/sh
# Builds dist/TrumdorPolice_stageN_vX.Y.zip from a fresh export. Usage: tools/release/make_zip.sh stage0 0.1
set -e
cd "$(dirname "$0")/../.."
godot --headless --path . --import
godot --headless --path . -s res://tests/run_tests.gd
python3 tools/content_check.py
mkdir -p build dist /tmp/trumdor_pkg
godot --headless --path . --export-release "Windows Desktop" build/TrumdorPolice.exe
rm -rf /tmp/trumdor_pkg/*
cp build/TrumdorPolice.exe tools/release/*.txt tools/release/*.bat /tmp/trumdor_pkg/
python3 -c "import zipfile,os,sys;z=zipfile.ZipFile(sys.argv[1],'w',zipfile.ZIP_DEFLATED,compresslevel=9);[z.write(os.path.join('/tmp/trumdor_pkg',f),f) for f in sorted(os.listdir('/tmp/trumdor_pkg'))];z.close()" "dist/TrumdorPolice_$1_v$2.zip"
sha256sum "dist/TrumdorPolice_$1_v$2.zip"
