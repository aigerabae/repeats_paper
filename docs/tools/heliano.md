# HELIANO

**Category:** Structural Helitron · **Script:** `scripts/13_structural_helitron_heliano.sh`
**What it does:** Finds autonomous Helitron-like elements from Rep/helicase coding regions, then their non-autonomous relatives by terminal signals.
**Reference:** Li Z, Gilbert C, Peng H, Pollet N. *Nucleic Acids Res* 2024;52(17):e79. doi:10.1093/nar/gkae679

## Version

| Item | Value |
|---|---|
| Version | 1.3.1 (GitHub release 2025-06-10; confirmed latest 2026-12-04) |
| Image | `IMG_HELIANO` = `heliano-gnu:1.3.1`, built from `docker/heliano` (Bioconda heliano=1.3.1=hdfd78af_1 on Debian); prom ID `sha256:072fa07abdb6981852b97e59a329ea5cf2694c5f44f4d4cc08d0c2e1ee0a98cd` (built 2026-12-15; GNU sort 9.12) |

## Command

```bash
heliano -g <genome.fa> -o <out>/heliano_out -n 16
```

| Setting | Value | Default? | Reason |
|---|---|---|---|
| all | defaults (-w 10 kb, -dm 2500, -pt 1, -is1 1, -is2 1, -sim_tir 100, -flank_sim 0.5, -p 1e-5, -s 32, -tb 0) | yes | saved in heliano_help.txt |
| -n | 16 | no | resource setting |

Allocation: the standard slot (16 physical cores on one NUMA node, 56 GB, no swap); timing inside the container.

## Output used for scoring

- `heliano_out/RC.representative.bed`
- Coordinates: BED (0-based); confirm on the positive control
- Converted to BED by `tools/to_bed.py`

## Runs

| Machine | Genome | Result | Wall time, peak memory |
|---|---|---|---|
| prom | CHM13 | not run | not run yet |
| | | | |

## Notes

- Do not use the BioContainers image (BusyBox `sort`, silent empty output).
- Positive control first: HELIANO's example genome (`test.fa` in its GitHub repo, *Fusarium oxysporum* chr18) as a genomes.tsv row `heliano_ctrl`.
- Zero elements on human is possible (decayed Helitrons): the run is then DONE with an `EMPTY` marker for review.
