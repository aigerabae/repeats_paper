#!/usr/bin/env bash
# TRASH on CHM13 with one FASTA file per chromosome (TRASH accepts several FASTA files as separate arguments).
# Why: in the whole-genome run (30 Nov, --par 16, 56 GB) every R worker held ~14.8 GB (the whole genome),
# so 16 workers exceeded 56 GB; the kernel killed workers within 5 minutes (dmesg: "Memory cgroup out of
# memory: Killed process ... (R)"), yet TRASH exited 0 with only 7 of 24 chromosomes in its GFF.
# With per-chromosome files each worker should only hold its own chromosome. Same TRASH settings (defaults,
# --par 16), same 16 CPUs / 56 GB; only the input is split into files (no change to the algorithm).
#
#   tmux new -d -s slotC "cd /data/rkalendar/benchmark2; bash scripts/10b_satellite_trash_perchrom.sh; exec bash"

set -uo pipefail

BASE=/data/rkalendar/benchmark2
IMG=trash:f7d53a0
CPUS=${CPUS:-0-15}
MEMS=${MEMS:-0}
MEM=56g
G=chm13
OUT=runs/trash_perchrom/$G
LOG=$BASE/runs/run_log_prom.csv
CHROMS_REL=genomes/chm13_chroms

[ -f "$BASE/$CHROMS_REL/.complete" ] || { echo "Per-chromosome files missing in $BASE/$CHROMS_REL"; exit 1; }
[ "$(ls $BASE/$CHROMS_REL/*.fa | wc -l)" -eq 24 ] || { echo "Expected 24 chromosome files"; exit 1; }
docker image inspect $IMG >/dev/null 2>&1 || { echo "Image $IMG missing"; exit 1; }
if [ -f "$BASE/$OUT/DONE" ]; then echo "already done"; exit 0; fi

sequencer_busy() {
  # MinKNOW basecalling: dorado holds > 2 GB of GPU memory only while basecalling (idle ~0.4 GB)
  nvidia-smi --query-compute-apps=process_name,used_memory --format=csv,noheader,nounits 2>/dev/null \
    | awk -F', *' '$1 ~ /dorado|basecall|guppy/ && $2+0 > 2000 {b=1} END{exit !b}' && return 0
  # raw data written in the last 15 min (also catches runs with live basecalling off); first hit only, max 60 s
  [ -n "$(timeout 60 find /data -path /data/docker -prune -o -path /data/rkalendar -prune -o -name '*.pod5' -mmin -15 -print -quit 2>/dev/null)" ]
}
if sequencer_busy; then echo "Sequencing run detected; not starting."; exit 1; fi

rm -rf "$BASE/$OUT" "$BASE/tmp/trash_perchrom"; mkdir -p "$BASE/$OUT/out" "$BASE/tmp/trash_perchrom"
# largest chromosomes first, so the slowest ones start immediately
FILES=$(sort -k2,2nr $BASE/genomes/chm13/chm13v2.0.fa.fai | cut -f1 | sed "s|^|/data/$CHROMS_REL/|; s|$|.fa|" | tr '\n' ' ')

L1=$(cut -d' ' -f1 /proc/loadavg); S=$(date +%s); SI=$(date -Iseconds)
echo "=== TRASH per-chromosome on $G started $(date) on CPUs $CPUS ==="
docker run --rm --user "$(id -u):$(id -g)" \
  --cpuset-cpus=$CPUS --cpuset-mems=$MEMS --memory=$MEM --memory-swap=$MEM \
  -v "$BASE":/data -v "$BASE/bin/time":/usr/bin/time:ro \
  -v "$BASE/tmp/trash_perchrom":/tmp -e TMPDIR=/tmp -e HOME=/tmp \
  -w /data/$OUT "$IMG" \
  /usr/bin/time -v -o /data/$OUT/time.log bash -c "TRASH_run.sh $FILES --o /data/$OUT/out --par 16" \
  > "$BASE/$OUT/trash.log" 2>&1
CODE=$?

E=$(date +%s); EI=$(date -Iseconds); L2=$(cut -d' ' -f1 /proc/loadavg)
echo "prom,TRASH-perchrom,$G,$SI,$EI,$((E-S)),$CODE,$IMG,$L1,$L2" >> "$LOG"
NCHR=$(cat $BASE/$OUT/out/*.gff 2>/dev/null | grep -v '^#' | cut -f1 | sort -u | wc -l)
N=$(cat $BASE/$OUT/out/*.gff 2>/dev/null | grep -vc '^#')
if [ $CODE -eq 0 ] && [ "$NCHR" -eq 24 ]; then
  touch "$BASE/$OUT/DONE"; echo "=== TRASH OK in $(( (E-S)/60 )) min; $N repeats on all 24 chromosomes ==="
else
  echo "!! TRASH FAILED or INCOMPLETE (exit $CODE, $N repeats on $NCHR/24 chromosomes); see $BASE/$OUT/trash.log"; exit 1
fi
