#!/usr/bin/env bash
# Slot D overnight queue (v2): wait for the EDTA chr21 validation run that is already running,
# then start EDTA on CHM13 only if chr21 passed AND its peak memory leaves room under the 56 GB limit.
# Does NOT start or restart chr21 itself.
#
#   tmux new -s slotD
#   bash /data/rkalendar/benchmark2/scripts/queue_slotD_edta.sh
#   Ctrl-b d

BASE=/data/rkalendar/benchmark2
S=$BASE/scripts/06_te_edta.sh
MAX_PEAK_GB=40          # chr21 peak above this -> don't risk CHM13 overnight
cd $BASE

pgrep -f "06_te_edta.sh chr21" >/dev/null || [ -f runs/edta/chr21/DONE ] || \
  { echo "EDTA chr21 is neither running nor done; nothing to wait for. Exiting."; exit 1; }

echo "$(date)  waiting for EDTA on chr21 to finish..."
while pgrep -f "06_te_edta.sh chr21" >/dev/null; do sleep 120; done

[ -f runs/edta/chr21/DONE ] || { echo "$(date)  chr21 FAILED; not starting CHM13. See runs/edta/chr21/edta.log"; exit 1; }

PEAK_KB=$(grep "Maximum resident" runs/edta/chr21/time.log | awk '{print $NF}')
PEAK_GB=$(( PEAK_KB / 1024 / 1024 ))
echo "$(date)  chr21 passed; peak memory ${PEAK_GB} GB"
if [ "$PEAK_GB" -ge "$MAX_PEAK_GB" ]; then
  echo "Peak memory on chr21 is ${PEAK_GB} GB (limit for going ahead: ${MAX_PEAK_GB} GB); CHM13 could run out of memory. Not starting."
  exit 1
fi

echo "$(date)  starting EDTA on CHM13"
bash $S chm13 genomes/chm13/chm13v2.0.fa
