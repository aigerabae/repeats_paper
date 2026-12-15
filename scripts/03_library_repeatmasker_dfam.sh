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
# Per-genome Dfam (config/genomes.tsv, rm_dfam): "curated" = DFAM_DIR, curated families only (CHM13).
# A folder relative to BASE = a FamDB with uncurated partitions added, run with -uncurated: for taxa that
# curated Dfam does not cover (Arabidopsis: 0 curated families; docs/genomes/arabidopsis.md). Deviation.
if [ "$RM_DFAM" = curated ]; then RM_FAMDB=$DFAM_DIR; UNC=""; LABEL=RepeatMasker-Dfam4.0
else RM_FAMDB=$BASE/$RM_DFAM; UNC=" -uncurated"; LABEL=RepeatMasker-Dfam4.0-uncurated; fi
ls "$RM_FAMDB"/*.0.h5 >/dev/null 2>&1 || [ "$DRY_RUN" = 1 ] || die "No Dfam FamDB root partition in $RM_FAMDB"
rm_loop repeatmasker_dfam $LABEL "-species '$RM_SPECIES'$UNC"
