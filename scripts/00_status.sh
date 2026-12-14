#!/usr/bin/env bash
# Status of all four slots on prom: what runs on each slot's CPUs, memory, and progress of the current jobs.
# Read-only (never attaches to tmux).   bash /data/rkalendar/benchmark2/scripts/00_status.sh
cd /data/rkalendar/benchmark2

slot() {   # cpuset -> container on those CPUs, with CPU and memory use
  local hit=""
  for c in $(docker ps -q); do
    [ "$(docker inspect -f '{{.HostConfig.CpusetCpus}}' $c)" = "$1" ] || continue
    hit=1
    echo "  BUSY  $(docker inspect -f '{{.Config.Image}}' $c | sed 's|.*/||;s|@.*||')  $(docker stats --no-stream --format 'CPU {{.CPUPerc}}  MEM {{.MemUsage}}' $c)  up $(docker ps -f id=$c --format '{{.RunningFor}}')"
  done
  [ -n "$hit" ] || echo "  FREE"
}
last() { tmux capture-pane -pt "$1" 2>/dev/null | grep -v '^$' | grep -v '^(base)' | tail -1 | cut -c1-95; }

echo "=== $(date '+%a %d %b %H:%M') ==="
free -g | awk 'NR==2{printf "machine memory: used %d GB, available %d GB of %d GB\n",$3,$7,$2}'
if tmux has-session -t watchdog 2>/dev/null; then
  echo "memory watchdog: ON | last: $(tail -1 runs/watchdog.log 2>/dev/null | cut -c1-90)"
else
  echo "memory watchdog: OFF  (start: tmux new -d -s watchdog \"bash $PWD/scripts/00_memory_watchdog.sh\")"
fi
echo

echo "--- Slot A (40-55): HiTE ---"
slot 40-55
for g in chr21 chm13; do
  L=runs/hite/$g/hite.log; [ -f "$L" ] || continue
  echo "  $g: $(grep -v '^\s*$' $L | tail -1 | cut -c1-90)"
done
echo "  session: $(last hite)"

echo "--- Slot B (64-79) ---"
slot 64-79
echo "  session: $(last slotB)"

echo "--- Slot C (0-15): TRASH, per-chromosome files ---"
slot 0-15
L=runs/trash_perchrom/chm13/trash.log
[ -f "$L" ] && echo "  chromosomes started: $(grep -c 'Working on sequence' $L)/24 | last: $(grep -v '^\s*$' $L | tail -1 | cut -c1-70)"
echo "  session: $(last slotC)"

echo "--- Slot D (16-31): Earl Grey ---"
slot 16-31
for g in chr21 chm13; do
  L=runs/earlgrey/$g/earlgrey.log; [ -f "$L" ] || continue
  echo "  $g stage: $(grep -E '<<<|RepeatModeler Round|ERROR' $L | tail -1 | sed 's/^\s*//' | cut -c1-85)"
done
echo "  session: $(last earlgrey)"

echo
echo "--- Not ours (for context) ---"
docker ps --format '{{.Image}}' | grep -v -E "tetools|edta|earlgrey|hite|trash|srf|biocontainers" | sed 's/:sha[0-9a-f]*$//; s/@sha256:.*//' | sort | uniq -c | awk '{printf "  %3d container(s)  %s\n", $1, $2}'
nvidia-smi --query-compute-apps=process_name,used_memory --format=csv,noheader 2>/dev/null | sort -u | sed 's/^/  GPU: /'
