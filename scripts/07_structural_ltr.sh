#!/usr/bin/env bash
# Structural LTR finders from the EDTA 2.3.0 image:
#   1. LTR_FINDER 1.07 via its parallel wrapper LTR_FINDER_parallel (wrapper defaults; -harvest_out format)
#   2. LTR_retriever, with LTR_FINDER's output plus LTRharvest (settings recommended in LTR_retriever's README),
#      -noanno: intact elements only (no whole-genome annotation with its library)
# LTR_retriever's time.log covers LTRharvest + LTR_retriever (time_ltrharvest.log is the LTRharvest part, a
# subset: do not add the two). The full pipeline cost is LTR_FINDER + LTR_retriever's time.log.
#
# Usage: [SLOT=..] [DRY_RUN=1] bash scripts/07_structural_ltr.sh <genome> [tools]
#   tools: ltr_finder,ltr_retriever (default both; ltr_retriever needs ltr_finder DONE)
source "$(dirname "$0")/lib/common.sh"
load_genome "${1:-}"; TOOLS=",${2:-ltr_finder,ltr_retriever},"
want() { [[ $TOOLS == *,$1,* ]]; }
choose_slot; preflight
IMG=$(resolve_image $IMG_EDTA)

if want ltr_finder && ! already_done runs/ltr_finder/$GENOME; then
  O=runs/ltr_finder/$GENOME; fresh_dir $O ltr_finder_$GENOME
  run_container ltr_finder ltr_finder "$IMG" \
    "ln -sf $FASTA $GENOME.fa && LTR_FINDER_parallel -seq $GENOME.fa -threads $THREADS -harvest_out -size 1000000 -time 300"
  finish "lines in $GENOME.fa.finder.combine.scn" "$(lines $BASE/$O/$GENOME.fa.finder.combine.scn)" || exit 1
fi

if want ltr_retriever && ! already_done runs/ltr_retriever/$GENOME; then
  F=runs/ltr_finder/$GENOME/$GENOME.fa.finder.combine.scn
  [ -f "$BASE/runs/ltr_finder/$GENOME/DONE" ] || [ "$DRY_RUN" = 1 ] || die "LTR_FINDER not DONE for $GENOME"
  O=runs/ltr_retriever/$GENOME; fresh_dir $O ltr_retriever_$GENOME
  run_container ltr_retriever ltr_retriever "$IMG" "ln -sf $FASTA $GENOME.fa &&
    /usr/bin/time -v -o time_ltrharvest.log bash -c '
       gt suffixerator -db $GENOME.fa -indexname $GENOME.fa -tis -suf -lcp -des -ssp -sds -dna -parts 4 &&
       gt ltrharvest -index $GENOME.fa -minlenltr 100 -maxlenltr 7000 -mintsd 4 -maxtsd 6 -motif TGCA -motifmis 1 \
         -similar 85 -vic 10 -seed 20 -seqids yes > $GENOME.fa.harvest.scn' &&
    LTR_retriever -genome $GENOME.fa -inharvest $GENOME.fa.harvest.scn -infinder /data/$F -threads $THREADS -noanno"
  finish "intact LTR-RT lines" "$(lines $BASE/$O/$GENOME.fa.mod.pass.list.gff3)" || exit 1
fi
