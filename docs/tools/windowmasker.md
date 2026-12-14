# WindowMasker

**Category:** k-mer masking · **Script:** `scripts/02_kmer_windowmasker.sh`
**What it does:** Counts k-mers genome-wide, then masks windows rich in over-represented k-mers. No classes.
**Reference:** Morgulis A, et al. *Bioinformatics* 2006 (WindowMasker). *Check reference details.*

## Version

| Item | Value |
|---|---|
| Version | BLAST+ 2.17.0 |
| Image | `IMG_BLAST` (same image as dustmasker) |

## Command

```bash
windowmasker -mk_counts -in <genome.fa> -infmt fasta -out <genome>.wm.counts
windowmasker -ustat <genome>.wm.counts -in <genome.fa> -infmt fasta -outfmt interval -out <genome>.wm.intervals
```

| Setting | Value | Default? | Reason |
|---|---|---|---|
| all | defaults | yes | two steps in one container, each timed |

Allocation: the standard slot (16 physical cores on one NUMA node, 56 GB, no swap); timing inside the container.

## Output used for scoring

- `<genome>.wm.intervals` (format as dustmasker)
- Coordinates: 0-based, end included (→ BED end+1)
- Converted to BED by `tools/to_bed.py`

## Runs

| Machine | Genome | Result | Wall time, peak memory |
|---|---|---|---|
| prom | CHM13 | OK | 46 min (counts + mask), 1.7 GB |
| | | | |

## Notes

- Runtime = `time_counts.log` + `time_mask.log` (no `time.log`).
