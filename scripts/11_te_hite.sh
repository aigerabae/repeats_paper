#!/usr/bin/env bash
# HiTE 3.3.3 on one genome, on prom (developer's image kanghu/hite; no bioconda image exists).
# Settings: defaults except
#   --thread 16    resource setting (default 160 = every CPU on the machine)
#   --plant 0      human is not a plant (default 1); same kind of choice as EDTA's --species others
#   --annotate 1   whole-genome annotation with HiTE's library (default 0), needed for coordinates; as EDTA --anno 1
# 16 CPUs, 56 GB, no swap; timing inside the container.
# Marked DONE only if it exits 0 AND the annotation GFF is non-empty.
#
# Usage: [CPUS=.. MEMS=..] [WAIT_FOR=<script name>] bash 11_te_hite.sh <genome_name> <fasta relative to BASE>
#   queued on slot A after RepeatMasker with the RepeatModeler2 library, chr21 only:
#   tmux new -d -s hite "cd /data/rkalendar/benchmark2; WAIT_FOR=03b_library_repeatmasker_rmod2lib.sh bash scripts/11_te_hite.sh chr21 genomes/chm13_chroms/chr21.fa; exec bash"
# CPUS/MEMS default to slot A (40-55, node 1).

set -uo pipefail

GENOME=${1:?genome name}
FASTA_REL=${2:?fasta path relative to BASE}

BASE=/data/rkalendar/benchmark2
IMG=kanghu/hite@sha256:902c3d469c9f60f01801b6b8ab65e8269e0d513640c008998799fb514397e4ce   # 3.3.3
CPUS=${CPUS:-40-55}
MEMS=${MEMS:-1}
MEM=56g
OUT=runs/hite/$GENOME
LOG=$BASE/runs/run_log_prom.csv

[ -f "$BASE/$FASTA_REL" ] || { echo "No FASTA at $BASE/$FASTA_REL"; exit 1; }
[ -x "$BASE/bin/time" ]   || { echo "Missing $BASE/bin/time"; exit 1; }
[ -f "$LOG" ] || echo "machine,tool,genome,start,end,wall_seconds,exit_code,image,load_start,load_end" > "$LOG"
if [ -f "$BASE/$OUT/DONE" ]; then echo "HiTE already done for $GENOME"; exit 0; fi

if [ -n "${WAIT_FOR:-}" ]; then
  echo "$(date)  waiting for $WAIT_FOR to finish..."
  while pgrep -f "$WAIT_FOR" >/dev/null; do sleep 120; done
fi

sequencer_busy() {
  # MinKNOW basecalling: dorado holds > 2 GB of GPU memory only while basecalling (idle ~0.4 GB)
  nvidia-smi --query-compute-apps=process_name,used_memory --format=csv,noheader,nounits 2>/dev/null \
    | awk -F', *' '$1 ~ /dorado|basecall|guppy/ && $2+0 > 2000 {b=1} END{exit !b}' && return 0
  # raw data written in the last 15 min (also catches runs with live basecalling off); first hit only, max 60 s
  [ -n "$(timeout 60 find /data -path /data/docker -prune -o -path /data/rkalendar -prune -o -name '*.pod5' -mmin -15 -print -quit 2>/dev/null)" ]
}
if sequencer_busy; then echo "Sequencing run detected; not starting HiTE."; exit 1; fi

# RESUME=1: keep the output folder and add --recover 1 (HiTE's recovery mode: skips finished steps).
# Used after a hang/interruption; the run is then logged as "HiTE-resumed" and its time is a second segment.
if [ "${RESUME:-0}" = 1 ]; then
  echo "RESUME=1: keeping $OUT, HiTE will skip completed steps (--recover 1)"
  mkdir -p "$BASE/$OUT/out" "$BASE/tmp/hite_$GENOME"; REC="--recover 1"; TAGR="-resumed"
  [ -f "$BASE/$OUT/time.log" ] && mv "$BASE/$OUT/time.log" "$BASE/$OUT/time.segment$(ls $BASE/$OUT/time.segment*.log 2>/dev/null | wc -l | awk '{print $1+1}').log"
else
  rm -rf "$BASE/$OUT" "$BASE/tmp/hite_$GENOME"; mkdir -p "$BASE/$OUT/out" "$BASE/tmp/hite_$GENOME"; REC=""; TAGR=""
fi
L1=$(cut -d' ' -f1 /proc/loadavg); S=$(date +%s); SI=$(date -Iseconds)
echo "=== HiTE on $GENOME started $(date) on CPUs $CPUS ==="

docker run --rm --user "$(id -u):$(id -g)" \
  --cpuset-cpus=$CPUS --cpuset-mems=$MEMS --memory=$MEM --memory-swap=$MEM \
  -v "$BASE":/data -v "$BASE/bin/time":/usr/bin/time:ro \
  -v "$BASE/tmp/hite_$GENOME":/tmp -e TMPDIR=/tmp -e HOME=/tmp \
  -w /HiTE "$IMG" \
  /usr/bin/time -v -o /data/$OUT/time.log \
  python main.py --genome /data/$FASTA_REL --out_dir /data/$OUT/out --work_dir /tmp \
    --thread 16 --plant 0 --annotate 1 $REC \
  >> "$BASE/$OUT/hite.log" 2>&1
CODE=$?

E=$(date +%s); EI=$(date -Iseconds); L2=$(cut -d' ' -f1 /proc/loadavg)
echo "prom,HiTE$TAGR,$GENOME,$SI,$EI,$((E-S)),$CODE,$IMG,$L1,$L2" >> "$LOG"
N=0; for F in $(find "$BASE/$OUT/out" -maxdepth 1 -name "*.gff" -type f 2>/dev/null); do N=$(( N + $(grep -vc '^#' "$F") )); done
if [ $CODE -eq 0 ] && [ "$N" -gt 0 ]; then
  touch "$BASE/$OUT/DONE"; echo "=== HiTE on $GENOME OK in $(( (E-S)/60 )) min; $N annotation lines ==="
else
  echo "!! HiTE on $GENOME FAILED (exit $CODE, $N annotation lines); see $BASE/$OUT/hite.log; output:"; ls "$BASE/$OUT/out" | head -20; exit 1
fi
