#!/usr/bin/env bash
# Slot B on prom: TRF -> Red -> mreps -> ULTRA -> MISA, one after another, on one genome.
# 16 CPUs, 56 GB, no swap per tool; timing inside the container.
# A tool is marked DONE only if it exits 0 AND its main output is non-empty; DONE tools are skipped on rerun.
#
# Usage:
#   [CPUS=.. MEMS=..] bash 05_tandem_trf_red_mreps_ultra_misa.sh <genome> <fasta relative to BASE> [tools]
#   tools: comma-separated subset of trf,red,mreps,ultra,misa (default: all, in that order)
#   CPUS/MEMS default to slot B (64-79, node 1)
# Examples:
#   bash 05_tandem_trf_red_mreps_ultra_misa.sh test genomes/test/test.fa                          # check every tool
#   CPUS=0-15 MEMS=0 bash 05_tandem_trf_red_mreps_ultra_misa.sh chm13 genomes/chm13/chm13v2.0.fa trf
#   bash 05_tandem_trf_red_mreps_ultra_misa.sh chm13 genomes/chm13/chm13v2.0.fa red,ultra,mreps,misa

set -uo pipefail

GENOME=${1:?genome name}
FASTA_REL=${2:?fasta path relative to BASE}
TOOLS=",${3:-trf,red,mreps,ultra,misa},"

BASE=/data/rkalendar/benchmark2
FASTA=/data/$FASTA_REL                      # inside the container (BASE is mounted at /data)
GDIR=$(dirname "$FASTA")                    # Red reads every .fa in this folder
CHROMS_REL=genomes/${GENOME}_chroms
LOG=$BASE/runs/run_log_prom.csv
[ "$GENOME" = test ] && LOG=$BASE/runs/run_log_test.csv
CPUS=${CPUS:-64-79}    # 16 physical cores on one NUMA node
MEMS=${MEMS:-1}
MEM=56g

TRF_IMG=quay.io/biocontainers/trf@sha256:26682e0797a4046e3eb7fb4d8d06351abe04002bdd7ba63e8fddcb0a485fbcdd      # 4.09.1--h7b50bb2_7
RED_IMG=quay.io/biocontainers/red@sha256:03c4bb17d24d806c41e12977b00b9bdc5175b7740854d66cd3f8a8edadd9dfa2      # 2018.09.10--h9948957_3 (Red 2.0)
MREPS_IMG=quay.io/biocontainers/mreps@sha256:e4def78224925965880c53e6bc65e3ae3041c101e0834aa02d7431df1831e254  # 2.6.01--h7b50bb2_6
ULTRA_IMG=quay.io/biocontainers/ultra@sha256:38a0a82e876847a296756801319811e2befcb2d1a484add8b728ab50258283f2  # 1.2.1--h9948957_0
MISA_IMG=misa:20200825                                                                                          # built locally

[ -f "$BASE/$FASTA_REL" ] || { echo "No FASTA at $BASE/$FASTA_REL"; exit 1; }
[ -x "$BASE/bin/time" ]   || { echo "Missing $BASE/bin/time"; exit 1; }
docker image inspect "$MISA_IMG" >/dev/null 2>&1 || { echo "MISA image $MISA_IMG not built"; exit 1; }
[ -f "$LOG" ] || echo "machine,tool,genome,start,end,wall_seconds,exit_code,image,load_start,load_end" > "$LOG"

sequencer_busy() {
  # MinKNOW basecalling: dorado holds > 2 GB of GPU memory only while basecalling (idle ~0.4 GB)
  nvidia-smi --query-compute-apps=process_name,used_memory --format=csv,noheader,nounits 2>/dev/null \
    | awk -F', *' '$1 ~ /dorado|basecall|guppy/ && $2+0 > 2000 {b=1} END{exit !b}' && return 0
  # raw data written in the last 15 min (also catches runs with live basecalling off); first hit only, max 60 s
  [ -n "$(timeout 60 find /data -path /data/docker -prune -o -path /data/rkalendar -prune -o -name '*.pod5' -mmin -15 -print -quit 2>/dev/null)" ]
}

