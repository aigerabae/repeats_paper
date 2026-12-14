# longdust

**Category:** Low complexity · **Script:** `scripts/01_lowcomplexity_dustmasker_tantan_longdust.sh`
**What it does:** Finds long low-complexity regions (k-mer distribution based); newer than DUST.
**Reference:** Li H, Li Q. longdust (2025). *Check for a journal version before submission.*

## Version

| Item | Value |
|---|---|
| Version | 1.4 |
| Image | `IMG_LONGDUST` = `quay.io/biocontainers/longdust@sha256:94f059ef…d592f` (1.4--h577a1d6_0) |

## Command

```bash
longdust <genome.fa> > <genome>.longdust.bed
```

| Setting | Value | Default? | Reason |
|---|---|---|---|
| all | defaults | yes | single-threaded |

Allocation: the standard slot (16 physical cores on one NUMA node, 56 GB, no swap); timing inside the container.

## Output used for scoring

- `<genome>.longdust.bed`
- Coordinates: BED (0-based, end exclusive)
- Converted to BED by `tools/to_bed.py`

## Runs

| Machine | Genome | Result | Wall time, peak memory |
|---|---|---|---|
| prom | CHM13 | OK | 25 min 23 s, 0.5 GB |
| | | | |

