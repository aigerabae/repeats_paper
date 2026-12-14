#!/usr/bin/env bash
# TRASH (commit f7d53a0), defaults, --par 16, with ONE FASTA FILE PER CHROMOSOME (TRASH accepts several files).
# Why per chromosome: run on a whole-genome FASTA, every R worker holds the whole genome (~15 GB on CHM13), so
# 16 workers exceed 56 GB; the kernel killed 11 of 16 workers and TRASH still exited 0 with results for only
# 7 of 24 chromosomes (docs/lessons.md). Splitting only the input changes nothing in the algorithm.
# Largest chromosomes first. DONE only if every sequence appears in TRASH's GFF and no worker was killed.
#
# Usage: [SLOT=..] [DRY_RUN=1] bash scripts/10b_satellite_trash_perchrom.sh <genome>
source "$(dirname "$0")/lib/common.sh"
load_genome "${1:-}"
O=runs/trash_perchrom/$GENOME
already_done $O && exit 0
require_chroms; choose_slot; preflight; fresh_dir $O trash_perchrom_$GENOME
FILES=$(sort -k2,2nr "$BASE/$FASTA_REL.fai" | cut -f1 | sed "s|^|/data/$CHROMS_REL/|; s|$|.fa|" | tr '\n' ' ')
TOOL_LOG=$BASE/$O/trash.log
run_container trash_perchrom TRASH-perchrom "$(resolve_image $IMG_TRASH)" \
  "mkdir -p /data/$O/out && TRASH_run.sh $FILES --o /data/$O/out --par $THREADS"
NCHR=$(cat $BASE/$O/out/*.gff 2>/dev/null | grep -v '^#' | cut -f1 | sort -u | wc -l)
[ "$DRY_RUN" = 1 ] || [ "$NCHR" -eq "$NSEQ" ] || { echo "!! TRASH: results for $NCHR of $NSEQ sequences"; [ "$RUN_CODE" -eq 0 ] && RUN_CODE=98; }
grep -q "did not deliver results" "$BASE/$O/trash.log" 2>/dev/null && { echo "!! TRASH: parallel workers lost (see trash.log)"; [ "$RUN_CODE" -eq 0 ] && RUN_CODE=97; }
finish "repeats on $NCHR/$NSEQ sequences" "$(lines $BASE/$O/out/*.gff)"
