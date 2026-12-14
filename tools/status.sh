#!/usr/bin/env bash
# Status of this machine's slots: what runs on each slot's CPUs, memory, recent runs, DONE count per genome.
# Read-only.   bash tools/status.sh [genome]
REPO=$(cd "$(dirname "$0")/.." && pwd)
source "${MACHINE_ENV:-$REPO/config/machine.env}"
cd "$BASE" || exit 1
echo "=== $MACHINE  $(date '+%a %d %b %H:%M') ==="
free -g | awk 'NR==2{printf "memory: used %d GB, available %d GB of %d GB\n",$3,$7,$2}'
echo "load: $(cut -d' ' -f1-3 /proc/loadavg)"
tmux has-session -t watchdog 2>/dev/null && echo "memory watchdog: ON | $(tail -1 runs/watchdog.log 2>/dev/null | cut -c1-90)" || echo "memory watchdog: OFF"
echo
for s in $SLOTS; do
  name=${s%%=*}; v=${s#*=}; cpus=${v%%:*}; hit=""
  for c in $(docker ps -q); do
    [ "$(docker inspect -f '{{.HostConfig.CpusetCpus}}' "$c")" = "$cpus" ] || continue; hit=1
    img=$(docker inspect -f '{{.Config.Image}}' "$c" | sed 's|.*/||; s|@sha256:\(.\{12\}\).*|@\1|')
    echo "slot $name ($cpus): BUSY $img  $(docker stats --no-stream --format 'CPU {{.CPUPerc}} MEM {{.MemUsage}}' "$c")  up $(docker ps -f id="$c" --format '{{.RunningFor}}')"
  done
  [ -n "$hit" ] || echo "slot $name ($cpus): FREE"
done
others=$(docker ps --format '{{.ID}}' | while read -r c; do cs=$(docker inspect -f '{{.HostConfig.CpusetCpus}}' "$c"); [[ " $(for s in $SLOTS; do v=${s#*=}; printf '%s ' "${v%%:*}"; done)" == *" $cs "* ]] || echo x; done | wc -l)
echo "other containers (not ours): $others"
[ "${SEQUENCER_CHECK:-0}" = 1 ] && nvidia-smi --query-compute-apps=process_name,used_memory --format=csv,noheader 2>/dev/null | sed 's/^/GPU: /'
echo; echo "--- last 5 runs (runs/run_log_$MACHINE.csv)"
tail -5 "runs/run_log_$MACHINE.csv" 2>/dev/null | cut -d, -f2,3,4,6,7 | column -t -s,
if [ -n "${1:-}" ]; then
  echo; echo "--- DONE for $1:"; for d in runs/*/"$1"; do [ -f "$d/DONE" ] && printf 'DONE  ' || printf '....  '; echo "${d#runs/}"; done
fi
