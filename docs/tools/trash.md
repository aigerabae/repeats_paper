# TRASH

**Category:** Satellites · **Script:** `scripts/10b_satellite_trash_perchrom.sh`
**What it does:** Finds tandem repeat arrays and their consensus monomers (k-mer based), aimed at centromeric satellites.
**Reference:** Wlodzimierz P, Hong M, Henderson IR. *Bioinformatics* 2023;39:btad308.

## Version

| Item | Value |
|---|---|
| Version | GitHub commit f7d53a0 (19 Mar 2025; no release tags) |
| Image | `IMG_TRASH` = `trash:f7d53a0`, built from `docker/trash` (rocker/r-ver 4.4.2 + TRASH's own installer); prom image ID `sha256:9c551b3b1741…` |

## Command

```bash
TRASH_run.sh <chr1.fa> <chr2.fa> … --o <out>/out --par 16      # one file per chromosome, largest first
```

| Setting | Value | Default? | Reason |
|---|---|---|---|
| all | defaults | yes |  |
| --par | 16 | no | resource setting |
| input | one FASTA per chromosome | no | whole-genome input lost 17 of 24 chromosomes (memory); algorithm unchanged |

Allocation: the standard slot (16 physical cores on one NUMA node, 56 GB, no swap); timing inside the container.

## Output used for scoring

- `out/all.repeats.from.<chr>.fa.csv` per chromosome (+ GFF)
- Coordinates: csv `start,end`, 1-based inclusive; chromosome in column `seq.name`
- Converted to BED by `tools/to_bed.py`

## Runs

| Machine | Genome | Result | Wall time, peak memory |
|---|---|---|---|
| prom | CHM13 | OK | 31 h 15 min, 8.5 GB (per chromosome). The whole-genome run (20 h 34 min) is invalid: 7 of 24 chromosomes |
| | | | |

## Notes

- See `docs/lessons.md` (silent failures).
- Repository URL used by tools/build_images.sh: https://github.com/vlothec/TRASH (*confirm with `git -C $BASE/tools/TRASH remote -v` on prom*).
