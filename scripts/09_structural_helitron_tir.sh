#!/usr/bin/env bash
# Structural Helitron and TIR finders from the EDTA 2.3.0 image:
#   1. HelitronScanner 1.1, the 4-step workflow from its manual (scanHead, scanTail, pairends, draw) on both
#      strands, default thresholds, bundled training set. Coordinates are in the FASTA headers of
#      <genome>.draw.hel.fa and <genome>.rc.draw.hel.fa (tools/to_bed.py converts them).
#   2. TIR-Learner as packaged in EDTA 2.3.0, -s from config/genomes.tsv (others | rice | maize), defaults.
# Resource settings only: HelitronScanner -threads_LCV 16, Java heap -Xmx48g; TIR-Learner -p 16.
# Whole chromosomes scanned unsplit (-buffer_size 0), as in the manual's example.
#
# Usage: [SLOT=..] [DRY_RUN=1] bash scripts/09_structural_helitron_tir.sh <genome> [tools]
#   tools: helitronscanner,tir_learner (default both)
source "$(dirname "$0")/lib/common.sh"
load_genome "${1:-}"; TOOLS=",${2:-helitronscanner,tir_learner},"
want() { [[ $TOOLS == *,$1,* ]]; }
choose_slot; preflight
IMG=$(resolve_image $IMG_EDTA)
FAILED=""

if want helitronscanner && ! already_done runs/helitronscanner/$GENOME; then
  O=runs/helitronscanner/$GENOME; fresh_dir $O helitronscanner_$GENOME
  HS=/usr/local/share/HelitronScanner; G=$GENOME; J="java -Xmx48g -jar $HS/HelitronScanner.jar"
  run_container helitronscanner helitronscanner "$IMG" "ln -sf $FASTA $G.fa &&
    $J scanHead -lcv_filepath $HS/TrainingSet/head.lcvs -genome $G.fa -buffer_size 0 -threads_LCV $THREADS -output $G.head &&
    $J scanTail -lcv_filepath $HS/TrainingSet/tail.lcvs -genome $G.fa -buffer_size 0 -threads_LCV $THREADS -output $G.tail &&
    $J pairends -head_score $G.head -tail_score $G.tail -output $G.pairends &&
    $J draw -pscore $G.pairends -genome $G.fa -output $G.draw --pure &&
    $J scanHead -lcv_filepath $HS/TrainingSet/head.lcvs -genome $G.fa -buffer_size 0 -threads_LCV $THREADS -output $G.rc.head --rc &&
    $J scanTail -lcv_filepath $HS/TrainingSet/tail.lcvs -genome $G.fa -buffer_size 0 -threads_LCV $THREADS -output $G.rc.tail --rc &&
    $J pairends -head_score $G.rc.head -tail_score $G.rc.tail -output $G.rc.pairends --rc &&
    $J draw -pscore $G.rc.pairends -genome $G.fa -output $G.rc.draw --pure"
  finish "lines in *.draw.hel.fa" "$(lines $BASE/$O/*.draw.hel.fa)" || FAILED+=" helitronscanner"
fi

if want tir_learner && ! already_done runs/tir_learner/$GENOME; then
  O=runs/tir_learner/$GENOME; fresh_dir $O tir_learner_$GENOME
  run_container tir_learner tir_learner "$IMG" \
    "ln -sf $FASTA $GENOME.fa && TIR-Learner -g $GENOME.fa -s $TIR_SPECIES -p $THREADS -o /data/$O/out"
  finish "GFF3 lines" "$(lines $BASE/$O/out/TIR-Learner-Result/TIR-Learner_FinalAnn.gff3)" || FAILED+=" tir_learner"
fi

[ -z "$FAILED" ] && echo "Helitron/TIR tools OK for $GENOME." || { echo "Failed:$FAILED"; exit 1; }
