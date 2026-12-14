# HiTE

**Category:** TE pipeline · **Script:** `scripts/11_te_hite.sh + tools/hite_watchdog.sh`
**What it does:** Dynamic-boundary-adjustment TE detection (full-length LTR, TIR, Helitron, non-LTR), library and whole-genome annotation.
**Reference:** Hu K, et al. *Genome Biol* 2024 (HiTE). *Check reference details.*

## Version

| Item | Value |
|---|---|
| Version | HiTE 3.3.3 |
| Image | `IMG_HITE` = `kanghu/hite@sha256:902c3d46…397e4ce` (developer's image; no Bioconda image) |

## Command

```bash
python main.py --genome <genome.fa> --out_dir <out>/out --work_dir /tmp --thread 16 --plant <0|1> --annotate 1 [--recover 1]
```

| Setting | Value | Default? | Reason |
|---|---|---|---|
| --thread | 16 | no | resource (default = all CPUs of the machine) |
| --plant | from config/genomes.tsv (0 for human) | per genome | default 1 = plant |
| --annotate 1 | whole-genome annotation | no | needed for coordinates |
| --recover 1 | only on resume | no | after a hang |

Allocation: the standard slot (16 physical cores on one NUMA node, 56 GB, no swap); timing inside the container.

## Output used for scoring

- `out/HiTE.gff` (all annotations); `out/HiTE.full_length.gff` (full-length only, secondary)
- Coordinates: GFF, 1-based
- Converted to BED by `tools/to_bed.py`

## Runs

| Machine | Genome | Result | Wall time, peak memory |
|---|---|---|---|
| prom | CHM13 | OK | 233.6 h wall time in 7 segments (~96 h hung, ~138 h computing), 45.1 GB peak (final segment) |
| | | | |

## Notes

- Hangs at step 3.1 (`docs/lessons.md`): always start `tools/hite_watchdog.sh <genome>` next to it.
- Class labels need checking: on chr21, HiTE's "DNA" calls had 0% overlap with truth DNA transposons.
