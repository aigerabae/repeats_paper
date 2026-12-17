# RepeatMasker (Dfam reference; RepeatModeler2 library)

**Category:** Library-based · **Script:** `scripts/03_library_repeatmasker_dfam.sh, 03b_library_repeatmasker_rmod2lib.sh`
**What it does:** Places known repeat families on the genome by alignment. Two runs: with Dfam 4.0 curated families (`-species`), and with the RepeatModeler2 de novo library (`-lib`), which is how RepeatModeler2 is scored on coordinates.
**Reference:** Smit AFA, Hubley R, Green P. RepeatMasker Open-4.0, http://www.repeatmasker.org (no journal article); Dfam: Storer J, et al. *Mob DNA* 2021.

## Version

| Item | Value |
|---|---|
| Version | RepeatMasker 4.2.6 (Dfam TE Tools image); Dfam 4.0 curated FamDB |
| Image | `IMG_TETOOLS` = `dfam/tetools@sha256:7fe6afce…51189` |

## Command

```bash
RepeatMasker -species <rm_species> -engine rmblast -pa 4 -xsmall -gff -dir <out>/<chr> <chr>.fa      # 03
RepeatMasker -lib <genome>-families.fa -engine rmblast -pa 4 -xsmall -gff -dir <out>/<chr> <chr>.fa  # 03b
```

| Setting | Value | Default? | Reason |
|---|---|---|---|
| -species | from config/genomes.tsv (human for CHM13) | per genome | species setting |
| -engine rmblast | rmblast | yes |  |
| -pa 4 | 4 parallel jobs (each rmblast uses 4 threads = 16 cores) | no | resource setting |
| -xsmall | soft-masked output FASTA | no | output form only |
| -gff | GFF output as well | no | output form only |
| one chromosome per container |  | no | resumable; one time.log per chromosome |

Allocation: the standard slot (16 physical cores on one NUMA node, 56 GB, no swap); timing inside the container.

## Output used for scoring

- `<chr>/<chr>.fa.out` per chromosome (also `.gff`, `.tbl`, `.masked`)
- Coordinates: `.out`: 1-based, end included; class/family in column 11
- Converted to BED by `tools/to_bed.py`

## Runs

| Machine | Genome | Result | Wall time, peak memory |
|---|---|---|---|
| prom | arabidopsis_Chr3 (validation) | OK | Dfam uncurated: 2 min 13 s, 503/503 Arabidopsis families. RM2 library: 1 min 55 s |
| prom | CHM13 | OK | Dfam: 12 h 20 min (sum of 24 chromosomes), 9.3 GB. RM2 library: 12 h 26 min, 3.9 GB |
| | | | |

## Notes

- On CHM13 the Dfam run is a **reference outside the ranking**: the TE truth set was made with RepeatMasker.
- Dfam partitions: `docs/genomes/chm13.md` §3. For another taxon add the partition that holds it.
- The Dfam image used to be pulled as `dfam/tetools:latest`; it is now pinned by digest.
- **Mount path (fixed 2026-12-17).** This image reads FamDB from `/opt/FamDB-Dfam-4.0/Libraries/famdb`
  (`Data Dir` at the top of `repeatmasker.log`). Until 2026-12-17 the scripts mounted `dfam/` on
  `/opt/RepeatMasker/Libraries/famdb`, which RepeatMasker ignores. Curated runs (CHM13, chr21) were not affected:
  the image's own folder holds the same Dfam 4.0 root and curated consensus files (identical sizes), and the CHM13
  logs show 1387/1387 + 52/52 human families. The first Arabidopsis Chr3 run was affected: `0/503 lineage-specific
  families`, only simple repeats found. It was moved to `runs_superseded/` and its run-log row relabelled
  `…-SUPERSEDED-famdb-not-mounted`. `rm_loop` now stops if the log says FamDB partitions are missing.
- Uncurated Dfam for genomes with no curated families (`rm_dfam` column in `config/genomes.tsv`; Arabidopsis:
  `docs/genomes/arabidopsis.md`). The run-log label is then `RepeatMasker-Dfam4.0-uncurated`.
