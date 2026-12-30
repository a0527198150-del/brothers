#!/bin/bash
# Rebuilds the whole city (all seven districts, side by side). Usage: tools/build_city.sh [district ...]
# First the layouts one after the other (each district's roads need its neighbours'), then the chunks in parallel.
set -o pipefail
cd "$(dirname "$0")/.." || exit 1
ALL="south_quarter old_market industrial harbor downtown hill outskirts"
LIST="${*:-$ALL}"
for d in $LIST; do
	timeout 120 godot --headless --path . -s res://world/generator/district_build.gd -- --district="$d" --layout-only | grep -v "^Godot\|^$" || exit 1
done
fail=0
printf "%s\n" $LIST | xargs -P "${CITY_JOBS:-4}" -I{} sh -c \
	'timeout 900 godot --headless --path . -s res://world/generator/district_build.gd -- --district={} --bake-only | grep -v "^Godot\|^$" || exit 255' || fail=1
du -sh world/chunks world/hlod
exit $fail
