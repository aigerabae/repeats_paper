# HelitronScanner

**Category:** Structural Helitron · **Script:** `scripts/09_structural_helitron_tir.sh`
**What it does:** Finds Helitron ends with local combinational variables trained on known Helitrons; pairs heads and tails.
**Reference:** Xiong W, et al. *PNAS* 2014;111:10263–10268.

## Version

| Item | Value |
|---|---|
| Version | 1.1 (in the EDTA 2.3.0 image) |
| Image | `IMG_EDTA` |

## Command

```bash
java -Xmx48g -jar HelitronScanner.jar scanHead|scanTail -lcv_filepath TrainingSet/head.lcvs|tail.lcvs -genome <g>.fa -buffer_size 0 -threads_LCV 16 -output …
pairends …; draw … --pure      (then the same with --rc for the other strand)
```

| Setting | Value | Default? | Reason |
|---|---|---|---|
| thresholds, training set | defaults, bundled | yes |  |
| -buffer_size 0 | whole chromosomes unsplit | as in the manual's example |  |
| -threads_LCV 16, -Xmx48g |  | no | resource settings |

Allocation: the standard slot (16 physical cores on one NUMA node, 56 GB, no swap); timing inside the container.

## Output used for scoring

- `<g>.draw.hel.fa` and `<g>.rc.draw.hel.fa`: coordinates in the FASTA headers
- Coordinates: headers `chr_#SUB_start-end`, 1-based inclusive; reverse strand written end-start
- Converted to BED by `tools/to_bed.py`

## Runs

| Machine | Genome | Result | Wall time, peak memory |
|---|---|---|---|
| prom | CHM13 | OK | 19 h 50 min, 12.6 GB; 5,303 candidates |
| | | | |

## Notes

- Human Helitrons are ancient and rare: many candidates are likely false positives (terminal-signal based).
