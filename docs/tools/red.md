# Red

**Category:** k-mer masking (machine learning) · **Script:** `scripts/05_tandem_trf_red_mreps_ultra_misa.sh`
**What it does:** Repeat detector trained on each genome itself (k-mer scores + hidden Markov model); no library.
**Reference:** Girgis HZ. *BMC Bioinformatics* 2015;16:227.

## Version

| Item | Value |
|---|---|
| Version | Red 2.0 (2018.09.10) |
| Image | `IMG_RED` = `quay.io/biocontainers/red@sha256:03c4bb17…dfa2` |

## Command

```bash
Red -gnm gnm -rpt rpt -frm 2 -cor 16      # gnm/ holds only a link to the genome
```

| Setting | Value | Default? | Reason |
|---|---|---|---|
| -frm 2 | chrom start end output | no | coordinates |
| -cor | 16 | no | resource setting |

Allocation: the standard slot (16 physical cores on one NUMA node, 56 GB, no swap); timing inside the container.

## Output used for scoring

- `rpt/<fasta name>.bed`
- Coordinates: chrom/start/end; treated as BED (0-based): confirm on the test genome
- Converted to BED by `tools/to_bed.py`

## Runs

| Machine | Genome | Result | Wall time, peak memory |
|---|---|---|---|
| prom | CHM13 | OK | 38 min, 10.2 GB |
| | | | |

## Notes

- Red reads every `.fa` file in the folder it is given: the script gives it a folder with only this genome (on CHM13 the genome folder held only the genome).
