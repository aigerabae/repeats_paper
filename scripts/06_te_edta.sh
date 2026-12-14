#!/usr/bin/env bash
# EDTA 2.3.0, default settings (--sensitive 0), whole-genome annotation (--anno 1), --species from
# config/genomes.tsv (others | Rice | Maize). EDTA writes next to the genome name it is given, so the genome
# is linked into its output folder.
# Known: on CHM13 EDTA did not complete in 56 GB (AnnoSINE, its SINE step, produced 1.65 TB of alignments
# because of Alu copy number); on a 2 Mb test genome it stops at "Raw LTR results not found" (no intact
# LTRs). Use chr21 (or a chromosome of the new genome) as the validation run. See docs/tools/edta.md.
#
# Usage: [SLOT=..] [DRY_RUN=1] bash scripts/06_te_edta.sh <genome>
source "$(dirname "$0")/lib/common.sh"
load_genome "${1:-}"
O=runs/edta/$GENOME
already_done $O && exit 0
choose_slot; preflight; fresh_dir $O edta_$GENOME
run_container edta EDTA "$(resolve_image $IMG_EDTA)" "
  ln -sf $FASTA $GENOME.fa &&
  EDTA.pl --genome $GENOME.fa --species $EDTA_SPECIES --step all --sensitive 0 --anno 1 --threads $THREADS"
finish "annotation lines" "$(lines $BASE/$O/$GENOME.fa.mod.EDTA.TEanno.gff3)"
