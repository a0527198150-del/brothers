#!/usr/bin/env bash
# Runs the whole unit suite in parallel shards (one Godot process per shard, each with its own user:// dir).
#   tools/ci/test_parallel.sh [shards=4]
# Exit code 1 when any test fails. Logs: $TMPDIR/trumdor_tests_<pid>/
set -u
cd "$(dirname "$0")/../.."
SHARDS="${1:-4}"
OUT="$(mktemp -d "${TMPDIR:-/tmp}/trumdor_tests_XXXXXX")"
pids=()
for ((i = 0; i < SHARDS; i++)); do
	mkdir -p "$OUT/data$i"
	XDG_DATA_HOME="$OUT/data$i" timeout 900 godot --headless --path . -s res://tests/run_tests.gd -- "--shard=$i/$SHARDS" >"$OUT/$i.log" 2>&1 &
	pids+=($!)
done
rc=0
for p in "${pids[@]}"; do wait "$p" || rc=1; done
grep -h "^== .* passed" "$OUT"/*.log | awk '{p+=$2; f+=$4} END {print "TOTAL: " p " passed, " f " failed"}'
grep -h -A6 "^  FAIL" "$OUT"/*.log
grep -hE "SCRIPT ERROR|Parse Error" "$OUT"/*.log | sort | uniq -c | sort -rn | head -20
for ((i = 0; i < SHARDS; i++)); do grep -q "^== .* passed" "$OUT/$i.log" || { echo "shard $i did not finish: $OUT/$i.log"; tail -5 "$OUT/$i.log"; rc=1; }; done
echo "logs: $OUT"
exit $rc
