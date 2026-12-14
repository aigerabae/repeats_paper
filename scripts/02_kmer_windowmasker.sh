#!/usr/bin/env bash
# WindowMasker on CHM13 on prom, queued after longdust (same CPU slot 64-79).
# Two steps: count k-mers (mk_counts), then mask (ustat). Default settings.
#
#   tmux new -s wm
#   bash run_wm_prom.sh

set -uo pipefail

BASE=/data/rkalendar/benchmark2
FASTA=/data/genomes/chm13/chm13v2.0.fa          # path inside the container
GENOME=chm13
LOG=$BASE/runs/run_log_prom.csv
OUT=runs/windowmasker/$GENOME
IMG=ncbi/blast@sha256:81f118d2e4f7e11494d27fdbb99c9430423105afff50c4ae158db41d58a3fc57   # BLAST 2.17.0
CPUS=64-79
MEMS=1
MEM=56g

sequencer_busy() {
  # MinKNOW basecalling: dorado holds > 2 GB of GPU memory only while basecalling (idle ~0.4 GB)
  nvidia-smi --query-compute-apps=process_name,used_memory --format=csv,noheader,nounits 2>/dev/null \
    | awk -F', *' '$1 ~ /dorado|basecall|guppy/ && $2+0 > 2000 {b=1} END{exit !b}' && return 0
  # raw data written in the last 15 min (also catches runs with live basecalling off); first hit only, max 60 s
  [ -n "$(timeout 60 find /data -path /data/docker -prune -o -path /data/rkalendar -prune -o -name '*.pod5' -mmin -15 -print -quit 2>/dev/null)" ]
}

echo "Waiting for longdust to finish..."
while docker ps --format '{{.Image}}' | grep -q longdust; do sleep 60; done
if sequencer_busy; then echo "Sequencing run detected; not starting WindowMasker."; exit 1; fi

mkdir -p "$BASE/$OUT"
L1=$(cut -d' ' -f1 /proc/loadavg); S=$(date +%s); SI=$(date -Iseconds)
echo "=== windowmasker started $(date) ==="

# both steps in one container so time.log covers the whole tool;
# each step also timed separately
docker run --rm --user "$(id -u):$(id -g)" \
  --cpuset-cpus=$CPUS --cpuset-mems=$MEMS --memory=$MEM --memory-swap=$MEM \
  -v "$BASE":/data -v "$BASE/bin/time":/usr/bin/time:ro \
  "$IMG" bash -c "
    /usr/bin/time -v -o /data/$OUT/time_counts.log \
      windowmasker -mk_counts -in $FASTA -infmt fasta -out /data/$OUT/$GENOME.wm.counts &&
    /usr/bin/time -v -o /data/$OUT/time_mask.log \
      windowmasker -ustat /data/$OUT/$GENOME.wm.counts -in $FASTA -infmt fasta \
        -outfmt interval -out /data/$OUT/$GENOME.wm.intervals
  " > "$BASE/$OUT/windowmasker.log" 2>&1
CODE=$?

E=$(date +%s); EI=$(date -Iseconds); L2=$(cut -d' ' -f1 /proc/loadavg)
echo "prom,windowmasker,$GENOME,$SI,$EI,$((E-S)),$CODE,$IMG,$L1,$L2" >> "$LOG"
echo "=== windowmasker finished in $(( (E-S)/60 )) min, exit code $CODE ==="
