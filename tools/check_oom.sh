#!/usr/bin/env bash
# List every memory kill in the kernel log since a date, with the benchmark run that was going at that time.
# A tool can lose worker processes to the kernel and still exit 0 (TRASH did); the run scripts check their
# own container, but run this after any batch and before scoring.
#   bash tools/check_oom.sh 2026-11-20
REPO=$(cd "$(dirname "$0")/.." && pwd)
source "${MACHINE_ENV:-$REPO/config/machine.env}"
SINCE=${1:?date, e.g. 2026-11-20}
journalctl -k --since "$SINCE" 2>/dev/null | grep "Memory cgroup out of memory: Killed process" \
| while read -r mon day hms rest; do
    t=$(date -d "$mon $day $hms" +%Y-%m-%dT%H:%M 2>/dev/null)
    proc=$(echo "$rest" | grep -o '([^)]*)' | head -1)
    rss=$(echo "$rest" | grep -o 'anon-rss:[0-9]*' | cut -d: -f2)
    runs=$(awk -F, -v t="$t" 'NR>1 && substr($4,1,16) <= t && substr($5,1,16) >= t {printf "%s/%s ", $2, $3}' "$BASE"/runs/run_log_*.csv 2>/dev/null)
    printf '%s  %-10s %6.1f GB   runs active: %s\n' "$t" "$proc" "$(awk -v r="${rss:-0}" 'BEGIN{print r/1048576}')" "${runs:-none of ours}"
  done
echo "(a kill during one of our runs: check that run's output, e.g. the number of sequences with results)"
