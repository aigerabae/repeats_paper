#!/usr/bin/env bash
# hite_watchdog.sh: restart HiTE with RESUME=1 when it hangs.
# Why: HiTE 3.3.3 on CHM13 randomly deadlocks at the start of step 3.1 (coarse_boundary.py):
#      all worker processes sit at 0 CPU time forever. A resume (--recover 1) gets past it.
# Hang = EITHER container CPU < 5% for 60 min in a row AND no file written in out/ or tmp/ for >= 60 min,
#        OR no file written in out/ or tmp/ for >= 6 h, whatever the CPU.
#        The second rule was added 2026-12-09: a leftover HelitronScanner java process (from an earlier
#        step 3.3) kept one core at 100% for 42 h, which hid a step-3.1 hang in chunk 0 from the first rule.
# Only resumes runs the watchdog stopped itself. If HiTE exits on its own without DONE, it reports and exits.
# Every hang is written to runs/hite/<genome>/watchdog.log with the time of the last file write
# (= when the hang began), for the paper's accounting of lost time.
#
# Start HiTE first (scripts/11_te_hite.sh <genome>), then the watchdog, each in its own tmux session:
#   tmux new -s hite_wd
#   bash tools/hite_watchdog.sh <genome>
#   Ctrl-b d
set -uo pipefail
REPO=$(cd "$(dirname "$0")/.." && pwd)
source "${MACHINE_ENV:-$REPO/config/machine.env}"
GENOME=${1:?genome name (row of config/genomes.tsv)}
OUT=$BASE/runs/hite/$GENOME
TMPD=$BASE/tmp/hite_$GENOME
WLOG=$OUT/watchdog.log
INTERVAL=300        # seconds between checks
LOW_CPU=5           # % container CPU counted as idle
NEED_LOW=12         # consecutive idle checks (12 x 5 min = 60 min)
QUIET_MIN=60        # minutes without any file written
QUIET_HARD_MIN=360  # no file written for 6 h = hang regardless of CPU
MAX_HANGS=8         # give up after this many hangs (something else is wrong)
RETRY_WAIT=1800     # if a resume is refused (e.g. sequencer busy), retry after 30 min

low=0; pending=0; attempt=0
hangs=$(grep -c "HANG #" "$WLOG" 2>/dev/null); hangs=${hangs:-0}   # continue numbering across watchdog restarts
say() { echo "$(date -Iseconds) $*" | tee -a "$WLOG"; }
cid() { docker ps --format '{{.ID}} {{.Image}}' | awk '$2 ~ /kanghu\/hite/ {print $1; exit}'; }
script_running() { pgrep -f "11_te_hite.sh $GENOME( |\$)" >/dev/null; }
newest_age_min() {
  local t; t=$(find "$OUT/out" "$TMPD" -type f -printf '%T@\n' 2>/dev/null | sort -n | tail -1)
  [ -z "$t" ] && { echo 0; return; }
  echo $(( ( $(date +%s) - ${t%.*} ) / 60 ))
}
launch() {
  attempt=$((attempt+1))
  tmux new -d -s "hite_r${hangs}_${attempt}" \
    "cd $REPO; RESUME=1 SLOT=${HITE_SLOT:-} bash scripts/11_te_hite.sh $GENOME; exec bash"
  say "launched resume (hang #$hangs, attempt $attempt) in tmux session hite_r${hangs}_${attempt}"
}

say "watchdog started (pid $$) for HiTE on $GENOME; hangs so far: $hangs"
while true; do
  if [ -f "$OUT/DONE" ]; then say "DONE found. HiTE finished; watchdog restarts: $hangs. Exiting."; exit 0; fi
  C=$(cid)

  if [ -z "$C" ]; then
    if [ $pending = 1 ]; then
      if ! script_running; then launch; sleep $RETRY_WAIT; continue; fi
    elif ! script_running; then
      say "HiTE container is gone, no DONE, and the watchdog did not stop it: check $OUT/hite.log. Exiting."
      exit 1
    fi
    sleep $INTERVAL; continue
  fi

  pending=0; attempt=0
  CPU=$(docker stats --no-stream --format '{{.CPUPerc}}' "$C" | tr -d '%'); CPU=${CPU%.*}
  AGE=$(newest_age_min)
  if [ "${CPU:-0}" -lt $LOW_CPU ] && [ "$AGE" -ge $QUIET_MIN ]; then low=$((low+1)); else low=0; fi

  if [ $low -ge $NEED_LOW ] || [ "$AGE" -ge $QUIET_HARD_MIN ]; then
    hangs=$((hangs+1))
    RULE="CPU ${CPU}% for $((low*INTERVAL/60)) min"; [ "$AGE" -ge $QUIET_HARD_MIN ] && RULE="no file written for >= 6 h (CPU ${CPU}%)"
    say "HANG #$hangs [$RULE]: no file written for $AGE min (hang began ~$(date -d "-$AGE min" -Iseconds)); last step: $(grep 'INFO' "$OUT/hite.log" | tail -1 | cut -c1-140)"
    docker stop "$C" >/dev/null && say "stopped container $C"
    while script_running; do sleep 10; done      # let 11_te_hite.sh log the stopped segment
    if [ $hangs -ge $MAX_HANGS ]; then say "reached $MAX_HANGS hangs; not resuming. Exiting."; exit 1; fi
    pending=1; low=0
    continue
  fi
  sleep $INTERVAL
done
