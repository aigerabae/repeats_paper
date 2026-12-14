# TRF

**Category:** Tandem repeats · **Script:** `scripts/05_tandem_trf_red_mreps_ultra_misa.sh`
**What it does:** Tandem Repeats Finder: probabilistic detection of tandem repeats of any period up to the maximum.
**Reference:** Benson G. *Nucleic Acids Res* 1999;27:573–580.

## Version

| Item | Value |
|---|---|
| Version | 4.09.1 |
| Image | `IMG_TRF` = `quay.io/biocontainers/trf@sha256:26682e07…cbdd` (4.09.1--h7b50bb2_7) |

## Command

```bash
trf <genome.fa> 2 7 7 80 10 50 2000 -h -ngs -l 30 > <genome>.trf.ngs
```

| Setting | Value | Default? | Reason |
|---|---|---|---|
| 2 7 7 80 10 50 | match, mismatch, indel, PM, PI, minscore | common | UCSC simpleRepeat track parameters |
| 2000 | max period | no (TRF's usual 500) | as UCSC; T2T satellites have long units |
| -l 30 | arrays up to 30 Mb | no | T2T satellite arrays exceed the default |
| -h -ngs | no HTML; one-line output | no | output form |

Allocation: the standard slot (16 physical cores on one NUMA node, 56 GB, no swap); timing inside the container.

## Output used for scoring

- `<genome>.trf.ngs`: `@seq` lines, then one repeat per line
- Coordinates: 1-based, end included
- Converted to BED by `tools/to_bed.py`

## Runs

| Machine | Genome | Result | Wall time, peak memory |
|---|---|---|---|
| prom | CHM13 | OK | 34 h 14 min, 18.7 GB (single-threaded) |
| | | | |

