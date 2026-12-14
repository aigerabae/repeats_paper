# RepeatModeler2

**Category:** De novo TE library · **Script:** `scripts/04_denovo_repeatmodeler2.sh`
**What it does:** Builds a de novo TE family library (RECON, RepeatScout, LTR structural module) and classifies it (RepeatClassifier). Placed on the genome by RepeatMasker (03b).
**Reference:** Flynn JM, et al. *PNAS* 2020;117:9451–9457.

## Version

| Item | Value |
|---|---|
| Version | RepeatModeler 2.0.9 |
| Image | `IMG_TETOOLS` (same image as RepeatMasker) |

## Command

```bash
BuildDatabase -name <genome> <genome.fa>
RepeatModeler -database <genome> -threads 16 -LTRStruct
```

| Setting | Value | Default? | Reason |
|---|---|---|---|
| -LTRStruct | LTR structural module on | no (off by default) | the LTR structural pipeline is the main addition of RepeatModeler2 (Flynn et al. 2020); used for every genome |
| -threads | 16 | no | resource setting |

Allocation: the standard slot (16 physical cores on one NUMA node, 56 GB, no swap); timing inside the container.

## Output used for scoring

- `<genome>-families.fa` (library; scored via 03b)
- Coordinates: library only
- Converted to BED by `tools/to_bed.py`

## Runs

| Machine | Genome | Result | Wall time, peak memory |
|---|---|---|---|
| prom | CHM13 | OK | 33 h 13 min, 25.5 GB |
| | | | |

## Notes

- RepeatModeler samples the genome at random: two runs give different libraries.
- Interrupted runs can be resumed with `-recoverDir RM_<pid>.<date>`; then add the segments' times.
