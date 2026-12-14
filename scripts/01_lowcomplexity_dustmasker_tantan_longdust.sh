#!/usr/bin/env bash
# Low-complexity maskers, one after another on one genome: dustmasker, tantan, longdust. Default settings.
# dustmasker and longdust are single-threaded; the 16-CPU allocation is the standard one (report CPU time too).
#
# Usage: [SLOT=..] [DRY_RUN=1] bash scripts/01_lowcomplexity_dustmasker_tantan_longdust.sh <genome> [tools]
#   tools: comma-separated subset of dustmasker,tantan,longdust (default: all)
source "$(dirname "$0")/lib/common.sh"
load_genome "${1:-}"; TOOLS=",${2:-dustmasker,tantan,longdust},"
choose_slot; preflight
want() { [[ $TOOLS == *,$1,* ]]; }
FAILED=""

if want dustmasker && ! already_done runs/dustmasker/$GENOME; then
  O=runs/dustmasker/$GENOME; fresh_dir $O dustmasker_$GENOME
  run_container dustmasker dustmasker "$(resolve_image $IMG_BLAST)" \
    "dustmasker -in $FASTA -outfmt interval -out /data/$O/$GENOME.dust.intervals"
  finish "intervals" "$(grep -vc '^>' $BASE/$O/$GENOME.dust.intervals 2>/dev/null)" || FAILED+=" dustmasker"
fi

if want tantan && ! already_done runs/tantan/$GENOME; then
  O=runs/tantan/$GENOME; fresh_dir $O tantan_$GENOME
  run_container tantan tantan "$(resolve_image $IMG_TANTAN)" \
    "tantan -f 3 $FASTA > /data/$O/$GENOME.tantan.bed"
  finish "BED lines" "$(lines $BASE/$O/$GENOME.tantan.bed)" || FAILED+=" tantan"
fi

if want longdust && ! already_done runs/longdust/$GENOME; then
  O=runs/longdust/$GENOME; fresh_dir $O longdust_$GENOME
  run_container longdust longdust "$(resolve_image $IMG_LONGDUST)" \
    "longdust $FASTA > /data/$O/$GENOME.longdust.bed"
  finish "BED lines" "$(lines $BASE/$O/$GENOME.longdust.bed)" || FAILED+=" longdust"
fi

[ -z "$FAILED" ] && echo "All low-complexity tools OK for $GENOME." || { echo "Failed:$FAILED"; exit 1; }
