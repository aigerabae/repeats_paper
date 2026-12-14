#!/usr/bin/env bash
# RepeatMasker 4.2.6 + Dfam 4.0 curated (FamDB in DFAM_DIR), one chromosome at a time.
# REFERENCE run: the CHM13 TE truth set was itself made with RepeatMasker + Dfam, so on CHM13 this run is a
# reference, not a competitor. Species comes from config/genomes.tsv (rm_species); the Dfam partition that
# holds that taxon must be in DFAM_DIR (docs/genomes/<genome>.md).
# Options: -engine rmblast -pa 4 (4 rmblast jobs x 4 threads = the 16-core slot) -xsmall -gff
#
# Usage: [SLOT=..] [DRY_RUN=1] bash scripts/03_library_repeatmasker_dfam.sh <genome>
source "$(dirname "$0")/lib/common.sh"
source "$(dirname "$0")/lib/repeatmasker_loop.sh"
load_genome "${1:-}"
ls "$DFAM_DIR"/*.0.h5 >/dev/null 2>&1 || [ "$DRY_RUN" = 1 ] || die "No Dfam FamDB root partition in $DFAM_DIR"
rm_loop repeatmasker_dfam RepeatMasker-Dfam4.0 "-species '$RM_SPECIES'"
