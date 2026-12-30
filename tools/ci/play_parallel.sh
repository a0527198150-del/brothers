#!/usr/bin/env bash
# Plays missions with the bot in several processes (tests/play/run_play.gd).
#   tools/ci/play_parallel.sh [shards] [what...]      e.g. 2 all | 3 chapter=1 | 2 story side
# Prints the result lines of every shard; exit code 0 = all passed.
set -u -o pipefail
cd "$(dirname "$0")/../.."
shards="${1:-2}"; shift || true
[ $# -eq 0 ] && set -- all
logs="$(mktemp -d)"
pids=()
for ((i = 0; i < shards; i++)); do
	timeout 1500 godot --headless --fixed-fps 30 --path . -s res://tests/play/run_play.gd -- "$@" "--shard=$i/$shards" >"$logs/$i.log" 2>&1 &
	pids+=($!)
done
bad=0
for ((i = 0; i < shards; i++)); do
	wait "${pids[$i]}" || bad=1
	grep -E "^  (PASS|FAIL)|^        |SCRIPT ERROR|^== [0-9]|FAILED" "$logs/$i.log" || { echo "shard $i gave nothing:"; tail -5 "$logs/$i.log"; bad=1; }
	if grep -q "SCRIPT ERROR" "$logs/$i.log"; then bad=1; echo "script errors, see $logs/$i.log"; fi
done
[ "$bad" -eq 0 ] && rm -rf "$logs"
exit "$bad"
