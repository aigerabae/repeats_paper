#!/usr/bin/env bash
# Slot A: RepeatModeler 2.0.9 (with LTR structural module) on CHM13, on prom.
# Multi-day job. Resumable with -recoverDir if interrupted (see note at bottom).
#
#   tmux new -s rmod
#   bash run_rmod_prom.sh

set -uo pipefail

BASE=/data/rkalendar/benchmark2
GENOME=chm13
FASTA=/data/genomes/chm13/chm13v2.0.fa                    # path inside the container
IMAGE=dfam/tetools@sha256:7fe6afce694d0759b56d65b623a9d684269e8f82667f0f2eb79fca6a63c51189   # RepeatModeler 2.0.9
OUT=runs/repeatmodeler2/$GENOME
LOG=$BASE/runs/run_log_prom.csv
CPUS=40-55          # slot A: NUMA node 1, physical cores
MEMS=1
MEM=56g

sequencer_busy() {
  # MinKNOW basecalling: dorado holds > 2 GB of GPU memory only while basecalling (idle ~0.4 GB)
  nvidia-smi --query-compute-apps=process_name,used_memory --format=csv,noheader,nounits 2>/dev/null \
    | awk -F', *' '$1 ~ /dorado|basecall|guppy/ && $2+0 > 2000 {b=1} END{exit !b}' && return 0
  # raw data written in the last 15 min (also catches runs with live basecalling off); first hit only, max 60 s
  [ -n "$(timeout 60 find /data -path /data/docker -prune -o -path /data/rkalendar -prune -o -name '*.pod5' -mmin -15 -print -quit 2>/dev/null)" ]
}
if sequencer_busy; then echo "Sequencing run detected; not starting."; exit 1; fi

mkdir -p "$BASE/$OUT" "$BASE/tmp/rmod_$GENOME"
[ -f "$LOG" ] || echo "machine,tool,genome,start,end,wall_seconds,exit_code,image,load_start,load_end" > "$LOG"

L1=$(cut -d' ' -f1 /proc/loadavg); S=$(date +%s); SI=$(date -Iseconds)
echo "=== RepeatModeler2 started $(date) ==="

docker run --rm --user "$(id -u):$(id -g)" \
  --cpuset-cpus=$CPUS --cpuset-mems=$MEMS --memory=$MEM --memory-swap=$MEM \
  -v "$BASE":/data -v "$BASE/bin/time":/usr/bin/time:ro \
  -v "$BASE/tmp/rmod_$GENOME":/tmp -e TMPDIR=/tmp -e HOME=/tmp \
  -w /data/$OUT "$IMAGE" \
  /usr/bin/time -v -o /data/$OUT/time.log bash -c "
    BuildDatabase -name $GENOME $FASTA &&
    RepeatModeler -database $GENOME -threads 16 -LTRStruct
  " > "$BASE/$OUT/repeatmodeler.log" 2>&1
CODE=$?

E=$(date +%s); EI=$(date -Iseconds); L2=$(cut -d' ' -f1 /proc/loadavg)
echo "prom,RepeatModeler2,$GENOME,$SI,$EI,$((E-S)),$CODE,$IMAGE,$L1,$L2" >> "$LOG"
echo "=== RepeatModeler2 finished in $(( (E-S)/3600 )) h, exit code $CODE ==="
echo "Library: $BASE/$OUT/${GENOME}-families.fa"

# If interrupted: RepeatModeler leaves a folder RM_<pid>.<date> in $BASE/$OUT.
# Resume (timing then needs adding up by hand) with:
#   RepeatModeler -database chm13 -threads 16 -LTRStruct -recoverDir /data/runs/repeatmodeler2/chm13/RM_xxxx
