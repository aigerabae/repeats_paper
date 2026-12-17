# scripts/lib/repeatmasker_loop.sh: RepeatMasker one sequence at a time (sourced by 03 and 03b).
# One container per chromosome, each timed (runs/<folder>/<genome>/<chr>/time.log) and logged as
# "<genome>:<chr>"; the tool's runtime is the sum. Resumable: chromosomes with a .out are skipped.
# Smallest chromosomes first. Same image, engine and options in both runs; only the library differs.
rm_loop() {   # rm_loop <folder> <run-log label> "<library option: -species X | -lib /data/...>"
  local folder=$1 label=$2 libopt=$3 C N=0 IMG
  local top=runs/$folder/$GENOME
  already_done $top && return 0
  require_chroms; choose_slot; preflight
  IMG=$(resolve_image "$IMG_TETOOLS")
  for C in $(sort -k2,2n "$BASE/$FASTA_REL.fai" | cut -f1); do
    if [ -s "$BASE/$top/$C/$C.fa.out" ]; then echo "$C already done, skipping"; N=$((N + 1)); continue; fi
    if sequencer_busy; then die "Sequencing run detected; stopping before $C."; fi
    [ "$DRY_RUN" = 1 ] || { rm -rf "${BASE:?}/$top/$C"; mkdir -p "$BASE/$top/$C"; }
    OUT_REL=$top/$C; TOOL_LOG=$BASE/$top/$C/repeatmasker.log; LOG_GENOME="$GENOME:$C"
    # The Dfam TE Tools image reads FamDB from /opt/FamDB-Dfam-4.0/Libraries/famdb (see "Data Dir" at the top of
    # repeatmasker.log); a mount on /opt/RepeatMasker/Libraries/famdb is ignored. Before 2026-12-17 the mount went
    # there, so curated runs used the image's own copy (same Dfam 4.0 root + curated consensus files).
    EXTRA_ARGS=(-v "${RM_FAMDB:-$DFAM_DIR}":/opt/FamDB-Dfam-4.0/Libraries/famdb)
    run_container "$folder" "$label" "$IMG" \
      "RepeatMasker $libopt -engine rmblast -pa 4 -xsmall -gff -dir /data/$top/$C /data/$CHROMS_REL/$C.fa"
    if [ "$DRY_RUN" != 1 ]; then
      [ "$RUN_CODE" -eq 0 ] || die "$C failed (exit $RUN_CODE); see $top/$C/repeatmasker.log. Rerun to resume."
      [ "$RUN_OOM" = 0 ] || [ "$RUN_OOM" = unknown ] || die "$C: memory kills in the kernel log; see $top/$C/OOM_KILLS"
      [ -s "$BASE/$top/$C/$C.fa.out" ] || die "$C: no $C.fa.out written"
      ! grep -q "not present on this system" "$BASE/$top/$C/repeatmasker.log" || die "$C: FamDB partitions missing (see $top/$C/repeatmasker.log); library incomplete"
    fi
    N=$((N + 1)); unset OUT_REL
  done
  if [ "$DRY_RUN" != 1 ] && [ "$N" -eq "$NSEQ" ]; then
    echo "done $(date -Iseconds): $N/$NSEQ sequences with .out" > "$BASE/$top/DONE"; echo "=== all $N sequences done ==="
  fi
}
