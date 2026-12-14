# mreps

**Category:** Tandem repeats · **Script:** `scripts/05_tandem_trf_red_mreps_ultra_misa.sh`
**What it does:** Combinatorial search for maximal tandem repeats with a resolution (error) parameter.
**Reference:** Kolpakov R, Bana G, Kucherov G. *Nucleic Acids Res* 2003;31:3672–3678.

## Version

| Item | Value |
|---|---|
| Version | 2.6.01 |
| Image | `IMG_MREPS` = `quay.io/biocontainers/mreps@sha256:e4def782…e254` |

## Command

```bash
mreps -fasta <chr>.fa > <chr>.mreps      # one sequence at a time
```

| Setting | Value | Default? | Reason |
|---|---|---|---|
| all | defaults | yes |  |

Allocation: the standard slot (16 physical cores on one NUMA node, 56 GB, no swap); timing inside the container.

## Output used for scoring

- `<chr>.mreps` per sequence (text table)
- Coordinates: `from -> to`, 1-based inclusive
- Converted to BED by `tools/to_bed.py`

## Runs

| Machine | Genome | Result | Wall time, peak memory |
|---|---|---|---|
| prom | CHM13 | OK | 12 min, 2.8 GB |
| | | | |

