# EDTA

**Category:** TE pipeline · **Script:** `scripts/06_te_edta.sh`
**What it does:** Plant-oriented pipeline: structural finders (LTR, TIR, Helitron, SINE, LINE) build a library, which annotates the whole genome.
**Reference:** Ou S, et al. *Genome Biol* 2019;20:275.

## Version

| Item | Value |
|---|---|
| Version | EDTA 2.3.0 |
| Image | `IMG_EDTA` = `quay.io/biocontainers/edta@sha256:46bcbed2…3642c` (2.3.0--hdfd78af_1) |

## Command

```bash
EDTA.pl --genome <genome>.fa --species <edta_species> --step all --sensitive 0 --anno 1 --threads 16
```

| Setting | Value | Default? | Reason |
|---|---|---|---|
| --species | from config/genomes.tsv (others for human) | per genome | Rice and Maize are species-specific modes |
| --sensitive 0 | default | yes | 1 would run RepeatModeler inside EDTA (benchmarked separately; days longer) |
| --anno 1 | whole-genome annotation | no | needed for coordinates |
| --threads | 16 | no | resource setting |

Allocation: the standard slot (16 physical cores on one NUMA node, 56 GB, no swap); timing inside the container.

## Output used for scoring

- `<genome>.fa.mod.EDTA.TEanno.gff3`
- Coordinates: GFF3, 1-based, end included
- Converted to BED by `tools/to_bed.py`

## Runs

| Machine | Genome | Result | Wall time, peak memory |
|---|---|---|---|
| prom | CHM13 | did not complete | **did not complete**: stalled in AnnoSINE after 2.3 days (run log 65 h 44 min, exit 137). chr21 validation: 6.4 h, OK |
| | | | |

## Notes

- AnnoSINE produced 1.65 TB of step-3 alignments on CHM13 (`docs/lessons.md`). Watch disk use.
- On the 2 Mb test genome EDTA stops at "Raw LTR results not found" (exit 255): no intact LTRs. Expected; validate on a chromosome.
