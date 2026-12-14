#!/usr/bin/env bash
# TotalRepeats (frozen release, see tools/TotalRepeats/FROZEN_VERSION.txt) on one genome, on prom.
# Developed by a co-author: run only by us, from a frozen tagged release, default settings, no input from the
# developer on parameters or results (COI safeguards).
# Default settings (kmer=19, sln=80, -vector clustering, no -lib). Java heap as in the README's own example for
# T2T-CHM13 (-Xms16g -Xmx32g), inside the standard 56 GB container. Clustering uses all CPUs the JVM sees,
# which inside the container is the 16 cores of the slot.
# Output: one annotation table (.gff, TotalRepeats' own tab format, 1-based inclusive), soft-masked FASTA (.msk)
# and PNG/SVG per FASTA record, written to <outdir>.
# Marked DONE only if it exits 0 AND every record of the input has a non-empty .gff.
#
# Usage: [CPUS=.. MEMS=..] bash 12_kmer_totalrepeats.sh <genome_name> <fasta relative to BASE>
#   bash 12_kmer_totalrepeats.sh test  genomes/test/test.fa
#   bash 12_kmer_totalrepeats.sh chm13 genomes/chm13/chm13v2.0.fa
# CPUS/MEMS default to slot B (64-79, node 1).

set -uo pipefail

GENOME=${1:?genome name}
FASTA_REL=${2:?fasta path relative to BASE}

BASE=/data/rkalendar/benchmark2
JAVA_TAG=eclipse-temurin:25-jre
JAR=$BASE/tools/TotalRepeats/dist/TotalRepeats.jar
CPUS=${CPUS:-64-79}
MEMS=${MEMS:-1}
MEM=56g
OUT=runs/totalrepeats/$GENOME
LOG=$BASE/runs/run_log_prom.csv
[ "$GENOME" = test ] && LOG=$BASE/runs/run_log_test.csv

[ -f "$BASE/$FASTA_REL" ] || { echo "No FASTA at $BASE/$FASTA_REL"; exit 1; }
[ -f "$JAR" ] || { echo "Missing $JAR"; exit 1; }
[ -f "$BASE/tools/TotalRepeats/FROZEN_VERSION.txt" ] || { echo "Record the frozen version first (FROZEN_VERSION.txt)"; exit 1; }
[ -x "$BASE/bin/time" ] || { echo "Missing $BASE/bin/time"; exit 1; }
IMG=$(docker inspect --format='{{index .RepoDigests 0}}' $JAVA_TAG 2>/dev/null) || { echo "Pull $JAVA_TAG first"; exit 1; }
[ -f "$LOG" ] || echo "machine,tool,genome,start,end,wall_seconds,exit_code,image,load_start,load_end" > "$LOG"
if [ -f "$BASE/$OUT/DONE" ]; then echo "TotalRepeats already done for $GENOME"; exit 0; fi

sequencer_busy() {
  # MinKNOW basecalling: dorado holds > 2 GB of GPU memory only while basecalling (idle ~0.4 GB)
  nvidia-smi --query-compute-apps=process_name,used_memory --format=csv,noheader,nounits 2>/dev/null \
    | awk -F', *' '$1 ~ /dorado|basecall|guppy/ && $2+0 > 2000 {b=1} END{exit !b}' && return 0
  # raw data written in the last 15 min (also catches runs with live basecalling off); first hit only, max 60 s
  [ -n "$(timeout 60 find /data -path /data/docker -prune -o -path /data/rkalendar -prune -o -name '*.pod5' -mmin -15 -print -quit 2>/dev/null)" ]
}
if sequencer_busy; then echo "Sequencing run detected; not starting TotalRepeats."; exit 1; fi

NREC=$(grep -c '^>' "$BASE/$FASTA_REL")
rm -rf "$BASE/$OUT" "$BASE/tmp/totalrepeats_$GENOME"; mkdir -p "$BASE/$OUT/out" "$BASE/tmp/totalrepeats_$GENOME"
L1=$(cut -d' ' -f1 /proc/loadavg); S=$(date +%s); SI=$(date -Iseconds)
echo "=== TotalRepeats on $GENOME started $(date) on CPUs $CPUS ($NREC records) ==="

docker run --rm --user "$(id -u):$(id -g)" \
  --cpuset-cpus=$CPUS --cpuset-mems=$MEMS --memory=$MEM --memory-swap=$MEM \
  -v "$BASE":/data -v "$BASE/bin/time":/usr/bin/time:ro \
  -v "$BASE/tmp/totalrepeats_$GENOME":/tmp -e TMPDIR=/tmp -e HOME=/tmp \
  -w /data/$OUT "$IMG" \
  /usr/bin/time -v -o /data/$OUT/time.log \
  java -Xms16g -Xmx32g -jar /data/tools/TotalRepeats/dist/TotalRepeats.jar /data/$FASTA_REL -out=/data/$OUT/out/ \
  > "$BASE/$OUT/totalrepeats.log" 2>&1
CODE=$?

E=$(date +%s); EI=$(date -Iseconds); L2=$(cut -d' ' -f1 /proc/loadavg)
echo "prom,TotalRepeats,$GENOME,$SI,$EI,$((E-S)),$CODE,$IMG,$L1,$L2" >> "$LOG"
NG=0; N=0
for F in "$BASE/$OUT"/out/*.gff; do
  [ -f "$F" ] || continue
  n=$(grep -vc '^#' "$F"); [ "$n" -gt 1 ] && NG=$((NG+1)); N=$((N+n))
done
if [ $CODE -eq 0 ] && [ "$NG" -eq "$NREC" ]; then
  touch "$BASE/$OUT/DONE"; echo "=== TotalRepeats on $GENOME OK in $(( (E-S)/60 )) min; $N table lines in $NG/$NREC records ==="
else
  echo "!! TotalRepeats on $GENOME FAILED or INCOMPLETE (exit $CODE, $NG/$NREC records with output); see $BASE/$OUT/totalrepeats.log"; exit 1
fi
