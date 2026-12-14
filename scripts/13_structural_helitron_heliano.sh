#!/usr/bin/env bash
# HELIANO 1.3.1 (Helitron-like elements), default settings, -n 16.
# Image heliano-gnu:1.3.1 (docker/heliano): the same Bioconda build (heliano=1.3.1=hdfd78af_1) on Debian.
# The BioContainers image has BusyBox `sort`, which rejects `sort --parallel=16`; HELIANO then exits 0 with
# empty output (docs/lessons.md). Known tool errors in the log therefore count as failure even with exit 0.
# Positive control before a genome with few Helitrons (human): HELIANO's own example (Fusarium chr18), as a
# genome row "heliano_ctrl" (docs/tools/heliano.md). Zero elements on human is a possible real result: such a
# run is DONE with an EMPTY marker for review.
# `heliano -h` is saved to heliano_help.txt (the version's defaults, for the methods).
#
# Usage: [SLOT=..] [DRY_RUN=1] bash scripts/13_structural_helitron_heliano.sh <genome>
source "$(dirname "$0")/lib/common.sh"
load_genome "${1:-}"
O=runs/heliano/$GENOME
already_done $O && exit 0
choose_slot; preflight; fresh_dir $O heliano_$GENOME
IMG=$(resolve_image $IMG_HELIANO)
[ "$DRY_RUN" = 1 ] || docker run --rm "$IMG" heliano -h > "$BASE/$O/heliano_help.txt" 2>&1
run_container heliano HELIANO "$IMG" "heliano -g $FASTA -o /data/$O/heliano_out -n $THREADS"
if [ "$DRY_RUN" != 1 ]; then
  if grep -qE "unrecognized option|command not found|Traceback|No such file" "$BASE/$O/heliano.log"; then
    echo "!! errors in heliano.log:"; grep -nE "unrecognized option|command not found|Traceback|No such file" "$BASE/$O/heliano.log" | head
    [ "$RUN_CODE" -eq 0 ] && RUN_CODE=99
  fi
  BED=$BASE/$O/heliano_out/RC.representative.bed
  if [ "$RUN_CODE" -eq 0 ] && [ -f "$BED" ] && [ "$(lines "$BED")" -eq 0 ]; then
    touch "$BASE/$O/EMPTY"; echo "HELIANO found no elements: EMPTY marker written for review"
    finish "elements (empty output accepted; see EMPTY)" 1; exit
  fi
fi
finish "Helitron-like elements" "$(lines $BASE/$O/heliano_out/RC.representative.bed)"
