# Earl Grey

De novo TE annotation pipeline: builds a TE library with RepeatModeler2, curates and extends the consensus sequences ("BLAST, Extract, Extend" with TEstrainer), then annotates the genome with RepeatMasker using that library and filters the result.

**Reference:** Baril T, Galbraith J, Hayward A. Earl Grey: a fully automated user-friendly transposable element annotation and analysis pipeline. *Mol Biol Evol* 2024. [10.1093/molbev/msae068](https://doi.org/10.1093/molbev/msae068)
**Category:** TE pipeline (de novo) · **Tier:** 1 (286 citations, ~95/year; standard in recent TE-pipeline comparisons)

## Version

| Item | Value |
|---|---|
| Earl Grey | 7.4.1 |
| Image | `quay.io/biocontainers/earlgrey:7.4.1--hc52dbad_0` |
| Digest | `sha256:06bc5df55c8c6e3e84155c4903e6b70c97fb1a02afb15da693b9eb43796f1192` |
| RepeatModeler (inside) | 2.0.9 (same as the standalone RepeatModeler2 run) |
| RepeatMasker (inside) | 4.2.4 (standalone RepeatMasker reference run used 4.2.6) |
| Dfam | 4.0 curated FamDB, our copy (`dfam/4.0/`), mounted read-only; same files as the RepeatMasker reference run |
| Run script | `scripts/08_te_earlgrey.sh` |

## Prerequisites

- **Dfam 4.0 must be configured in RepeatMasker, even in de novo mode.** Earl Grey 7.4.1 checks this at start-up and refuses to run otherwise. The bioconda image ships no Dfam (`Libraries/` holds only `RepeatAnnotationData.pm`).
  - First attempt (30 Nov 2026, 14:09) failed in seconds with exit 1. Earl Grey asked for Dfam 4.0 partitions in `/usr/local/share/RepeatMasker/Libraries/`, then could not write its marker file `.earlgrey.config.complete` there ("Permission denied", because containers run as our user, not root).
  - Fix: the script prepares `tools/earlgrey_rm_libraries/` once, containing the image's `RepeatAnnotationData.pm`, an empty `.earlgrey.config.complete` marker and an empty `famdb/` mount point. It mounts that folder at `/usr/local/share/RepeatMasker/Libraries`, and our `dfam/4.0/` read-only at `.../Libraries/famdb`.
- GNU time binary at `bin/time` (mounted into the container).

## Run

Allocation: slot D, CPUs 16–31 (NUMA node 0), 56 GB memory, no swap, 16 threads. Timing measured inside the container (`time.log`).

```bash
earlGrey -g <genome.fa> -s <name> -o <outdir> -t 16 -B 48 -q yes
```

| Option | Value | Default? | Reason |
|---|---|---|---|
| `-r` (RepeatMasker search term for initial Dfam mask) | not set | default | de novo mode, comparable to RepeatModeler2 and EDTA |
| `-B` (TEstrainer memory budget, GiB) | **48** | **no** (default 64) | default exceeds the 56 GB container limit; resource setting only, not an algorithm change |
| `-q` (suppress progress bar) | yes | no | cosmetic: keeps the log readable |
| `-i` iterations | 10 | default | |
| `-f` flank bp | 1000 | default | |
| `-c` cluster library | no | default | |
| `-m` remove <100 bp annotations | no | default | |
| `-d` soft-masked genome | no | default | |
| `-n` / `-a` max / min sequences per consensus | 20 / 3 | default | |
| `-A` TEstrainer alignment mode | localpair | default | |
| `-e` HELIANO (Helitrons) | no | default | |

Order: chr21 check first; CHM13 starts automatically only if chr21 passes:
```bash
tmux new -d -s earlgrey "cd $PWD; bash scripts/08_te_earlgrey.sh chr21 genomes/chm13_chroms/chr21.fa && bash scripts/08_te_earlgrey.sh chm13 genomes/chm13/chm13v2.0.fa; exec bash"
```

## Outputs

`runs/earlgrey/<genome>/<genome>_EarlGrey/`, with the final results in `<genome>_summaryFiles/`:
- `<genome>.filteredRepeats.bed`: main output used for scoring (checked non-empty for DONE)
- `<genome>.filteredRepeats.gff`, the TE library, summary tables and plots

Coordinate convention: to confirm on chr21 output (BED expected 0-based, end exclusive).

## Checks

- Run is marked `DONE` only if Earl Grey exits 0 **and** the filtered repeats BED is non-empty.
- chr21 run is a validation run, not a benchmark result (logged as genome `chr21`).

## Run log

| Date | Genome | Result | Wall time | Peak memory | Notes |
|---|---|---|---|---|---|
| 2026-11-30 14:09 | chr21 | failed, exit 1 | seconds | — | Dfam not configured; fixed as above |
| 2026-11-30 14:16 | chr21 | running | | | passed configuration check; RepeatModeler round 1 started |
| | CHM13 | queued | | | starts automatically if chr21 passes |

## Notes

- Expected CHM13 runtime: about 3–5 days (internal RepeatModeler2 alone took 33.2 h in our standalone run; then TEstrainer curation and whole-genome RepeatMasker annotation).
- Earl Grey's internal RepeatModeler2 is a separate run from our standalone RepeatModeler2; libraries will differ because RepeatModeler samples the genome at random.
- EDTA, the comparable TE pipeline, did not complete on CHM13 within the same 56 GB allocation (SINE step); watch Earl Grey's peak memory on chr21 before trusting the CHM13 run.
