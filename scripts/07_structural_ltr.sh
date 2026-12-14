#!/usr/bin/env bash
# Slot B overnight: structural LTR tools from the EDTA 2.3.0 image (same image, no extra download).
#   1. LTR_FINDER (v1.07, via its official parallel wrapper LTR_FINDER_parallel, wrapper defaults)
#   2. LTR_retriever (inputs: LTR_FINDER output + LTRharvest run as LTR_retriever's README recommends)
# Each tool is run on chr21 first (a test with real LTRs); CHM13 only starts if chr21 passed.
# Waits for the slot B queue (script 05) to finish first.
#
#   tmux new -s slotB2
#   bash /data/rkalendar/benchmark2/scripts/07_structural_ltr.sh
#   Ctrl-b d

set -uo pipefail

BASE=/data/rkalendar/benchmark2
TAG=quay.io/biocontainers/edta:2.3.0--hdfd78af_1
CPUS=${CPUS:-64-79}
MEMS=${MEMS:-1}
MEM=56g
LOG=$BASE/runs/run_log_prom.csv

IMG=$(docker inspect --format='{{index .RepoDigests 0}}' $TAG 2>/dev/null) || { echo "Pull $TAG first"; exit 1; }
[ -x "$BASE/bin/time" ] || { echo "Missing $BASE/bin/time"; exit 1; }

sequencer_busy() {
  # MinKNOW basecalling: dorado holds > 2 GB of GPU memory only while basecalling (idle ~0.4 GB)
  nvidia-smi --query-compute-apps=process_name,used_memory --format=csv,noheader,nounits 2>/dev/null \
    | awk -F', *' '$1 ~ /dorado|basecall|guppy/ && $2+0 > 2000 {b=1} END{exit !b}' && return 0
  # raw data written in the last 15 min (also catches runs with live basecalling off); first hit only, max 60 s
  [ -n "$(timeout 60 find /data -path /data/docker -prune -o -path /data/rkalendar -prune -o -name '*.pod5' -mmin -15 -print -quit 2>/dev/null)" ]
}

run_tool() {   # name genome fasta_rel main_output command
  local NAME=$1 G=$2 FASTA_REL=$3 MAIN=$4 CMD=$5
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

  local E EI L2 N; E=$(date +%s); EI=$(date -Iseconds); L2=$(cut -d' ' -f1 /proc/loadavg)
  echo "prom,$NAME,$G,$SI,$EI,$((E-S)),$CODE,$IMG,$L1,$L2" >> "$LOG"
  N=$(cat $BASE/$OUT/$MAIN 2>/dev/null | grep -vc '^#')
  if [ $CODE -eq 0 ] && [ "${N:-0}" -gt 0 ]; then
    touch "$BASE/$OUT/DONE"; echo "=== $NAME on $G OK in $(( (E-S)/60 )) min; $N lines in $MAIN ==="; return 0
  else
    echo "!! $NAME on $G FAILED (exit $CODE, ${N:-0} lines); see $BASE/$OUT/$NAME.log"; return 1
  fi
}

ltr_finder() {   # genome fasta_rel
  run_tool ltr_finder "$1" "$2" "$1.fa.finder.combine.scn" \
    "LTR_FINDER_parallel -seq $1.fa -threads 16 -harvest_out -size 1000000 -time 300"
}

ltr_retriever() {   # genome fasta_rel  (needs LTR_FINDER output for the same genome)
  local F=/data/runs/ltr_finder/$1/$1.fa.finder.combine.scn
  run_tool ltr_retriever "$1" "$2" "$1.fa.mod.pass.list.gff3" \
    "/usr/bin/time -v -o time_ltrharvest.log bash -c '
       gt suffixerator -db $1.fa -indexname $1.fa -tis -suf -lcp -des -ssp -sds -dna -parts 4 &&
       gt ltrharvest -index $1.fa -minlenltr 100 -maxlenltr 7000 -mintsd 4 -maxtsd 6 -motif TGCA -motifmis 1 \
         -similar 85 -vic 10 -seed 20 -seqids yes > $1.fa.harvest.scn' &&
     LTR_retriever -genome $1.fa -inharvest $1.fa.harvest.scn -infinder $F -threads 16 -noanno"
}

echo "$(date)  waiting for the slot B queue (MISA) to finish..."
while pgrep -f "red,ultra,mreps,misa" >/dev/null; do sleep 120; done

C21=genomes/chm13_chroms/chr21.fa
CHM=genomes/chm13/chm13v2.0.fa

ltr_finder chm13 $CHM && ltr_retriever chm13 $CHM
echo "$(date)  structural LTR queue finished."
