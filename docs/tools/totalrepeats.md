# TotalRepeats

**Category:** k-mer masking · **Script:** `scripts/12_kmer_totalrepeats.sh`
**What it does:** k-mer based detection and clustering of repeat blocks of any type.
**Reference:** Kalendar R. TotalRepeats (GitHub rkalendar/TotalRepeats). **Conflict of interest: developed by a co-author.**

## Version

| Item | Value |
|---|---|
| Version | frozen release v.4.1.3 (commit 8ef1795, 7 Nov 2026); the JAR reports 4.1.2 (version string not updated for the tag) |
| Image | `IMG_JAVA` = `eclipse-temurin@sha256:9d77fb5a…556c` (25-jre); JAR md5 `e2b0dae84c211a39e4592109d107ed55` |

## Command

```bash
java -Xms16g -Xmx32g -jar TotalRepeats.jar <genome.fa> -out=<out>/out/
```

| Setting | Value | Default? | Reason |
|---|---|---|---|
| all | defaults (kmer 19, minimal block 80, -vector clustering, no -lib) | yes |  |
| -Xms16g -Xmx32g | Java heap | no | as in the README's own CHM13 example |

Allocation: the standard slot (16 physical cores on one NUMA node, 56 GB, no swap); timing inside the container.

## Output used for scoring

- `out/<fasta>_<n>.gff` per record (TotalRepeats' table); `.msk` = soft-masked FASTA
- Coordinates: 1-based inclusive
- Converted to BED by `tools/to_bed.py`

## Runs

| Machine | Genome | Result | Wall time, peak memory |
|---|---|---|---|
| prom | CHM13 | OK | 3 h 45 min, 34.2 GB (machine load rose to 134 during the run: time may be inflated) |
| | | | |

## Notes

- Safeguards: PROTOCOL.md §9. Never update the version; `tools/fetch_totalrepeats.sh` checks the JAR md5.
- Do not share results with the developer before the scoring rules are fixed.
