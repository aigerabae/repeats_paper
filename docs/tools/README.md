# Tool notes

One note per tool: version and image, exact command, every setting with "Default?" and "Reason", the output
used for scoring and its coordinate convention, and a run table (add a row per machine and genome).

| Tool | Category | Script | CHM13 on prom |
|---|---|---|---|
| [dustmasker](dustmasker.md) | low complexity | 01 | 9 min, 0.4 GB |
| [tantan](tantan.md) | low complexity | 01 | 7 min, 1.3 GB |
| [longdust](longdust.md) | low complexity | 01 | 25 min, 0.5 GB |
| [WindowMasker](windowmasker.md) | k-mer | 02 | 46 min, 1.7 GB |
| [RepeatMasker (Dfam / RM2 library)](repeatmasker.md) | library | 03, 03b | 12.3 h, 9.3 GB / 12.4 h, 3.9 GB |
| [RepeatModeler2](repeatmodeler2.md) | de novo library | 04 | 33.2 h, 25.5 GB |
| [TRF](trf.md) | tandem | 05 | 34.2 h, 18.7 GB |
| [Red](red.md) | k-mer (ML) | 05 | 38 min, 10.2 GB |
| [mreps](mreps.md) | tandem | 05 | 12 min, 2.8 GB |
| [ULTRA](ultra.md) | tandem | 05 | 1.9 h, 13.6 GB |
| [MISA](misa.md) | microsatellites | 05 | 32 min, 1.1 GB |
| [EDTA](edta.md) | TE pipeline | 06 | did not complete (AnnoSINE) |
| [LTR_FINDER](ltr_finder.md) | structural LTR | 07 | 9.0 h, 1.6 GB |
| [LTR_retriever](ltr_retriever.md) | structural LTR | 07 | 8.6 h incl. LTRharvest, 14.3 GB |
| [Earl Grey](earlgrey.md) | TE pipeline | 08 | 99.2 h, 21.7 GB |
| [HelitronScanner](helitronscanner.md) | structural Helitron | 09 | 19.8 h, 12.6 GB |
| [TIR-Learner](tir_learner.md) | structural TIR | 09 | 25 min, 4.7 GB |
| [SRF](srf.md) | satellites | 10 | 42 min, 11.7 GB |
| [TRASH](trash.md) | satellites | 10b | 31.3 h, 8.5 GB (per chromosome) |
| [HiTE](hite.md) | TE pipeline | 11 | 233.6 h wall (7 segments, ~96 h hung), 45.1 GB |
| [TotalRepeats](totalrepeats.md) | k-mer | 12 | 3.8 h, 34.2 GB (conflict of interest) |
| [HELIANO](heliano.md) | structural Helitron | 13 | not run yet |
