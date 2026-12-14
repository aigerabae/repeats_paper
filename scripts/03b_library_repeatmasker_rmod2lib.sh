#!/usr/bin/env bash
# RepeatMasker with the RepeatModeler2 de novo library (-lib), so RepeatModeler2 can be scored on coordinates
# like the other tools. Same image, engine and options as 03; only -lib replaces -species.
# Needs runs/repeatmodeler2/<genome>/<genome>-families.fa (script 04).
#
# Usage: [SLOT=..] [DRY_RUN=1] bash scripts/03b_library_repeatmasker_rmod2lib.sh <genome>
source "$(dirname "$0")/lib/common.sh"
source "$(dirname "$0")/lib/repeatmasker_loop.sh"
load_genome "${1:-}"
LIB=runs/repeatmodeler2/$GENOME/$GENOME-families.fa
[ -s "$BASE/$LIB" ] || [ "$DRY_RUN" = 1 ] || die "RepeatModeler2 library not found: $BASE/$LIB (run script 04 first)"
rm_loop repeatmasker_rmod2lib RepeatMasker-RM2lib "-lib /data/$LIB"
