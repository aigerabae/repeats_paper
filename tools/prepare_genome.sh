#!/usr/bin/env bash
# Prepare a genome for the benchmark: the same steps for every genome, so inputs are comparable.
#   1. decompress if needed; keep only the first word of each header (">chr1 some text" -> ">chr1")
#   2. uppercase all sequence (soft-masking removed: tools must find repeats themselves; some tools skip or
#      treat lowercase differently)
#   3. checks: unique IDs, ID length, characters other than ACGTN, sequence count, total length
#   4. write <fasta>.fai (computed here; no samtools needed), <fasta>.md5, and one FASTA per sequence in the
#      chroms folder (+ .complete marker), used by RepeatMasker, mreps and TRASH
# Renaming sequences (e.g. RefSeq accessions -> chr1..chrY) is genome-specific: do it BEFORE this step and
# record it in docs/genomes/<name>.md (see docs/genomes/chm13.md for CHM13).
#
# Usage: bash tools/prepare_genome.sh <name> <input.fa[.gz]>
#   writes  $BASE/genomes/<name>/<name>.fa  and  $BASE/genomes/<name>_chroms/
#   then add a row for <name> to config/genomes.tsv (fasta = genomes/<name>/<name>.fa,
#   chroms_dir = genomes/<name>_chroms) with the species settings.
set -euo pipefail
REPO=$(cd "$(dirname "$0")/.." && pwd)
source "${MACHINE_ENV:-$REPO/config/machine.env}"
NAME=${1:?genome name}; IN=${2:?input FASTA (.fa or .fa.gz)}
OUTD=$BASE/genomes/$NAME; FA=$OUTD/$NAME.fa; CH=$BASE/genomes/${NAME}_chroms
[ -e "$FA" ] && { echo "$FA exists; remove it first if you really want to redo it"; exit 1; }
mkdir -p "$OUTD"
echo "== writing $FA (first word of headers, uppercase sequence)"
{ case "$IN" in *.gz) zcat "$IN" ;; *) cat "$IN" ;; esac; } \
  | awk '/^>/ {print $1; next} {print toupper($0)}' > "$FA"

echo "== checks"
awk '/^>/ {n[$1]++; if (length($1) - 1 > max) max = length($1) - 1; next}
     {gsub(/[ACGTN]/, ""); other += length($0)}
     END {for (k in n) if (n[k] > 1) {print "!! duplicate ID " k; bad = 1}
          print "longest ID: " max " characters" (max > 13 ? "  (!! EDTA shortens IDs longer than 13-16 characters; prefer short names)" : "")
          print "characters other than ACGTN: " other + 0 (other ? "  (IUPAC codes; check they are expected)" : "")
          exit bad}' "$FA"

echo "== index (.fai) and md5"
awk 'BEGIN {off = 0}
     /^>/ {if (name != "") print name "\t" len "\t" start "\t" lb "\t" lw; name = substr($1, 2); len = 0; lb = 0; off += length($0) + 1; start = off; next}
     {if (lb == 0) {lb = length($0); lw = lb + 1}; len += length($0); off += length($0) + 1}
     END {if (name != "") print name "\t" len "\t" start "\t" lb "\t" lw}' "$FA" > "$FA.fai"
( cd "$OUTD" && md5sum "$NAME.fa" > "$NAME.fa.md5" )
echo "sequences: $(wc -l < "$FA.fai")   total: $(awk '{s += $2} END {print s}' "$FA.fai") bp   md5: $(cut -d' ' -f1 "$FA.md5")"

echo "== one file per sequence in $CH"
rm -rf "$CH"; mkdir -p "$CH"
awk -v d="$CH" '/^>/ {if (f) close(f); f = d "/" substr($1, 2) ".fa"} {print > f}' "$FA"
[ "$(ls "$CH"/*.fa | wc -l)" -eq "$(wc -l < "$FA.fai")" ] && touch "$CH/.complete"
echo "done. Add a row to config/genomes.tsv:"
printf '%s\tgenomes/%s/%s.fa\tgenomes/%s_chroms\t<rm_species>\t<others|Rice|Maize>\t<0|1>\t<others|rice|maize>\t<curated|dfam folder>\t<notes>\n' "$NAME" "$NAME" "$NAME" "$NAME"
