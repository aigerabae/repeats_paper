#!/usr/bin/env bash
# Tandem repeats and k-mer masking, one after another on one genome: TRF -> Red -> mreps -> ULTRA -> MISA.
#   TRF    UCSC simpleRepeat parameters "2 7 7 80 10 50 2000"; -l 30 allows arrays up to 30 Mb (T2T satellites)
#   Red    -frm 2 (chrom/start/end output), -cor 16. Red reads EVERY .fa in the folder it is given, so it gets
#          a folder holding only a link to this genome (runs/red/<genome>/gnm/)
#   mreps  defaults, one sequence at a time (files from chroms_dir)
#   ULTRA  default model (max period 100), -t 16, BED output
#   MISA   default misa.ini (SSR definitions 1-10,2-6,3-5,4-5,5-5,6-5; GFF output), one .gff per sequence
# Each tool: DONE only if exit 0 and its main output is non-empty; DONE tools are skipped on rerun.
#
# Usage: [SLOT=..] [DRY_RUN=1] bash scripts/05_tandem_trf_red_mreps_ultra_misa.sh <genome> [tools]
#   tools: comma-separated subset of trf,red,mreps,ultra,misa (default: all, in that order)
source "$(dirname "$0")/lib/common.sh"
load_genome "${1:-}"; TOOLS=",${2:-trf,red,mreps,ultra,misa},"
want() { [[ $TOOLS == *,$1,* ]]; }
want mreps && require_chroms
choose_slot; preflight
FAILED=""

if want trf && ! already_done runs/trf/$GENOME; then
  O=runs/trf/$GENOME; fresh_dir $O trf_$GENOME
  run_container trf trf "$(resolve_image $IMG_TRF)" \
    "trf $FASTA 2 7 7 80 10 50 2000 -h -ngs -l 30 > $GENOME.trf.ngs"
  finish "lines" "$(lines $BASE/$O/$GENOME.trf.ngs)" || FAILED+=" trf"
fi

if want red && ! already_done runs/red/$GENOME; then
  O=runs/red/$GENOME; fresh_dir $O red_$GENOME
  run_container red red "$(resolve_image $IMG_RED)" \
    "mkdir -p gnm rpt && ln -sf $FASTA gnm/$FASTA_BASE && Red -gnm gnm -rpt rpt -frm 2 -cor $THREADS"
  finish "repeat lines" "$(lines $BASE/$O/rpt/*)" || FAILED+=" red"
fi

if want mreps && ! already_done runs/mreps/$GENOME; then
  O=runs/mreps/$GENOME; fresh_dir $O mreps_$GENOME
  run_container mreps mreps "$(resolve_image $IMG_MREPS)" \
    'for f in /data/'"$CHROMS_REL"'/*.fa; do c=$(basename $f .fa); mreps -fasta $f > $c.mreps || exit 1; done'
  NF=$(ls $BASE/$O/*.mreps 2>/dev/null | wc -l)
  [ "$DRY_RUN" = 1 ] || [ "$NF" -eq "$NSEQ" ] || { echo "!! mreps: $NF of $NSEQ sequences have output"; [ "$RUN_CODE" -eq 0 ] && RUN_CODE=98; }
  finish "lines in $NF .mreps files" "$(lines $BASE/$O/*.mreps)" || FAILED+=" mreps"
fi

if want ultra && ! already_done runs/ultra/$GENOME; then
  O=runs/ultra/$GENOME; fresh_dir $O ultra_$GENOME
  run_container ultra ultra "$(resolve_image $IMG_ULTRA)" \
    "ultra -t $THREADS --bed -o $GENOME.ultra.bed $FASTA"
  finish "BED lines" "$(lines $BASE/$O/$GENOME.ultra.bed)" || FAILED+=" ultra"
fi

if want misa && ! already_done runs/misa/$GENOME; then
  O=runs/misa/$GENOME; fresh_dir $O misa_$GENOME
  run_container misa misa "$(resolve_image $IMG_MISA)" \
    "cp /opt/misa/misa.ini . && ln -sf $FASTA $GENOME.fa && perl /opt/misa/misa.pl $GENOME.fa"
  NF=$(ls $BASE/$O/*.gff 2>/dev/null | wc -l)
  # MISA once exited 0 with no output: require one .gff per sequence
  [ "$DRY_RUN" = 1 ] || [ "$NF" -eq "$NSEQ" ] || { echo "!! MISA: $NF of $NSEQ sequences have a .gff"; [ "$RUN_CODE" -eq 0 ] && RUN_CODE=98; }
  finish "GFF lines in $NF files" "$(lines $BASE/$O/*.gff)" || FAILED+=" misa"
fi

[ -z "$FAILED" ] && echo "All tandem/k-mer tools OK for $GENOME." || { echo "Failed:$FAILED (fix, then rerun; finished tools are skipped)"; exit 1; }
