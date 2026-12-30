#!/bin/bash
# Plays missions with the bot against an exported pack, not the source tree (an export has other files and listings):
#   godot --headless --path . --export-pack "Windows Desktop" build/game.pck
#   tools/ci/play_pack.sh [build/game.pck] [shards] [what...]      e.g. build/game.pck 3 all
# Only run_play.gd comes from the source tree. A script error, a warning about a missing file or a crash at exit fails.
set -u
root="$(cd "$(dirname "$0")/../.." && pwd)"
pack="$(realpath "${1:-$root/build/game.pck}")"; shift || true
shards="${1:-3}"; shift || true
[ $# -eq 0 ] && set -- all
work="$(mktemp -d)"
cp "$root/tests/play/run_play.gd" "$work/"
pids=()
for ((i = 0; i < shards; i++)); do
	mkdir -p "$work/$i"
	(cd "$work/$i" && XDG_DATA_HOME="$work/$i" timeout 1500 godot --headless --fixed-fps 30 --main-pack "$pack" -s "$work/run_play.gd" -- "$@" "--shard=$i/$shards" >"$work/$i.log" 2>&1) &
	pids+=($!)
done
bad=0
for ((i = 0; i < shards; i++)); do
	wait "${pids[$i]}" || { bad=1; echo "shard $i: exit code $?"; }
	grep -E "^  (PASS|FAIL)|^        |^== [0-9]|FAILED" "$work/$i.log"
	if grep -E "ERROR|WARNING" "$work/$i.log" | sort | uniq -c | head -20 | grep .; then bad=1; fi
done
[ "$bad" -eq 0 ] && rm -rf "$work" || echo "logs: $work"
exit "$bad"
