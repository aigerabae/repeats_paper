# Earl Grey

De novo TE annotation pipeline: builds a TE library with RepeatModeler2, curates and extends the consensus sequences ("BLAST, Extract, Extend" with TEstrainer), then annotates the genome with RepeatMasker using that library and filters the result.

**Reference:** Baril T, Galbraith J, Hayward A. Earl Grey: a fully automated user-friendly transposable element annotation and analysis pipeline. *Mol Biol Evol* 2024. [10.1093/molbev/msae068](https://doi.org/10.1093/molbev/msae068)
**Category:** TE pipeline (de novo) · **Tier:** 1 (286 citations, ~95/year; standard in recent TE-pipeline comparisons)

## Version

| Item | Value |
|---|---|
| Earl Grey | 7.4.1 |
| Image | `earlgrey-gnu:7.4.1`, built from `docker/earlgrey`: the unchanged BioContainers image `quay.io/biocontainers/earlgrey:7.4.1--hc52dbad_0` (digest `sha256:06bc5df55c8c6e3e84155c4903e6b70c97fb1a02afb15da693b9eb43796f1192`) + GNU grep, sed, gawk, coreutils, findutils, procps-ng in `/opt/gnu` |
| Image ID on prom | `sha256:e5b462ce4a2c…` (built 2026-12-01 11:42 UTC) |
| RepeatModeler (inside) | 2.0.9 (same as the standalone RepeatModeler2 run) |
| RepeatMasker (inside) | 4.2.4 (standalone RepeatMasker reference run used 4.2.6) |
| Dfam | 4.0 curated FamDB, our copy (`dfam/4.0/`), mounted read-only; same files as the RepeatMasker reference run |
| Run script | `scripts/08_te_earlgrey.sh <genome>` |

## Prerequisites

- **Dfam 4.0 must be configured in RepeatMasker, even in de novo mode.** Earl Grey 7.4.1 checks this at start-up and refuses to run otherwise. The bioconda image ships no Dfam (`Libraries/` holds only `RepeatAnnotationData.pm`).
  - First attempt (30 Nov 2026, 14:09) failed in seconds with exit 1. Earl Grey asked for Dfam 4.0 partitions in `/usr/local/share/RepeatMasker/Libraries/`, then could not write its marker file `.earlgrey.config.complete` there ("Permission denied", because containers run as our user, not root).
  - Fix: the script prepares `tools/earlgrey_rm_libraries/` once, containing the image's `RepeatAnnotationData.pm`, an empty `.earlgrey.config.complete` marker and an empty `famdb/` mount point. It mounts that folder at `/usr/local/share/RepeatMasker/Libraries`, and our `dfam/4.0/` read-only at `.../Libraries/famdb`.
- GNU time binary at `bin/time` (mounted into the container).

## Why our own image

The BioContainers image is BusyBox-based; Earl Grey's TEstrainer expects GNU tools and failed twice on chr21 (BusyBox `ps` prints RSS as "28m", which crashes `memory_guard.py`; a `grep` option BusyBox lacks). A first workaround (a `ps` wrapper mounted into the container, in the `chm13-run` commit) was replaced by adding the GNU tools. The chr21 validation runs used the BioContainers image (and the wrapper); the CHM13 run used `earlgrey-gnu:7.4.1`.

## Run

Allocation: the standard slot (16 physical cores on one NUMA node; slot D on prom), 56 GB memory, no swap, 16 threads. Timing measured inside the container (`time.log`).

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

Order: chr21 check first; the genome only if chr21 passes:
```bash
tmux new -d -s earlgrey "cd $PWD; bash scripts/08_te_earlgrey.sh chr21 && bash scripts/08_te_earlgrey.sh chm13; exec bash"
```

## Outputs

`runs/earlgrey/<genome>/<genome>_EarlGrey/`, with the final results in `<genome>_summaryFiles/`:
- `<genome>.filteredRepeats.bed`: main output used for scoring (checked non-empty for DONE)
- `<genome>.filteredRepeats.gff`, the TE library, summary tables and plots

Coordinate convention: BED, taken as 0-based, end exclusive (*confirm against the RepeatMasker `.out` inside the Earl Grey folder for a few elements*). The same file also exists, identical, in `<genome>_mergedRepeats/looseMerge/`: score it once.

## Checks

- Run is marked `DONE` only if Earl Grey exits 0 **and** the filtered repeats BED is non-empty.
- chr21 run is a validation run, not a benchmark result (logged as genome `chr21`).

## Run log

| Date | Genome | Result | Wall time | Peak memory | Notes |
|---|---|---|---|---|---|
| 2026-11-30 14:09 | chr21 | failed, exit 1 | seconds | — | Dfam not configured; fixed as above |
| 2026-11-30 14:16 | chr21 | failed | | | TEstrainer with BusyBox tools (see above); FamDB config fixed |
| 2026-12-01 16:45 | chr21 | OK (resumed, `RESUME=1`) | 1,111 min (this segment) | | validation only; 60,073 repeats |
| 2026-12-02 11:18 | CHM13 | **OK**, exit 0, one segment | **99 h 10 min** | **21.7 GB** | `earlgrey-gnu:7.4.1`; 5,376,986 repeats in filteredRepeats.bed |

## Notes

- Expected CHM13 runtime: about 3–5 days (internal RepeatModeler2 alone took 33.2 h in our standalone run; then TEstrainer curation and whole-genome RepeatMasker annotation).
- Earl Grey's internal RepeatModeler2 is a separate run from our standalone RepeatModeler2; libraries will differ because RepeatModeler samples the genome at random.
- EDTA, the comparable TE pipeline, did not complete on CHM13 within the same 56 GB allocation (SINE step); Earl Grey peaked at 21.7 GB.
