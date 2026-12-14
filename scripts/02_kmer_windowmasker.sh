#!/usr/bin/env bash
# WindowMasker, default settings, two steps in one container: count k-mers (-mk_counts), then mask (-ustat).
# Each step is timed separately (time_counts.log, time_mask.log); the tool's runtime is their sum.
#
# Usage: [SLOT=..] [DRY_RUN=1] bash scripts/02_kmer_windowmasker.sh <genome>
source "$(dirname "$0")/lib/common.sh"
load_genome "${1:-}"
O=runs/windowmasker/$GENOME
already_done $O && exit 0
choose_slot; preflight; fresh_dir $O windowmasker_$GENOME
TIME_IN_CMD=1
run_container windowmasker windowmasker "$(resolve_image $IMG_BLAST)" "
  /usr/bin/time -v -o /data/$O/time_counts.log \
    windowmasker -mk_counts -in $FASTA -infmt fasta -out /data/$O/$GENOME.wm.counts &&
  /usr/bin/time -v -o /data/$O/time_mask.log \
    windowmasker -ustat /data/$O/$GENOME.wm.counts -in $FASTA -infmt fasta \
      -outfmt interval -out /data/$O/$GENOME.wm.intervals"
finish "intervals" "$(grep -vc '^>' $BASE/$O/$GENOME.wm.intervals 2>/dev/null)"
