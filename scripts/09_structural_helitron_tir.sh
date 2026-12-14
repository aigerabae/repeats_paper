#!/usr/bin/env bash
# Slot B: structural Helitron and TIR finders from the EDTA 2.3.0 image (no extra download).
#   1. HelitronScanner 1.1, standalone 4-step workflow from its manual (scanHead, scanTail, pairends, draw),
#      on both strands, default thresholds, bundled training set (TrainingSet/head.lcvs, tail.lcvs).
#   2. TIR-Learner (v1.0 as packaged in EDTA 2.3.0), species "others" (no maize/rice homology check), defaults.
# Each tool runs on chr21 first; CHM13 only starts if chr21 passed.
# Resource settings only (not algorithm): HelitronScanner -threads_LCV 16 and Java heap -Xmx48g;
# TIR-Learner -p 16. Whole chromosomes are scanned unsplit (-buffer_size 0), as in the manual's example.
#
#   tmux new -d -s slotB "cd /data/rkalendar/benchmark2; bash scripts/09_structural_helitron_tir.sh; exec bash"

set -uo pipefail

BASE=/data/rkalendar/benchmark2
TAG=quay.io/biocontainers/edta:2.3.0--hdfd78af_1
CPUS=${CPUS:-64-79}
MEMS=${MEMS:-1}
MEM=56g
LOG=$BASE/runs/run_log_prom.csv
HS=/usr/local/share/HelitronScanner

IMG=$(docker inspect --format='{{index .RepoDigests 0}}' $TAG 2>/dev/null) || { echo "Pull $TAG first"; exit 1; }
[ -x "$BASE/bin/time" ] || { echo "Missing $BASE/bin/time"; exit 1; }

sequencer_busy() {
  # MinKNOW basecalling: dorado holds > 2 GB of GPU memory only while basecalling (idle ~0.4 GB)
  nvidia-smi --query-compute-apps=process_name,used_memory --format=csv,noheader,nounits 2>/dev/null \
    | awk -F', *' '$1 ~ /dorado|basecall|guppy/ && $2+0 > 2000 {b=1} END{exit !b}' && return 0
  # raw data written in the last 15 min (also catches runs with live basecalling off); first hit only, max 60 s
  [ -n "$(timeout 60 find /data -path /data/docker -prune -o -path /data/rkalendar -prune -o -name '*.pod5' -mmin -15 -print -quit 2>/dev/null)" ]
}

run_tool() {   # name genome fasta_rel main_output_name_pattern command
  local NAME=$1 G=$2 FASTA_REL=$3 PAT=$4 CMD=$5
  local OUT=runs/$NAME/$G
  if [ -f "$BASE/$OUT/DONE" ]; then echo "$NAME on $G already done, skipping"; return 0; fi
  if sequencer_busy; then echo "Sequencing run detected; stopping before $NAME on $G."; exit 1; fi
  rm -rf "$BASE/$OUT" "$BASE/tmp/${NAME}_$G"; mkdir -p "$BASE/$OUT" "$BASE/tmp/${NAME}_$G"
  local L1 S SI; L1=$(cut -d' ' -f1 /proc/loadavg); S=$(date +%s); SI=$(date -Iseconds)
  echo "=== $NAME on $G started $(date) on CPUs $CPUS ==="

  docker run --rm --user "$(id -u):$(id -g)" \
    --cpuset-cpus=$CPUS --cpuset-mems=$MEMS --memory=$MEM --memory-swap=$MEM \
    -v "$BASE":/data -v "$BASE/bin/time":/usr/bin/time:ro \
    -v "$BASE/tmp/${NAME}_$G":/tmp -e TMPDIR=/tmp -e HOME=/tmp \
    -w /data/$OUT "$IMG" \
    /usr/bin/time -v -o /data/$OUT/time.log bash -c "ln -sf /data/$FASTA_REL $G.fa && $CMD" \
    > "$BASE/$OUT/$NAME.log" 2>&1
  local CODE=$?

  local E EI L2 F N; E=$(date +%s); EI=$(date -Iseconds); L2=$(cut -d' ' -f1 /proc/loadavg)
  echo "prom,$NAME,$G,$SI,$EI,$((E-S)),$CODE,$IMG,$L1,$L2" >> "$LOG"
  N=0; for F in $(find "$BASE/$OUT" -name "$PAT" -type f 2>/dev/null); do N=$(( N + $(grep -vc '^#' "$F") )); done
  if [ $CODE -eq 0 ] && [ "$N" -gt 0 ]; then
    touch "$BASE/$OUT/DONE"; echo "=== $NAME on $G OK in $(( (E-S)/60 )) min; $N lines in files matching $PAT ==="; return 0
  else
    echo "!! $NAME on $G FAILED (exit $CODE, $N lines in $PAT); see $BASE/$OUT/$NAME.log; output files:"; ls "$BASE/$OUT" | head -20; return 1
  fi
}

helitronscanner() {   # genome fasta_rel
  local G=$1 J="java -Xmx48g -jar $HS/HelitronScanner.jar"
  run_tool helitronscanner "$G" "$2" "*.draw.hel.fa" "
    $J scanHead -lcv_filepath $HS/TrainingSet/head.lcvs -genome $G.fa -buffer_size 0 -threads_LCV 16 -output $G.head &&
    $J scanTail -lcv_filepath $HS/TrainingSet/tail.lcvs -genome $G.fa -buffer_size 0 -threads_LCV 16 -output $G.tail &&
    $J pairends -head_score $G.head -tail_score $G.tail -output $G.pairends &&
    $J draw -pscore $G.pairends -genome $G.fa -output $G.draw --pure &&
    $J scanHead -lcv_filepath $HS/TrainingSet/head.lcvs -genome $G.fa -buffer_size 0 -threads_LCV 16 -output $G.rc.head --rc &&
    $J scanTail -lcv_filepath $HS/TrainingSet/tail.lcvs -genome $G.fa -buffer_size 0 -threads_LCV 16 -output $G.rc.tail --rc &&
    $J pairends -head_score $G.rc.head -tail_score $G.rc.tail -output $G.rc.pairends --rc &&
    $J draw -pscore $G.rc.pairends -genome $G.fa -output $G.rc.draw --pure"
}

tir_learner() {   # genome fasta_rel
  run_tool tir_learner "$1" "$2" "*.gff3" \
    "TIR-Learner -g $1.fa -s others -p 16 -o /data/runs/tir_learner/$1/out"
}

C21=genomes/chm13_chroms/chr21.fa
CHM=genomes/chm13/chm13v2.0.fa

helitronscanner chr21 $C21 && helitronscanner chm13 $CHM
tir_learner chr21 $C21 && tir_learner chm13 $CHM

echo "$(date)  Helitron/TIR queue finished."
