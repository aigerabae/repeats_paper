#!/usr/bin/env bash
# Earl Grey 7.4.1, defaults, de novo mode (no -r, so no initial Dfam mask). Same for every genome.
# Only deviation: TEstrainer memory budget -B 48 (default 64 GiB is above the 56 GB container limit).
# Image: earlgrey-gnu:7.4.1 = the unchanged BioContainers image + GNU tools in /opt/gnu (docker/earlgrey):
#   TEstrainer expects GNU ps/grep and failed with BusyBox (docs/lessons.md).
# Earl Grey refuses to start unless RepeatMasker is configured with Dfam 4.0, even in de novo mode; the image
# ships none. We mount our Dfam (read-only), a Libraries folder with Earl Grey's "configuration complete"
# marker, and a famdb.conf that tells FamDB where Dfam is (RepeatClassifier failed without it).
# RESUME=1 keeps the output folder so Earl Grey skips finished stages: validation runs only, never timed runs.
#
# Usage: [SLOT=..] [DRY_RUN=1] [RESUME=1] bash scripts/08_te_earlgrey.sh <genome>
source "$(dirname "$0")/lib/common.sh"
load_genome "${1:-}"
O=runs/earlgrey/$GENOME
already_done $O && exit 0
choose_slot; preflight
IMG=$(resolve_image $IMG_EARLGREY)
LIBS=$BASE/tools/earlgrey_rm_libraries
FCONF=$BASE/tools/earlgrey_famdb.conf
if [ "$DRY_RUN" != 1 ]; then
  ls "$DFAM_DIR"/*.0.h5 >/dev/null 2>&1 || die "No Dfam FamDB in $DFAM_DIR"
  if [ ! -f "$LIBS/.earlgrey.config.complete" ]; then
    mkdir -p "$LIBS/famdb"
    docker run --rm "$IMG" cat /usr/local/share/RepeatMasker/Libraries/RepeatAnnotationData.pm > "$LIBS/RepeatAnnotationData.pm"
    touch "$LIBS/.earlgrey.config.complete"
  fi
  [ -f "$FCONF" ] || printf "[famdb]\nFAMDB_DATA_DIR = /usr/local/share/RepeatMasker/Libraries/famdb\n" > "$FCONF"
fi
if [ "${RESUME:-0}" = 1 ]; then echo "RESUME=1: keeping $O (validation only)"; LABEL=EarlGrey-resumed
else fresh_dir $O earlgrey_$GENOME; LABEL=EarlGrey; fi
EXTRA_ARGS=(-v "$LIBS":/usr/local/share/RepeatMasker/Libraries
            -v "$DFAM_DIR":/usr/local/share/RepeatMasker/Libraries/famdb:ro
            -v "$FCONF":/usr/local/share/famdb-3.0.0/famdb.conf:ro)
APPEND=1
run_container earlgrey "$LABEL" "$IMG" \
  "export PATH=/usr/local/bin:/usr/local/sbin:/opt/gnu/bin:\$PATH; earlGrey -g $FASTA -s $GENOME -o /data/$O -t $THREADS -B 48 -q yes"
finish "repeats in filteredRepeats.bed" "$(lines $BASE/$O/${GENOME}_EarlGrey/${GENOME}_summaryFiles/$GENOME.filteredRepeats.bed)"
