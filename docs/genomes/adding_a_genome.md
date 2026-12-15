# Adding a genome

Checklist for running the benchmark on a new genome. Copy `chm13.md` to `<name>.md` and fill it in as you go.

1. **Choose and record the source:** accession, version, download URL, date, md5 of the download
   (`docs/genomes/<name>.md`). Prefer chromosome-level, complete assemblies; note organelle sequences and
   unplaced contigs and decide whether they stay (write the decision down).
2. **Rename sequences if needed** (e.g. RefSeq accessions to chromosome names matching the truth set), before
   preparation. Keep names short (EDTA re-encodes IDs above ~13–16 characters).
3. **Prepare:** `bash tools/prepare_genome.sh <name> <download.fa.gz>` (uppercase, `.fai`, md5, one file per
   sequence). Check the printed sequence count and total length against the assembly report.
4. **Validation chromosome:** prepare one real chromosome as `<name>_chrN` the same way (TE tools need real
   TEs; the 2 Mb `test` genome is only a setup check).
5. **Species settings** in `config/genomes.tsv`: RepeatMasker species (a taxon Dfam knows), EDTA `--species`
   (others / Rice / Maize), HiTE `--plant` (1 for plants), TIR-Learner `-s` (others / rice / maize).
6. **Dfam:** make sure the Dfam 4.0 partition holding this taxon is in `DFAM_DIR` (Dfam `README.txt`).
7. **Truth set** (if any): download, record md5 and version, and write the category rules in `<name>.md`
   before looking at any tool's output.
8. **Dry run:** `DRY_RUN=1 bash scripts/<nn>_….sh <name>` for each script; read the docker commands.
9. **Run** in the order of README.md "Running a genome"; check `tools/status.sh` daily; HiTE with its watchdog.
10. **After the runs:** `tools/check_oom.sh <start date>`, `python3 tools/check_completeness.py <name> --tsv
    results/<name>/completeness.tsv`, then `python3 tools/to_bed.py <name>`. Add a row per tool to the run
    tables in `docs/tools/*.md` and commit `runs/run_log_<machine>.csv` lines for this genome under `results/`.
