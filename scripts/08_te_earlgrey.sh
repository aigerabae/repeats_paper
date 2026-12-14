#!/usr/bin/env bash
# Earl Grey 7.4.1 on one genome, on prom. Defaults, de novo mode (no -r, so no initial Dfam mask).
# Only deviation: TEstrainer memory budget -B 48 (default 64 GiB is above the 56 GB container limit).
# Earl Grey 7.4.1 requires RepeatMasker to be configured with Dfam 4.0 before it will run; the image ships none.
# We mount our Dfam 4.0 curated FamDB (the same files RepeatMasker used) read-only into its RepeatMasker,
# plus a Libraries folder holding Earl Grey's "configuration complete" marker (the image folder is read-only to us),
# plus a famdb.conf telling FamDB 3.0.0 (used by RepeatModeler's RepeatClassifier) where Dfam is: the image's copy
# leaves FAMDB_DATA_DIR empty, so classification failed at the end of RepeatModeler (first chr21 run, 30 Nov),
# Image: the BioContainers image is BusyBox-based; Earl Grey's TEstrainer expects GNU tools and failed twice on
# chr21 (BusyBox ps "28m" in memory_guard.py; a grep option BusyBox lacks). We use our own image = the unchanged
# BioContainers image + GNU grep/sed/gawk/coreutils/findutils/procps-ng in /opt/gnu (scripts/docker/earlgrey).
# The image resets PATH at container start, so /opt/gnu/bin is added to PATH in the run command itself
# (after Earl Grey's /usr/local/bin, before BusyBox's /usr/bin).
# RESUME=1 keeps an existing output folder so Earl Grey skips its completed (checkpointed) stages;
# use only for validation runs, never for timed benchmark runs.
# 16 CPUs, 56 GB, no swap; timing inside the container.
# Marked DONE only if it exits 0 AND the final filtered repeat BED is non-empty.
#
# Usage: [CPUS=.. MEMS=..] bash 08_te_earlgrey.sh <genome_name> <fasta relative to BASE>
#   chr21 check, then CHM13 only if it passed (inside tmux):
#   bash 08_te_earlgrey.sh chr21 genomes/chm13_chroms/chr21.fa && bash 08_te_earlgrey.sh chm13 genomes/chm13/chm13v2.0.fa
# CPUS/MEMS default to slot D (16-31, node 0).

set -uo pipefail

GENOME=${1:?genome name}
FASTA_REL=${2:?fasta path relative to BASE}

BASE=/data/rkalendar/benchmark2
IMG=earlgrey-gnu:7.4.1   # BioContainers 7.4.1--hc52dbad_0 (sha256:06bc5df5...1192) + GNU tools; built from scripts/docker/earlgrey (RepeatMasker 4.2.4, RepeatModeler 2.0.9)
CPUS=${CPUS:-16-31}
MEMS=${MEMS:-0}
MEM=56g
OUT=runs/earlgrey/$GENOME
LOG=$BASE/runs/run_log_prom.csv

[ -f "$BASE/$FASTA_REL" ] || { echo "No FASTA at $BASE/$FASTA_REL"; exit 1; }
[ -x "$BASE/bin/time" ]   || { echo "Missing $BASE/bin/time"; exit 1; }
# RepeatMasker Libraries folder for Earl Grey: image's own file + marker + mount point for Dfam 4.0
LIBS=$BASE/tools/earlgrey_rm_libraries
if [ ! -f "$LIBS/.earlgrey.config.complete" ]; then
  mkdir -p "$LIBS/famdb"
  docker run --rm "$IMG" cat /usr/local/share/RepeatMasker/Libraries/RepeatAnnotationData.pm > "$LIBS/RepeatAnnotationData.pm"
  touch "$LIBS/.earlgrey.config.complete"
