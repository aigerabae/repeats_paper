#!/usr/bin/env bash
# RepeatModeler 2.0.9 with the LTR structural module (-LTRStruct), defaults otherwise. Multi-day on 3 Gb.
# Output library: runs/repeatmodeler2/<genome>/<genome>-families.fa (placed on the genome by script 03b).
# If interrupted, RepeatModeler leaves RM_<pid>.<date>/ in the output folder; resume by hand with
#   -recoverDir (add the segments' times up; see PROTOCOL.md "Restarts").
#
# Usage: [SLOT=..] [DRY_RUN=1] bash scripts/04_denovo_repeatmodeler2.sh <genome>
source "$(dirname "$0")/lib/common.sh"
load_genome "${1:-}"
O=runs/repeatmodeler2/$GENOME
already_done $O && exit 0
choose_slot; preflight; fresh_dir $O repeatmodeler2_$GENOME
TOOL_LOG=$BASE/$O/repeatmodeler.log
run_container repeatmodeler2 RepeatModeler2 "$(resolve_image $IMG_TETOOLS)" "
  BuildDatabase -name $GENOME $FASTA &&
  RepeatModeler -database $GENOME -threads $THREADS -LTRStruct"
finish "library sequences" "$(grep -c '^>' $BASE/$O/$GENOME-families.fa 2>/dev/null)"
