#!/usr/bin/env bash
# Rebuilds the data and strings of the station-management area, then imports.
# merge_strings.py only adds keys, so a changed text needs the old line out of strings.csv first: every key of
# the area is dropped from strings.csv and merged again from localization/parts/station_mgmt.csv.
set -euo pipefail
cd "$(dirname "$0")/../.."
OLD_PART="$(mktemp)"
cp localization/parts/station_mgmt.csv "$OLD_PART" 2>/dev/null || true
python3 tools/station/build_station_data.py
python3 - "$OLD_PART" <<'PY'
import csv, sys
part = [row[0] for row in csv.reader(open("localization/parts/station_mgmt.csv", encoding="utf-8")) if row]
old = [row[0] for row in csv.reader(open(sys.argv[1], encoding="utf-8")) if row]
keys = (set(part) | set(old)) - {"keys"}
lines = open("localization/strings.csv", encoding="utf-8").read().splitlines(keepends=True)
kept = [line for line in lines if line.split(",", 1)[0] not in keys]
open("localization/strings.csv", "w", encoding="utf-8").writelines(kept)
PY
rm -f "$OLD_PART"
python3 tools/merge_strings.py | tail -1
timeout 300 godot --headless --path . --import 2>&1 | grep -E "ERROR|WARNING" || true
