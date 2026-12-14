# SRF (Satellite Repeat Finder)

Reconstructs satellite repeat units (including higher-order repeats) de novo from high-occurrence k-mers, then maps the units back to the assembly to give satellite regions. Works on accurate reads or assemblies, without prior knowledge of repeat structure.

**Reference:** Zhang Y, Chu J, Cheng H, Li H. De novo reconstruction of satellite repeat units from sequence data. *Genome Res* 2023;33(11):1994–2001. [10.1101/gr.278005.123](https://doi.org/10.1101/gr.278005.123)
**Category:** satellites · **Tier:** 3 (64 citations, ~16/year), kept because satellites are fully assembled in T2T genomes and CHM13 has an independent curated satellite truth (CenSat).

## Version

| Item | Value |
|---|---|
| SRF | GitHub `lh3/srf`, commit `e54ca8c8eccf6b1f19428b0f862f2c90575290a0` (SRF has no release tags or version flag) |
| Image | `srf:e54ca8c`, built locally from `docker/srf/Dockerfile` (commit now pinned as the default build argument); image ID on prom `sha256:fe033467a70b…` (built 2026-11-30 09:27 UTC) |
| Base image | `mambaorg/micromamba:1.5.10` (digest `sha256:e3797091302382ea841498bc93a7b0a50f7c1448333d5e946d2d1608d0c5f43d`) |
| KMC | 3.2.4 (2024-02-09), bioconda |
| minimap2 | 2.31-r1302, bioconda |
| k8 | 1.2-r137 (runs `srfutils.js`), bioconda |
| Run script | `scripts/10_satellite_srf.sh <genome>` (on CHM13: `10_satellite_srf_trash.sh`, slot C, followed by TRASH) |

No bioconda or biocontainers image exists for SRF, so we built one: SRF compiled from GitHub at a pinned commit (recorded in `/opt/srf/COMMIT` inside the image), plus the three tools its documented workflow needs.

## Prerequisites

- Image build: first attempt failed on a Docker Hub network timeout (TLS handshake) while pulling the base image; succeeded after pulling the base image separately with retries. No change to the Dockerfile.
- Check after build: `srf`, `kmc`, `minimap2`, `k8` and `srfutils.js` all print their usage; `srfutils.js` works with k8 1.2 (commands enlong, filter, paf2bed, bed2cnt).

## Run

Allocation: the standard slot (slot C on prom: CPUs 0–15, NUMA node 0), 56 GB memory, no swap, 16 threads (KMC and minimap2). Timing measured inside the container (`time.log`), covering the whole workflow.

Workflow for assemblies, as in SRF's README:
```bash
kmc -fm -k151 -t16 -ci20 -cs100000 <genome>.fa <genome>.count.kmc kmc_tmp
kmc_dump <genome>.count.kmc <genome>.count.txt
srf -p <genome> <genome>.count.txt > <genome>.srf.fa
srfutils.js enlong <genome>.srf.fa > <genome>.srf.enlong.fa
minimap2 -t 16 -c -N1000000 -f1000 -r100,100 <genome>.srf.enlong.fa <genome>.fa > <genome>.srf-aln.paf
srfutils.js paf2bed <genome>.srf-aln.paf > <genome>.srf-aln.bed
```

| Setting | Value | Default? | Notes |
|---|---|---|---|
| k-mer size | 151 | as in README for assemblies | |
| min k-mer count `-ci` | 20 | as in README for assemblies | |
| max count `-cs` | 100000 | as in README | |
| minimap2 options | `-c -N1000000 -f1000 -r100,100` | as in README | |
| minimap2 threads | 16 | resource setting | README example shows no `-t` |
| Enlonged units | written to a file | | README uses process substitution `<(...)`; same content |
| `bed2abun` step | not run | | abundance summary only; coordinates come from `paf2bed` |

Order: 2 Mb test genome first (start of chr21, alpha-satellite rich); CHM13 only if the test passed.

## Outputs

`runs/srf/<genome>/`:
- `<genome>.srf.fa`: reconstructed repeat units (header e.g. `test#circ2-378` = circular unit 2, length 378 bp)
- `<genome>.srf-aln.bed`: satellite regions, main output used for scoring (checked non-empty for DONE)
- `<genome>.srf-aln.paf`, `<genome>.count.txt` (k-mer counts), `<genome>.srf.enlong.fa`

BED columns (from the test output): chromosome, start, end, unit name, divergence from the unit (%), sequence length, unit length, final flag (0/1; meaning to confirm). Coordinates appear 0-based (telomere region starts at 7); confirm against CenSat.

## Checks

- Marked `DONE` only if the workflow exits 0 **and** `<genome>.srf-aln.bed` is non-empty.
- Test result (30 Nov 2026): 2 units, 379 regions, under 1 min.
  - `test#circ1-6`: 6 bp unit at t21:7–2,349, the telomere repeat at the start of chr21, as expected.
  - `test#circ2-378`: 378 bp unit, many regions from ~1.24 Mb; a pericentric satellite, family to identify against CenSat.
  - The planted microsatellites in `known` ((AC)15, (GGGTTT)8) were not reported. Expected: SRF needs 151-mers occurring ≥ 20 times, so it targets long satellite arrays, not short microsatellites.

## Run log

| Date | Genome | Result | Wall time | Peak memory | Notes |
|---|---|---|---|---|---|
| 2026-11-30 14:30 | test | OK, exit 0 | < 1 min | | 2 units, 379 regions; validation only (`run_log_test.csv`) |
| 2026-11-30 | CHM13 | **OK**, exit 0 | **41 min 49 s** | **11.7 GB** | 40,742 satellite regions in `chm13.srf-aln.bed` |

## Notes

- Scoring: against CenSat v2.1 satellite categories (alpha HOR/dHOR/mon, HSat1A/1B/2/3, beta, gamma, other), with `ct` transition regions unscored. SRF is not expected to detect microsatellites or short tandem repeats; its scope is long satellites.
- k-mer counting is SRF's main runtime cost (the authors note SRF itself takes seconds after counting).
