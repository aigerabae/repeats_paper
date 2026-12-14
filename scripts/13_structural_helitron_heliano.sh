#!/usr/bin/env bash
# HELIANO (Helitron-like element annotator) on one genome, on prom.
# Default settings; 16 CPUs, 56 GB, no swap; timing inside the container.
# Picks the first free CPU slot automatically (order C, A, B, D: D is kept for an EDTA rerun if possible).
# Marked DONE only if it exits 0 AND RC.representative.bed exists.
#   Empty bed = "EMPTY" marker as well, for review (few Helitrons in human is a possible real result).
# Usage: [SLOT=A|B|C|D] bash 13_structural_helitron_heliano.sh <genome_name> <fasta relative to BASE>
set -uo pipefail
GENOME=${1:?genome name}
FASTA_REL=${2:?fasta path relative to BASE}
BASE=/data/rkalendar/benchmark2
TAG=quay.io/biocontainers/heliano:1.3.1--hdfd78af_1
MEM=56g
THREADS=16
OUT=runs/heliano/$GENOME
LOG=$BASE/runs/run_log_prom.csv
[ "$GENOME" = test ] && LOG=$BASE/runs/run_log_test.csv

# --- slot table: name cpus numa-node ---
declare -A SLOT_CPUS=( [A]=40-55 [B]=64-79 [C]=0-15 [D]=16-31 )
declare -A SLOT_MEMS=( [A]=1     [B]=1     [C]=0    [D]=0     )
ORDER="C A B D"

# CPUs used by running containers (expanded to single numbers)
expand() { echo "$1" | tr ',' '\n' | awk -F- 'NF==2{for(i=$1;i<=$2;i++)print i;next}NF==1&&$1!=""{print $1}'; }
used_cpus() {
  for c in $(docker ps -q); do
    expand "$(docker inspect --format '{{.HostConfig.CpusetCpus}}' "$c")"
  done | sort -n | uniq
}
slot_free() {
  local used; used=$(used_cpus)
  [ -z "$used" ] && return 0
  comm -12 <(expand "${SLOT_CPUS[$1]}" | sort) <(echo "$used" | sort) | grep -q . && return 1
  return 0
}

if [ -n "${SLOT:-}" ]; then
  slot_free "$SLOT" || { echo "Slot $SLOT is busy:"; docker ps --format '{{.ID}} {{.Image}} {{.RunningFor}}'; exit 1; }
else
  for s in $ORDER; do slot_free "$s" && { SLOT=$s; break; }; done
  [ -n "${SLOT:-}" ] || { echo "No free slot. Running containers:"; docker ps --format '{{.ID}} {{.Image}} {{.RunningFor}}'; exit 1; }
fi
CPUS=${SLOT_CPUS[$SLOT]}; MEMS=${SLOT_MEMS[$SLOT]}

# --- checks ---
[ -f "$BASE/$FASTA_REL" ] || { echo "No FASTA at $BASE/$FASTA_REL"; exit 1; }
[ -x "$BASE/bin/time" ]   || { echo "Missing $BASE/bin/time"; exit 1; }
IMG=$(docker inspect --format='{{index .RepoDigests 0}}' $TAG 2>/dev/null) || { echo "Pull $TAG first"; exit 1; }
FREE_GB=$(awk '/MemAvailable/{print int($2/1048576)}' /proc/meminfo)
[ "$FREE_GB" -ge 64 ] || { echo "Only ${FREE_GB} GB RAM available; need 56 GB + margin."; exit 1; }
[ -f "$LOG" ] || echo "machine,tool,genome,start,end,wall_seconds,exit_code,image,load_start,load_end" > "$LOG"
if [ -f "$BASE/$OUT/DONE" ]; then echo "HELIANO already done for $GENOME"; exit 0; fi
sequencer_busy() {
  [ -n "$(find /data -path /data/docker -prune -o -name '*.pod5' -mmin -15 -print 2>/dev/null | head -1)" ] && return 0
  nvidia-smi --query-gpu=utilization.gpu --format=csv,noheader,nounits 2>/dev/null | awk '$1>10{b=1} END{exit !b}'
}
if sequencer_busy; then echo "Sequencing run detected; not starting HELIANO."; exit 1; fi

rm -rf "$BASE/$OUT" "$BASE/tmp/heliano_$GENOME"; mkdir -p "$BASE/$OUT" "$BASE/tmp/heliano_$GENOME"

DOCKER_COMMON=(--rm --user "$(id -u):$(id -g)"
  --cpuset-cpus=$CPUS --cpuset-mems=$MEMS --memory=$MEM --memory-swap=$MEM
  -v "$BASE":/data -v "$BASE/bin/time":/usr/bin/time:ro
  -v "$BASE/tmp/heliano_$GENOME":/tmp -e TMPDIR=/tmp -e HOME=/tmp
  -w /data/$OUT)

# record the version's defaults for the methods (not timed)
docker run "${DOCKER_COMMON[@]}" "$IMG" heliano -h > "$BASE/$OUT/heliano_help.txt" 2>&1

L1=$(cut -d' ' -f1 /proc/loadavg); S=$(date +%s); SI=$(date -Iseconds)
echo "=== HELIANO started $(date) on slot $SLOT (CPUs $CPUS, node $MEMS) ==="
docker run "${DOCKER_COMMON[@]}" "$IMG" \
  /usr/bin/time -v -o /data/$OUT/time.log \
  heliano -g /data/$FASTA_REL -o /data/$OUT/heliano_out -n $THREADS \
  > "$BASE/$OUT/heliano.log" 2>&1
CODE=$?
E=$(date +%s); EI=$(date -Iseconds); L2=$(cut -d' ' -f1 /proc/loadavg)
echo "prom,HELIANO,$GENOME,$SI,$EI,$((E-S)),$CODE,$IMG,$L1,$L2" >> "$LOG"

BED=$BASE/$OUT/heliano_out/RC.representative.bed
if [ $CODE -eq 0 ] && [ -f "$BED" ]; then
  N=$(grep -vc '^#' "$BED")
  touch "$BASE/$OUT/DONE"
  [ "$N" -eq 0 ] && touch "$BASE/$OUT/EMPTY"
  echo "=== HELIANO OK in $(( (E-S)/60 )) min on slot $SLOT; $N Helitron-like elements ==="
else
  echo "!! HELIANO FAILED (exit $CODE); see $BASE/$OUT/heliano.log"; exit 1
fi
