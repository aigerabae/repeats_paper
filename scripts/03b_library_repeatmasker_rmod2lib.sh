#!/usr/bin/env bash
# RepeatMasker with the RepeatModeler2 de novo library (-lib) on CHM13, one chromosome at a time, on prom.
# Places the RepeatModeler2 library on the genome so RepeatModeler2 can be scored like the other tools.
# Same image, engine and options as the RepeatMasker reference run (03), with -lib instead of -species human.
# Resumable: finished chromosomes are skipped. Checks for a sequencing run before each chromosome.
#
#   tmux new -s rm_rmod2lib
#   bash 03b_library_repeatmasker_rmod2lib.sh

set -uo pipefail

BASE=/data/rkalendar/benchmark2
GENOME=$BASE/genomes/chm13/chm13v2.0.fa
IMAGE=dfam/tetools@sha256:7fe6afce694d0759b56d65b623a9d684269e8f82667f0f2eb79fca6a63c51189   # RepeatMasker 4.2.6
OUT=$BASE/runs/repeatmasker_rmod2lib/chm13
LIB=/data/runs/repeatmodeler2/chm13/chm13-families.fa      # RepeatModeler2 library (path inside the container)
LOG=$BASE/runs/run_log_prom.csv

# slot A: NUMA node 1, physical cores 40-55
CPUS=40-55
MEMS=1
MEM=56g

mkdir -p "$OUT/input" "$BASE/tmp/rm_rmod2lib_chm13"
[ -s "$BASE/runs/repeatmodeler2/chm13/chm13-families.fa" ] || { echo "RepeatModeler2 library not found"; exit 1; }
[ -x "$BASE/bin/time" ] || { echo "Missing $BASE/bin/time"; exit 1; }
[ -f "$GENOME.fai" ]   || { echo "Missing $GENOME.fai"; exit 1; }
[ -f "$LOG" ] || echo "machine,tool,genome,start,end,wall_seconds,exit_code,image,load_start,load_end" > "$LOG"

sequencer_busy() {
  # MinKNOW basecalling: dorado holds > 2 GB of GPU memory only while basecalling (idle ~0.4 GB)
  nvidia-smi --query-compute-apps=process_name,used_memory --format=csv,noheader,nounits 2>/dev/null \
    | awk -F', *' '$1 ~ /dorado|basecall|guppy/ && $2+0 > 2000 {b=1} END{exit !b}' && return 0
  # raw data written in the last 15 min (also catches runs with live basecalling off); first hit only, max 60 s
  [ -n "$(timeout 60 find /data -path /data/docker -prune -o -path /data/rkalendar -prune -o -name '*.pod5' -mmin -15 -print -quit 2>/dev/null)" ]
}

CHROMS=$(sort -k2,2n "$GENOME.fai" | cut -f1)     # smallest first: most chromosomes done by morning

for C in $CHROMS; do
  if [ -f "$OUT/$C/$C.fa.out" ]; then echo "$C already done, skipping"; continue; fi
  if sequencer_busy; then echo "Sequencing run detected; stopping before $C."; exit 1; fi

  # extract the chromosome with plain awk (no samtools needed)
  awk -v c="$C" '/^>/{p=($1==">"c)} p' "$GENOME" > "$OUT/input/$C.fa"
  mkdir -p "$OUT/$C"

  L1=$(cut -d' ' -f1 /proc/loadavg); S=$(date +%s); SI=$(date -Iseconds)
  echo "=== $C started $(date) ==="

  docker run --rm --user "$(id -u):$(id -g)" \
    --cpuset-cpus=$CPUS --cpuset-mems=$MEMS --memory=$MEM --memory-swap=$MEM \
    -v "$OUT":/out \
    -v "$BASE":/data \
    -v "$BASE/bin/time":/usr/bin/time:ro \
    -v "$BASE/tmp/rm_rmod2lib_chm13":/tmp -e TMPDIR=/tmp -e HOME=/tmp \
    -w /out/$C "$IMAGE" \
    /usr/bin/time -v -o /out/$C/time.log \
    RepeatMasker -lib $LIB -engine rmblast -pa 4 -xsmall -gff -dir /out/$C /out/input/$C.fa \
    > "$OUT/$C/repeatmasker.log" 2>&1
  CODE=$?

  E=$(date +%s); EI=$(date -Iseconds); L2=$(cut -d' ' -f1 /proc/loadavg)
  echo "prom,RepeatMasker-RM2lib,CHM13:$C,$SI,$EI,$((E-S)),$CODE,$IMAGE,$L1,$L2" >> "$LOG"
  echo "=== $C finished in $(( (E-S)/60 )) min, exit code $CODE ==="
  if [ $CODE -ne 0 ]; then echo "Failed; see $OUT/$C/repeatmasker.log"; exit 1; fi
  rm -f "$OUT/input/$C.fa"
done
echo "All chromosomes done."
