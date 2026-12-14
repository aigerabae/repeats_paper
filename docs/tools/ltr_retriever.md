# LTR_retriever

**Category:** Structural LTR · **Script:** `scripts/07_structural_ltr.sh`
**What it does:** Filters LTR candidates from LTRharvest and LTR_FINDER into high-confidence intact LTR retrotransposons.
**Reference:** Ou S, Jiang N. *Plant Physiol* 2018;176:1410–1422.

## Version

| Item | Value |
|---|---|
| Version | as in the EDTA 2.3.0 image; GenomeTools (gt) for LTRharvest |
| Image | `IMG_EDTA` |

## Command

```bash
gt suffixerator -db <g>.fa -indexname <g>.fa -tis -suf -lcp -des -ssp -sds -dna -parts 4
gt ltrharvest -index <g>.fa -minlenltr 100 -maxlenltr 7000 -mintsd 4 -maxtsd 6 -motif TGCA -motifmis 1 -similar 85 -vic 10 -seed 20 -seqids yes > <g>.fa.harvest.scn
LTR_retriever -genome <g>.fa -inharvest <g>.fa.harvest.scn -infinder <LTR_FINDER output> -threads 16 -noanno
```

| Setting | Value | Default? | Reason |
|---|---|---|---|
| LTRharvest options | as recommended in LTR_retriever's README | recommended | developer's recommendation, not LTRharvest defaults |
| -infinder | LTR_FINDER output (script 07 step 1) |  | results depend on LTR_FINDER: not independent |
| -noanno | no whole-genome annotation | no | intact elements only, comparable to LTR_FINDER |

Allocation: the standard slot (16 physical cores on one NUMA node, 56 GB, no swap); timing inside the container.

## Output used for scoring

- `<genome>.fa.mod.pass.list.gff3` (intact LTR-RTs)
- Coordinates: GFF3, 1-based
- Converted to BED by `tools/to_bed.py`

## Runs

| Machine | Genome | Result | Wall time, peak memory |
|---|---|---|---|
| prom | CHM13 | OK | 8 h 35 min including LTRharvest (7 h 31 min of it), 14.3 GB. Pipeline with LTR_FINDER: 17 h 33 min |
| | | | |

## Notes

- `time_ltrharvest.log` is part of `time.log`, not extra.
- Coverage looks low next to whole-genome annotators: it reports intact elements only.
