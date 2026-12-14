#!/usr/bin/env bash
# EDTA on one genome, on prom. Default settings (--sensitive 0), whole-genome annotation (--anno 1).
# 16 CPUs, 56 GB, no swap; timing inside the container.
# Marked DONE only if it exits 0 AND the TE annotation GFF3 is non-empty.
#
# Usage:
#   [CPUS=.. MEMS=..] bash 06_te_edta.sh <genome_name> <fasta relative to BASE>
#   bash 06_te_edta.sh test  genomes/test/test.fa                 # installation check
#   bash 06_te_edta.sh chm13 genomes/chm13/chm13v2.0.fa           # real run (inside tmux)
# CPUS/MEMS default to slot D (16-31, node 0).

set -uo pipefail

GENOME=${1:?genome name}
FASTA_REL=${2:?fasta path relative to BASE}

BASE=/data/rkalendar/benchmark2
TAG=quay.io/biocontainers/edta:2.3.0--hdfd78af_1
CPUS=${CPUS:-16-31}
MEMS=${MEMS:-0}
MEM=56g
OUT=runs/edta/$GENOME
LOG=$BASE/runs/run_log_prom.csv
[ "$GENOME" = test ] && LOG=$BASE/runs/run_log_test.csv

[ -f "$BASE/$FASTA_REL" ] || { echo "No FASTA at $BASE/$FASTA_REL"; exit 1; }
[ -x "$BASE/bin/time" ]   || { echo "Missing $BASE/bin/time"; exit 1; }
IMG=$(docker inspect --format='{{index .RepoDigests 0}}' $TAG 2>/dev/null) || { echo "Pull $TAG first"; exit 1; }
[ -f "$LOG" ] || echo "machine,tool,genome,start,end,wall_seconds,exit_code,image,load_start,load_end" > "$LOG"
if [ -f "$BASE/$OUT/DONE" ]; then echo "EDTA already done for $GENOME"; exit 0; fi

sequencer_busy() {
  # MinKNOW basecalling: dorado holds > 2 GB of GPU memory only while basecalling (idle ~0.4 GB)
  nvidia-smi --query-compute-apps=process_name,used_memory --format=csv,noheader,nounits 2>/dev/null \
    | awk -F', *' '$1 ~ /dorado|basecall|guppy/ && $2+0 > 2000 {b=1} END{exit !b}' && return 0
  # raw data written in the last 15 min (also catches runs with live basecalling off); first hit only, max 60 s
  [ -n "$(timeout 60 find /data -path /data/docker -prune -o -path /data/rkalendar -prune -o -name '*.pod5' -mmin -15 -print -quit 2>/dev/null)" ]
}
if sequencer_busy; then echo "Sequencing run detected; not starting EDTA."; exit 1; fi

rm -rf "$BASE/$OUT" "$BASE/tmp/edta_$GENOME"; mkdir -p "$BASE/$OUT" "$BASE/tmp/edta_$GENOME"
L1=$(cut -d' ' -f1 /proc/loadavg); S=$(date +%s); SI=$(date -Iseconds)
echo "=== EDTA started $(date) on CPUs $CPUS ==="

# EDTA writes everything next to the genome name it is given, so it gets a link in its own folder
docker run --rm --user "$(id -u):$(id -g)" \
  --cpuset-cpus=$CPUS --cpuset-mems=$MEMS --memory=$MEM --memory-swap=$MEM \
  -v "$BASE":/data -v "$BASE/bin/time":/usr/bin/time:ro \
  -v "$BASE/tmp/edta_$GENOME":/tmp -e TMPDIR=/tmp -e HOME=/tmp \
  -w /data/$OUT "$IMG" \
  /usr/bin/time -v -o /data/$OUT/time.log bash -c "
    ln -sf /data/$FASTA_REL $GENOME.fa &&
    EDTA.pl --genome $GENOME.fa --species others --step all --sensitive 0 --anno 1 --threads 16
  " > "$BASE/$OUT/edta.log" 2>&1
CODE=$?

E=$(date +%s); EI=$(date -Iseconds); L2=$(cut -d' ' -f1 /proc/loadavg)
echo "prom,EDTA,$GENOME,$SI,$EI,$((E-S)),$CODE,$IMG,$L1,$L2" >> "$LOG"
N=$(cat $BASE/$OUT/$GENOME.fa.mod.EDTA.TEanno.gff3 2>/dev/null | grep -vc '^#')
if [ $CODE -eq 0 ] && [ "${N:-0}" -gt 0 ]; then
  touch "$BASE/$OUT/DONE"; echo "=== EDTA OK in $(( (E-S)/60 )) min; $N annotation lines ==="
else
  echo "!! EDTA FAILED (exit $CODE, ${N:-0} annotation lines); see $BASE/$OUT/edta.log"; exit 1
fi
