# CHM13 runs: status, runtime and memory (prom)

Wall time and peak memory from GNU time inside each container; "OK" = DONE by the rules in PROTOCOL.md §7.
Accuracy is not reported here (scoring rules are fixed first; TotalRepeats results are not shared with its
developer before that).

| Tool | Status | Wall time | Peak memory | Notes |
|---|---|---|---|---|
| dustmasker | OK | 9 min 16 s | 0.4 GB | single-threaded |
| tantan | OK | 7 min 15 s | 1.3 GB | |
| longdust | OK | 25 min 23 s | 0.5 GB | single-threaded |
| WindowMasker | OK | 46 min | 1.7 GB | counts + mask |
| RepeatMasker + Dfam 4.0 | OK | 12 h 20 min | 9.3 GB | sum of 24 chromosomes; reference outside the ranking |
| RepeatModeler2 | OK | 33 h 13 min | 25.5 GB | library |
| RepeatMasker + RM2 library | OK | 12 h 26 min | 3.9 GB | sum of 24 chromosomes; with RM2: 45 h 39 min |
| TRF | OK | 34 h 14 min | 18.7 GB | single-threaded |
| Red | OK | 38 min | 10.2 GB | |
| mreps | OK | 12 min | 2.8 GB | |
| ULTRA | OK | 1 h 52 min | 13.6 GB | |
| MISA | OK | 32 min | 1.1 GB | |
| EDTA | **did not complete** | (65 h 44 min until stopped) | at the 56 GB limit | AnnoSINE: 1.65 TB of alignments; chr21 OK in 6.4 h |
| LTR_FINDER | OK | 8 h 58 min | 1.6 GB | |
| LTR_retriever | OK | 8 h 35 min | 14.3 GB | includes LTRharvest (7 h 31 min); with LTR_FINDER: 17 h 33 min |
| Earl Grey | OK | 99 h 10 min | 21.7 GB | one segment |
| HelitronScanner | OK | 19 h 50 min | 12.6 GB | both strands |
| TIR-Learner | OK | 25 min | 4.7 GB | |
| SRF | OK | 41 min 49 s | 11.7 GB | |
| TRASH | OK (per chromosome) | 31 h 15 min | 8.5 GB | whole-genome run invalid (7/24 chromosomes) |
| HiTE | OK after 6 restarts | 233.6 h total | 45.1 GB (final segment) | ~96 h hung (4 hangs), ~138 h computing |
| TotalRepeats | OK | 3 h 45 min | 34.2 GB | load 57→134 during the run |
| HELIANO | not run | | | positive control first |

Not run on CHM13: REPET (conditional), Inpactor2 (plants), Censor (optional), RepeatExplorer2 (needs reads).
