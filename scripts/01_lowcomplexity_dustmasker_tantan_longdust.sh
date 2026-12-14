#!/usr/bin/env bash
# Run the light tools (dustmasker, tantan, longdust) on CHM13 on prom, one after another,
# with the standard allocation (16 CPUs, 56 GB, no swap) and timing inside each container.
#
# Usage (inside tmux):
#   tmux new -s light
#   bash run_light_prom.sh
#
# Safety on the PromethION computer: never uses GPUs; hard memory limit per container;
# stops before each tool if a sequencing run appears to have started.

set -uo pipefail

BASE=/data/rkalendar/benchmark2               # benchmark folder on prom
FASTA=/data/genomes/chm13/chm13v2.0.fa        # path INSIDE the container (BASE is mounted at /data)
GENOME=chm13
LOG=$BASE/runs/run_log_prom.csv

# 16 logical CPUs on one NUMA node. SET THESE after checking: lscpu -e=CPU,NODE,CORE
CPUS=64-79
MEMS=1
MEM=56g

DUST_IMG=ncbi/blast@sha256:81f118d2e4f7e11494d27fdbb99c9430423105afff50c4ae158db41d58a3fc57
TANTAN_IMG=quay.io/biocontainers/tantan@sha256:4704e20a63f3d45d191dfeec218cc12a3c79db06dd011b2d5cb6eb23b3b9aa3d
LONGDUST_IMG=quay.io/biocontainers/longdust@sha256:94f059efb48d642119fe5018f2b8bd13a1d912cdd4b67daf60f16e1bac5d592f   # 1.4--h577a1d6_0

mkdir -p "$BASE/bin" "$BASE/runs"
[ -x "$BASE/bin/time" ] || cp /usr/bin/time "$BASE/bin/time"
[ -f "$LOG" ] || echo "machine,tool,genome,start,end,wall_seconds,exit_code,image,load_start,load_end" > "$LOG"

sequencer_busy() {
  # MinKNOW basecalling: dorado holds > 2 GB of GPU memory only while basecalling (idle ~0.4 GB)
  nvidia-smi --query-compute-apps=process_name,used_memory --format=csv,noheader,nounits 2>/dev/null \
    | awk -F', *' '$1 ~ /dorado|basecall|guppy/ && $2+0 > 2000 {b=1} END{exit !b}' && return 0
  # raw data written in the last 15 min (also catches runs with live basecalling off); first hit only, max 60 s
  [ -n "$(timeout 60 find /data -path /data/docker -prune -o -path /data/rkalendar -prune -o -name '*.pod5' -mmin -15 -print -quit 2>/dev/null)" ]
}

run_tool() {   # name image command-string
  local NAME=$1 IMG=$2 CMD=$3
  local OUT=runs/$NAME/$GENOME
  if sequencer_busy; then echo "Sequencing run detected; stopping before $NAME."; exit 1; fi
  mkdir -p "$BASE/$OUT"
  echo "=== $NAME started $(date) ==="
  local L1; L1=$(cut -d' ' -f1 /proc/loadavg)
  local S; S=$(date +%s); local SI; SI=$(date -Iseconds)

  docker run --rm --user "$(id -u):$(id -g)" \
    --cpuset-cpus=$CPUS --cpuset-mems=$MEMS --memory=$MEM --memory-swap=$MEM \
    -v "$BASE":/data -v "$BASE/bin/time":/usr/bin/time:ro \
    "$IMG" \
    bash -c "/usr/bin/time -v -o /data/$OUT/time.log $CMD"
  local CODE=$?

  local E; E=$(date +%s); local EI; EI=$(date -Iseconds)
  local L2; L2=$(cut -d' ' -f1 /proc/loadavg)
  echo "prom,$NAME,$GENOME,$SI,$EI,$((E-S)),$CODE,$IMG,$L1,$L2" >> "$LOG"
  echo "=== $NAME finished in $(( (E-S)/60 )) min, exit code $CODE ==="
}

run_tool dustmasker "$DUST_IMG" \
  "dustmasker -in $FASTA -outfmt interval -out /data/runs/dustmasker/$GENOME/$GENOME.dust.intervals"

run_tool tantan "$TANTAN_IMG" \
  "tantan -f 3 $FASTA > /data/runs/tantan/$GENOME/$GENOME.tantan.bed"

run_tool longdust "$LONGDUST_IMG" \
  "longdust $FASTA > /data/runs/longdust/$GENOME/$GENOME.longdust.bed"

echo "All done. Timings in $LOG; details in runs/<tool>/$GENOME/time.log"
