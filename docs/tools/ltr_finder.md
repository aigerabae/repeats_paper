# LTR_FINDER

**Category:** Structural LTR · **Script:** `scripts/07_structural_ltr.sh`
**What it does:** Finds full-length LTR retrotransposons from structural signals (LTR pairs, TSDs, motifs).
**Reference:** Xu Z, Wang H. *Nucleic Acids Res* 2007 (LTR_FINDER); Ou S, Jiang N. *Mob DNA* 2019 (LTR_FINDER_parallel).

## Version

| Item | Value |
|---|---|
| Version | LTR_FINDER 1.07 via LTR_FINDER_parallel (in the EDTA 2.3.0 image) |
| Image | `IMG_EDTA` |

## Command

```bash
LTR_FINDER_parallel -seq <genome>.fa -threads 16 -harvest_out -size 1000000 -time 300
```

| Setting | Value | Default? | Reason |
|---|---|---|---|
| -harvest_out | LTRharvest-like output | no | input format for LTR_retriever |
| -size 1000000 -time 300 | wrapper defaults | yes |  |
| -threads | 16 | no | resource setting |

Allocation: the standard slot (16 physical cores on one NUMA node, 56 GB, no swap); timing inside the container.

## Output used for scoring

- `<genome>.fa.finder.combine.scn` (+ `.gff3`)
- Coordinates: GFF3 (`combine.gff3`), 1-based
- Converted to BED by `tools/to_bed.py`

## Runs

| Machine | Genome | Result | Wall time, peak memory |
|---|---|---|---|
| prom | CHM13 | OK | 8 h 58 min, 1.6 GB |
| | | | |