# one file per sequence, for mreps (made once per genome)
if [[ $TOOLS == *,mreps,* ]] && [ ! -f "$BASE/$CHROMS_REL/.complete" ]; then
  rm -rf "$BASE/$CHROMS_REL"; mkdir -p "$BASE/$CHROMS_REL"
  awk -v d="$BASE/$CHROMS_REL" '/^>/{if(f)close(f); f=d"/"substr($1,2)".fa"} {print > f}' "$BASE/$FASTA_REL"
  touch "$BASE/$CHROMS_REL/.complete"
fi

FAILED=""
run_tool() {   # name image main_output(relative to the tool's folder) command
  local NAME=$1 IMG=$2 MAIN=$3 CMD=$4
  local OUT=runs/$NAME/$GENOME
  [[ $TOOLS == *,$NAME,* ]] || return 0
  if [ -f "$BASE/$OUT/DONE" ]; then echo "$NAME already done, skipping"; return; fi
  if sequencer_busy; then echo "Sequencing run detected; stopping before $NAME."; exit 1; fi
  rm -rf "$BASE/$OUT"; mkdir -p "$BASE/$OUT"
  local L1 S SI; L1=$(cut -d' ' -f1 /proc/loadavg); S=$(date +%s); SI=$(date -Iseconds)
  echo "=== $NAME started $(date) on CPUs $CPUS ==="

  docker run --rm --user "$(id -u):$(id -g)" \
    --cpuset-cpus=$CPUS --cpuset-mems=$MEMS --memory=$MEM --memory-swap=$MEM \
    -v "$BASE":/data -v "$BASE/bin/time":/usr/bin/time:ro -w /data/$OUT \
    "$IMG" /usr/bin/time -v -o /data/$OUT/time.log bash -c "$CMD" \
    > "$BASE/$OUT/$NAME.log" 2>&1
  local CODE=$?

  local E EI L2; E=$(date +%s); EI=$(date -Iseconds); L2=$(cut -d' ' -f1 /proc/loadavg)
  echo "prom,$NAME,$GENOME,$SI,$EI,$((E-S)),$CODE,$IMG,$L1,$L2" >> "$LOG"
  local N; N=$(cat $BASE/$OUT/$MAIN 2>/dev/null | wc -l)
  if [ $CODE -eq 0 ] && [ "$N" -gt 0 ]; then
    touch "$BASE/$OUT/DONE"
    echo "=== $NAME OK in $(( (E-S)/60 )) min; $N lines in $MAIN ==="
  else
    FAILED="$FAILED $NAME"
    echo "!! $NAME FAILED (exit $CODE, $N output lines); see $BASE/$OUT/$NAME.log"
  fi
}

# TRF: UCSC simpleRepeat parameters, max period 2000; -l 30 allows arrays up to 30 Mb (T2T satellites)
run_tool trf "$TRF_IMG" "$GENOME.trf.ngs" \
  "trf $FASTA 2 7 7 80 10 50 2000 -h -ngs -l 30 > $GENOME.trf.ngs"

# Red: every .fa in the FASTA's folder; repeats as chrom/start/end (-frm 2)
run_tool red "$RED_IMG" "rpt/*" \
  "mkdir -p rpt && Red -gnm $GDIR -rpt rpt -frm 2 -cor 16"

# mreps: defaults, one sequence at a time
run_tool mreps "$MREPS_IMG" "*.mreps" \
  'for f in /data/'"$CHROMS_REL"'/*.fa; do c=$(basename $f .fa); mreps -fasta $f > $c.mreps || exit 1; done'

# ULTRA: default model (max period 100), 16 threads, BED
run_tool ultra "$ULTRA_IMG" "$GENOME.ultra.bed" \
  "ultra -t 16 --bed -o $GENOME.ultra.bed $FASTA"

# MISA: default misa.ini (GFF: true) copied into the working folder; writes one <sequence>.gff per sequence + <input>.statistics
run_tool misa "$MISA_IMG" "*.gff" \
  "cp /opt/misa/misa.ini . && ln -sf $FASTA $GENOME.fa && perl /opt/misa/misa.pl $GENOME.fa"

if [ -z "$FAILED" ]; then echo "All slot B tools OK for $GENOME."; else echo "Failed:$FAILED  (fix, then rerun the same command; finished tools are skipped)"; exit 1; fi
