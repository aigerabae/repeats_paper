# MISA

**Category:** Tandem repeats (microsatellites) · **Script:** `scripts/05_tandem_trf_red_mreps_ultra_misa.sh`
**What it does:** Finds perfect and compound microsatellites (SSRs) by motif length and minimum repeat number.
**Reference:** Beier S, et al. *Bioinformatics* 2017;33:2583–2585.

## Version

| Item | Value |
|---|---|
| Version | source release 25.08.2020 |
| Image | `IMG_MISA` = `misa:20200825`, built from `docker/misa` (perl:5.40-slim + misa.pl, misa.ini); prom image ID `sha256:203d168d0338…` |

## Command

```bash
cp /opt/misa/misa.ini . && perl /opt/misa/misa.pl <genome>.fa
```

| Setting | Value | Default? | Reason |
|---|---|---|---|
| misa.ini | default (1-10, 2-6, 3-5, 4-5, 5-5, 6-5; GFF on) | yes | *confirm the definitions in misa.ini* |

Allocation: the standard slot (16 physical cores on one NUMA node, 56 GB, no swap); timing inside the container.

## Output used for scoring

- one `<seq>.gff` per sequence (+ `.statistics`)
- Coordinates: GFF, 1-based
- Converted to BED by `tools/to_bed.py`

## Runs

| Machine | Genome | Result | Wall time, peak memory |
|---|---|---|---|
| prom | CHM13 | OK | 32 min, 1.1 GB |
| | | | |

## Notes

- misa.pl and misa.ini are not in this repository: copy them from prom (`$BASE/tools/misa`) and record their md5.
- MISA once exited 0 with no output: DONE needs one `.gff` per sequence.
