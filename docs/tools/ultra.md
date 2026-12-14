# ULTRA

**Category:** Tandem repeats · **Script:** `scripts/05_tandem_trf_red_mreps_ultra_misa.sh`
**What it does:** Hidden Markov model for tandem repeats, sensitive to degenerate repeats.
**Reference:** Olson D, Wheeler T. *Bioinformatics* 2024 (ULTRA). *Check reference details.*

## Version

| Item | Value |
|---|---|
| Version | 1.2.1 |
| Image | `IMG_ULTRA` = `quay.io/biocontainers/ultra@sha256:38a0a82e…83f2` |

## Command

```bash
ultra -t 16 --bed -o <genome>.ultra.bed <genome.fa>
```

| Setting | Value | Default? | Reason |
|---|---|---|---|
| model | default (max period 100) | yes |  |
| --bed | BED output | no | coordinates |
| -t | 16 | no | resource setting |

Allocation: the standard slot (16 physical cores on one NUMA node, 56 GB, no swap); timing inside the container.

## Output used for scoring

- `<genome>.ultra.bed`
- Coordinates: BED
- Converted to BED by `tools/to_bed.py`

## Runs

| Machine | Genome | Result | Wall time, peak memory |
|---|---|---|---|
| prom | CHM13 | OK | 1 h 52 min, 13.6 GB |
| | | | |

