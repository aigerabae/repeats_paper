# TIR-Learner

**Category:** Structural TIR · **Script:** `scripts/09_structural_helitron_tir.sh`
**What it does:** Finds TIR transposons with homology, de novo structure search and a CNN classifier.
**Reference:** Su W, Gu X, Peterson T. *Mol Plant* 2019 (TIR-Learner).

## Version

| Item | Value |
|---|---|
| Version | as packaged in EDTA 2.3.0 |
| Image | `IMG_EDTA` |

## Command

```bash
TIR-Learner -g <g>.fa -s <tir_species> -p 16 -o <out>/out
```

| Setting | Value | Default? | Reason |
|---|---|---|---|
| -s | from config/genomes.tsv (others for human) | per genome | rice/maize add homology to those libraries |
| -p | 16 | no | resource setting |

Allocation: the standard slot (16 physical cores on one NUMA node, 56 GB, no swap); timing inside the container.

## Output used for scoring

- `out/TIR-Learner-Result/TIR-Learner_FinalAnn.gff3` (primary); `_filter.gff3` (sensitivity check)
- Coordinates: GFF3, 1-based
- Converted to BED by `tools/to_bed.py`

## Runs

| Machine | Genome | Result | Wall time, peak memory |
|---|---|---|---|
| prom | CHM13 | OK | 25 min, 4.7 GB (21,037 lines; filtered 19,510) |
| | | | |

