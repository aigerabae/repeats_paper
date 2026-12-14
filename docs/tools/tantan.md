# tantan

**Category:** Low complexity · **Script:** `scripts/01_lowcomplexity_dustmasker_tantan_longdust.sh`
**What it does:** Masks tandem and low-complexity repeats with a hidden Markov model.
**Reference:** Frith MC. *Nucleic Acids Res* 2011 (tantan). *Check reference details before submission.*

## Version

| Item | Value |
|---|---|
| Version | BioContainers image below (record `tantan --version` from it) |
| Image | `IMG_TANTAN` = `quay.io/biocontainers/tantan@sha256:4704e20a…9aa3d` |

## Command

```bash
tantan -f 3 <genome.fa> > <genome>.tantan.bed
```

| Setting | Value | Default? | Reason |
|---|---|---|---|
| -f 3 | BED-like output of masked regions | no | output format needed for coordinates |

Allocation: the standard slot (16 physical cores on one NUMA node, 56 GB, no swap); timing inside the container.

## Output used for scoring

- `<genome>.tantan.bed`
- Coordinates: BED (0-based, end exclusive)
- Converted to BED by `tools/to_bed.py`

## Runs

| Machine | Genome | Result | Wall time, peak memory |
|---|---|---|---|
| prom | CHM13 | OK | 7 min 15 s, 1.3 GB |
| | | | |

