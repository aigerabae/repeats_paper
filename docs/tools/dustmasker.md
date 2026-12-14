# dustmasker

**Category:** Low complexity · **Script:** `scripts/01_lowcomplexity_dustmasker_tantan_longdust.sh`
**What it does:** Symmetric DUST: scores 3-mer composition in a sliding window and masks low-complexity DNA (poly-A, simple repeats). No classes.
**Reference:** Morgulis A, et al. *J Comput Biol* 2006;13:1028–1040. doi:10.1089/cmb.2006.13.1028

## Version

| Item | Value |
|---|---|
| Version | dustmasker 1.0.0 (BLAST+ 2.17.0) |
| Image | `IMG_BLAST` = `ncbi/blast@sha256:81f118d2…3fc57` |

## Command

```bash
dustmasker -in <genome.fa> -outfmt interval -out <genome>.dust.intervals
```

| Setting | Value | Default? | Reason |
|---|---|---|---|
| all | defaults | yes | single-threaded |

Allocation: the standard slot (16 physical cores on one NUMA node, 56 GB, no swap); timing inside the container.

## Output used for scoring

- `<genome>.dust.intervals`: `>seq` headers, then `start - end` per masked interval
- Coordinates: 0-based, end included (→ BED end+1)
- Converted to BED by `tools/to_bed.py`

## Runs

| Machine | Genome | Result | Wall time, peak memory |
|---|---|---|---|
| prom | CHM13 | OK | 9 min 16 s, 0.4 GB |
| | | | |

## Notes

- An earlier run on another machine (dell815, 25 Nov, 31 min 57 s, 383 MB) was a pilot; the benchmark value is the prom run.
- First pilot attempt failed with exit 126: GNU time outside the container could not start `docker`. Timing inside the container fixed it, and measures the tool, not the Docker client.
