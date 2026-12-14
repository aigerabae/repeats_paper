#!/usr/bin/env bash
# Slot C: satellite tools. SRF first, then TRASH. Each on the 2 Mb test genome first (start of chr21, rich in
# alpha satellite), CHM13 only if the test passed.
#   SRF (commit e54ca8c), workflow for assemblies from its README:
#     kmc -fm -k151 -t16 -ci20 -cs100000 -> kmc_dump -> srf -> minimap2 (enlonged units vs genome) -> srfutils.js paf2bed
#   TRASH (commit f7d53a0): TRASH_run.sh <fasta> --o <outdir> --par 16 (one core per sequence, at most 16)
# 16 CPUs, 56 GB, no swap; timing inside the container.
#
#   tmux new -d -s slotC "cd /data/rkalendar/benchmark2; bash scripts/10_satellite_srf_trash.sh; exec bash"

set -uo pipefail

BASE=/data/rkalendar/benchmark2
CPUS=${CPUS:-0-15}
MEMS=${MEMS:-0}
MEM=56g
LOG=$BASE/runs/run_log_prom.csv
SRF_IMG=srf:e54ca8c          # built locally from scripts/docker/srf (image ID recorded in srf.md)
TRASH_IMG=trash:f7d53a0      # built locally from scripts/docker/trash

[ -x "$BASE/bin/time" ] || { echo "Missing $BASE/bin/time"; exit 1; }

sequencer_busy() {
  # MinKNOW basecalling: dorado holds > 2 GB of GPU memory only while basecalling (idle ~0.4 GB)
  nvidia-smi --query-compute-apps=process_name,used_memory --format=csv,noheader,nounits 2>/dev/null \
    | awk -F', *' '$1 ~ /dorado|basecall|guppy/ && $2+0 > 2000 {b=1} END{exit !b}' && return 0
  # raw data written in the last 15 min (also catches runs with live basecalling off); first hit only, max 60 s
  [ -n "$(timeout 60 find /data -path /data/docker -prune -o -path /data/rkalendar -prune -o -name '*.pod5' -mmin -15 -print -quit 2>/dev/null)" ]
}

run_tool() {   # name genome fasta_rel image main_output_name_pattern command
  local NAME=$1 G=$2 FASTA_REL=$3 IMG=$4 PAT=$5 CMD=$6
  local OUT=runs/$NAME/$G
  local L=$LOG; [ "$G" = test ] && L=$BASE/runs/run_log_test.csv
  if [ -f "$BASE/$OUT/DONE" ]; then echo "$NAME on $G already done, skipping"; return 0; fi
  docker image inspect "$IMG" >/dev/null 2>&1 || { echo "!! image $IMG not built; skipping $NAME"; return 1; }
  if sequencer_busy; then echo "Sequencing run detected; stopping before $NAME on $G."; exit 1; fi
  rm -rf "$BASE/$OUT" "$BASE/tmp/${NAME}_$G"; mkdir -p "$BASE/$OUT" "$BASE/tmp/${NAME}_$G"
  local L1 S SI; L1=$(cut -d' ' -f1 /proc/loadavg); S=$(date +%s); SI=$(date -Iseconds)
  echo "=== $NAME on $G started $(date) on CPUs $CPUS ==="

  docker run --rm --user "$(id -u):$(id -g)" \
    --cpuset-cpus=$CPUS --cpuset-mems=$MEMS --memory=$MEM --memory-swap=$MEM \
    -v "$BASE":/data -v "$BASE/bin/time":/usr/bin/time:ro \
    -v "$BASE/tmp/${NAME}_$G":/tmp -e TMPDIR=/tmp -e HOME=/tmp \
    -w /data/$OUT --entrypoint "" "$IMG" \
    /usr/bin/time -v -o /data/$OUT/time.log bash -c "ln -sf /data/$FASTA_REL $G.fa && $CMD" \
    > "$BASE/$OUT/$NAME.log" 2>&1
  local CODE=$?

  local E EI L2 F N; E=$(date +%s); EI=$(date -Iseconds); L2=$(cut -d' ' -f1 /proc/loadavg)
  echo "prom,$NAME,$G,$SI,$EI,$((E-S)),$CODE,$IMG,$L1,$L2" >> "$L"
  N=0; for F in $(find "$BASE/$OUT" -name "$PAT" -type f 2>/dev/null); do N=$(( N + $(grep -vc '^#' "$F") )); done
  if [ $CODE -eq 0 ] && [ "$N" -gt 0 ]; then
    touch "$BASE/$OUT/DONE"; echo "=== $NAME on $G OK in $(( (E-S)/60 )) min; $N lines in files matching $PAT ==="; return 0
  else
    echo "!! $NAME on $G FAILED (exit $CODE, $N lines in $PAT); see $BASE/$OUT/$NAME.log; output files:"; ls "$BASE/$OUT" | head -20; return 1
  fi
}

srf() {   # genome fasta_rel
  run_tool srf "$1" "$2" "$SRF_IMG" "$1.srf-aln.bed" "
    mkdir -p kmc_tmp &&
    kmc -fm -k151 -t16 -ci20 -cs100000 $1.fa $1.count.kmc kmc_tmp &&
    kmc_dump $1.count.kmc $1.count.txt &&
    srf -p $1 $1.count.txt > $1.srf.fa &&
    srfutils.js enlong $1.srf.fa > $1.srf.enlong.fa &&
    minimap2 -t 16 -c -N1000000 -f1000 -r100,100 $1.srf.enlong.fa $1.fa > $1.srf-aln.paf &&
    srfutils.js paf2bed $1.srf-aln.paf > $1.srf-aln.bed &&
    rm -rf kmc_tmp $1.count.kmc.kmc_pre $1.count.kmc.kmc_suf"
}

trash() {   # genome fasta_rel
  run_tool trash "$1" "$2" "$TRASH_IMG" "*.gff" \
    "mkdir -p out && TRASH_run.sh /data/runs/trash/$1/$1.fa --o /data/runs/trash/$1/out --par 16"
}

T=genomes/test/test.fa
CHM=genomes/chm13/chm13v2.0.fa

srf test $T && srf chm13 $CHM
trash test $T && trash chm13 $CHM

echo "$(date)  satellite queue finished."
