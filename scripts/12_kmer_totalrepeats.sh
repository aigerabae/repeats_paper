#!/usr/bin/env bash
# TotalRepeats, FROZEN release v.4.1.3 (commit 8ef1795; config/totalrepeats_frozen.txt). Developed by a
# co-author: conflict-of-interest safeguards (PROTOCOL.md): run only by us, frozen release, default settings,
# no input from the developer on parameters or results, no results shared before scoring is fixed.
# Defaults (kmer=19, minimal block 80, -vector clustering, no -lib). Java heap -Xms16g -Xmx32g as in the
# README's own example for T2T-CHM13, inside the standard 56 GB container.
# Output per FASTA record in out/: <fasta>_<n>.gff (TotalRepeats' table, 1-based inclusive), .msk (soft-
# masked FASTA), .png, .svg. DONE only if exit 0 AND every record has a non-empty .gff.
# The JAR must be at $BASE/tools/TotalRepeats/dist/TotalRepeats.jar with the md5 recorded in the frozen file.
#
# Usage: [SLOT=..] [DRY_RUN=1] bash scripts/12_kmer_totalrepeats.sh <genome>
source "$(dirname "$0")/lib/common.sh"
load_genome "${1:-}"
O=runs/totalrepeats/$GENOME
JAR=$BASE/tools/TotalRepeats/dist/TotalRepeats.jar
already_done $O && exit 0
if [ "$DRY_RUN" != 1 ]; then
  [ -f "$JAR" ] || die "Missing $JAR (tools/fetch_totalrepeats.sh)"
  WANT=$(grep -o 'md5 [0-9a-f]*' "$REPO/config/totalrepeats_frozen.txt" | cut -d' ' -f2)
  [ "$(md5sum < "$JAR" | cut -d' ' -f1)" = "$WANT" ] || die "TotalRepeats.jar md5 differs from the frozen release ($WANT)"
fi
choose_slot; preflight; fresh_dir $O totalrepeats_$GENOME; [ "$DRY_RUN" = 1 ] || mkdir -p "$BASE/$O/out"
run_container totalrepeats TotalRepeats "$(resolve_image $IMG_JAVA)" \
  "java -Xms16g -Xmx32g -jar /data/tools/TotalRepeats/dist/TotalRepeats.jar $FASTA -out=/data/$O/out/"
NG=0; for F in "$BASE/$O"/out/*.gff; do [ -f "$F" ] && [ "$(grep -vc '^#' "$F")" -gt 1 ] && NG=$((NG + 1)); done
[ "$DRY_RUN" = 1 ] || [ "$NG" -eq "$NSEQ" ] || { echo "!! TotalRepeats: $NG of $NSEQ records have output"; [ "$RUN_CODE" -eq 0 ] && RUN_CODE=98; }
finish "table lines in $NG/$NSEQ records" "$(lines $BASE/$O/out/*.gff)"