fi
FCONF=$BASE/tools/earlgrey_famdb.conf
[ -f "$FCONF" ] || printf "[famdb]\nFAMDB_DATA_DIR = /usr/local/share/RepeatMasker/Libraries/famdb\n" > "$FCONF"
ls $BASE/dfam/4.0/*.0.h5 >/dev/null 2>&1 || { echo "No Dfam 4.0 FamDB in $BASE/dfam/4.0"; exit 1; }
[ -f "$LOG" ] || echo "machine,tool,genome,start,end,wall_seconds,exit_code,image,load_start,load_end" > "$LOG"
if [ -f "$BASE/$OUT/DONE" ]; then echo "Earl Grey already done for $GENOME"; exit 0; fi

sequencer_busy() {
  # MinKNOW basecalling: dorado holds > 2 GB of GPU memory only while basecalling (idle ~0.4 GB)
  nvidia-smi --query-compute-apps=process_name,used_memory --format=csv,noheader,nounits 2>/dev/null \
    | awk -F', *' '$1 ~ /dorado|basecall|guppy/ && $2+0 > 2000 {b=1} END{exit !b}' && return 0
  # raw data written in the last 15 min (also catches runs with live basecalling off); first hit only, max 60 s
  [ -n "$(timeout 60 find /data -path /data/docker -prune -o -path /data/rkalendar -prune -o -name '*.pod5' -mmin -15 -print -quit 2>/dev/null)" ]
}
if sequencer_busy; then echo "Sequencing run detected; not starting Earl Grey."; exit 1; fi

docker image inspect "$IMG" >/dev/null 2>&1 || { echo "Build $IMG first (scripts/docker/earlgrey)"; exit 1; }
if [ "${RESUME:-0}" = 1 ]; then
  echo "RESUME=1: keeping $OUT, completed Earl Grey stages will be skipped (validation only)"
  mkdir -p "$BASE/$OUT" "$BASE/tmp/earlgrey_$GENOME"
else
  rm -rf "$BASE/$OUT" "$BASE/tmp/earlgrey_$GENOME"; mkdir -p "$BASE/$OUT" "$BASE/tmp/earlgrey_$GENOME"
fi
L1=$(cut -d' ' -f1 /proc/loadavg); S=$(date +%s); SI=$(date -Iseconds)
echo "=== Earl Grey on $GENOME started $(date) on CPUs $CPUS ==="

docker run --rm --user "$(id -u):$(id -g)" \
  --cpuset-cpus=$CPUS --cpuset-mems=$MEMS --memory=$MEM --memory-swap=$MEM \
  -v "$BASE":/data -v "$BASE/bin/time":/usr/bin/time:ro \
  -v "$LIBS":/usr/local/share/RepeatMasker/Libraries \
  -v "$BASE/dfam/4.0":/usr/local/share/RepeatMasker/Libraries/famdb:ro \
  -v "$FCONF":/usr/local/share/famdb-3.0.0/famdb.conf:ro \
  -v "$BASE/tmp/earlgrey_$GENOME":/tmp -e TMPDIR=/tmp -e HOME=/tmp \
  -w /data/$OUT "$IMG" \
  /usr/bin/time -v -o /data/$OUT/time.log \
  bash -c "export PATH=/usr/local/bin:/usr/local/sbin:/opt/gnu/bin:\$PATH; earlGrey -g /data/$FASTA_REL -s $GENOME -o /data/$OUT -t 16 -B 48 -q yes" \
  >> "$BASE/$OUT/earlgrey.log" 2>&1
CODE=$?

E=$(date +%s); EI=$(date -Iseconds); L2=$(cut -d' ' -f1 /proc/loadavg)
[ "${RESUME:-0}" = 1 ] && TAGR="-resumed" || TAGR=""
echo "prom,EarlGrey$TAGR,$GENOME,$SI,$EI,$((E-S)),$CODE,$IMG,$L1,$L2" >> "$LOG"
BED=$(ls $BASE/$OUT/*_EarlGrey/*_summaryFiles/*filteredRepeats.bed 2>/dev/null | head -1)
N=$( [ -n "$BED" ] && wc -l < "$BED" || echo 0 )
if [ $CODE -eq 0 ] && [ "$N" -gt 0 ]; then
  touch "$BASE/$OUT/DONE"; echo "=== Earl Grey on $GENOME OK in $(( (E-S)/60 )) min; $N repeats in $(basename $BED) ==="
else
  echo "!! Earl Grey on $GENOME FAILED (exit $CODE, $N repeats); see $BASE/$OUT/earlgrey.log"; exit 1
fi
