#!/usr/bin/env bash
# HiTE 3.3.3 (developer's image kanghu/hite; no Bioconda image). Defaults except:
#   --thread 16        resource setting (default = every CPU of the machine)
#   --plant <0|1>      from config/genomes.tsv (default 1 = plant)
#   --annotate 1       whole-genome annotation with HiTE's library (default 0); needed for coordinates
# HiTE HANGS: on CHM13 its step 3.1 (coarse_boundary.py worker pool) deadlocked 4 times (all workers at
# 0 CPU time). Run it under tools/hite_watchdog.sh, which stops a hung container and resumes (RESUME=1).
# RESUME=1 keeps the output folder and adds --recover 1 (finished chunks are re-checked, ~1 h per chunk);
# the run log then has one line per segment ("HiTE", "HiTE-resumed"): add them up (PROTOCOL.md "Restarts").
#
# Usage: [SLOT=..] [DRY_RUN=1] [RESUME=1] bash scripts/11_te_hite.sh <genome>
source "$(dirname "$0")/lib/common.sh"
load_genome "${1:-}"
O=runs/hite/$GENOME
already_done $O && exit 0
choose_slot; preflight
if [ "${RESUME:-0}" = 1 ]; then
  echo "RESUME=1: keeping $O; HiTE skips completed steps (--recover 1)"
  REC="--recover 1"; LABEL=HiTE-resumed
  if [ "$DRY_RUN" != 1 ]; then
    mkdir -p "$BASE/$O/out" "$BASE/tmp/hite_$GENOME"
    [ -f "$BASE/$O/time.log" ] && mv "$BASE/$O/time.log" "$BASE/$O/time.segment$(( $(ls $BASE/$O/time.segment*.log 2>/dev/null | wc -l) + 1 )).log"
  fi
else
  fresh_dir $O hite_$GENOME; [ "$DRY_RUN" = 1 ] || mkdir -p "$BASE/$O/out"; REC=""; LABEL=HiTE
fi
WORKDIR=/HiTE; APPEND=1; TOOL_LOG=$BASE/$O/hite.log
run_container hite "$LABEL" "$(resolve_image $IMG_HITE)" \
  "python main.py --genome $FASTA --out_dir /data/$O/out --work_dir /tmp --thread $THREADS --plant $HITE_PLANT --annotate 1 $REC"
finish "annotation lines" "$(lines $BASE/$O/out/HiTE.gff)"
