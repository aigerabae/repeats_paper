# Protocol: how every tool is run

These rules make runs comparable across tools, genomes, people and machines. The scripts implement them
(`scripts/lib/common.sh`); this file says what they are and why. A change to any rule is a protocol
deviation: write it in the tool's note (`docs/tools/<tool>.md`) with the reason, and tell the others.

## 1. Tools

Which tools are in the benchmark and why (inclusion rule, citation counts, exclusions) is decided in the
project's tool-selection table, not here. In short: tools that are widely used (≥ ~300 citations) or published
since 2022 with a claimed improvement, that are maintained, run on an assembly and output coordinates.

| Group | Tools (script) |
|---|---|
| Low complexity | dustmasker, tantan, longdust (01) |
| k-mer masking | WindowMasker (02), Red (05), TotalRepeats (12) |
| Library-based | RepeatMasker + Dfam (03; reference on CHM13), RepeatMasker + RepeatModeler2 library (03b) |
| De novo TE library | RepeatModeler2 (04) |
| TE pipelines | EDTA (06), Earl Grey (08), HiTE (11) |
| Structural LTR | LTR_FINDER, LTR_retriever (07) |
| Structural Helitron / TIR | HelitronScanner, TIR-Learner (09), HELIANO (13) |
| Tandem repeats | TRF, mreps, ULTRA, MISA (05) |
| Satellites | SRF (10), TRASH (10b) |

## 2. Inputs

- Genomes are prepared the same way (`tools/prepare_genome.sh`): first word of each header, **uppercase**
  sequence (soft-masking removed: each tool must find repeats itself), `.fai`, md5, one file per sequence.
  Renaming to chromosome names, if needed, happens before that and is recorded in `docs/genomes/<name>.md`.
- Record the exact accession, download date and md5 of every genome and truth set in `docs/genomes/<name>.md`.
- The only per-genome tool settings are the species settings in `config/genomes.tsv` (RepeatMasker species,
  EDTA `--species`, HiTE `--plant`, TIR-Learner `-s`). Everything else is identical for every genome.

## 3. Resources: one slot per run

- Every run gets **16 physical cores on one NUMA node, 56 GB memory, no swap**
  (`--cpuset-cpus`, `--cpuset-mems`, `--memory 56g --memory-swap 56g`), and 16 threads where the tool has an
  option. This is the same on every machine; only the number of slots differs (`config/machine.env`).
- On prom: 4 slots (A 40–55, B 64–79 on node 1; C 0–15, D 16–31 on node 0), at most 64 of 80 physical cores.
- Tools that use fewer cores (dustmasker, longdust, TRF) still get the standard slot: report CPU time too.
- Shared machines: colleagues come first. `tools/memory_watchdog.sh` stops our largest container if available
  memory drops below 80 GB (all of ours below 40 GB). On prom the sequencer has absolute priority: scripts
  refuse to start while MinKNOW basecalls or writes `.pod5` (`SEQUENCER_CHECK=1`), and GPUs are never used.

## 4. Software

- Every tool runs in Docker. Registry images are pinned by **digest** (`config/images.env`); five images are
  built locally from `docker/` at pinned versions or commits and are logged by **image ID**.
- Use the latest stable release at the time of the CHM13 runs (Nov–Dec 2026) and keep it for every genome.
  Record version, digest/ID and the date you checked it was the latest in the tool's note.
- When an image's environment breaks a tool (e.g. BusyBox instead of GNU tools), fix the environment, not the
  tool, and record it (`docs/lessons.md`): Earl Grey and HELIANO use images with GNU tools added.

## 5. Settings

- **Default settings** unless there is a written reason. Accepted reasons: a resource setting (threads, memory
  budget, Java heap), an output format needed for coordinates (`--anno 1`, `--annotate 1`, `-frm 2`, `--bed`),
  the species settings above, or the tool's own documentation recommending a value for assemblies (SRF's
  workflow, LTRharvest settings for LTR_retriever, TRF with UCSC parameters).
- Every deviation is listed in the tool's note with "Default?" and "Reason" columns.

## 6. Order of runs

1. `test` genome (2 Mb): checks image, mounts and output (minutes). Some tools find nothing on 2 Mb
   (EDTA stops at "Raw LTR results not found"; HELIANO finds no Helitrons): that is expected.
2. A validation chromosome (CHM13 chr21; for a new genome, one chromosome) for TE tools, which need real TEs.
   Validation runs are not benchmark results.
3. The whole genome, in tmux. Check `tools/status.sh` and `uptime` first.

## 7. When a run counts as done

A run is **DONE** (marker file in its output folder) only if all of these hold:
1. exit code 0;
2. its main output passes the script's check: non-empty, and for per-sequence tools **one result per
   sequence** (MISA, mreps, TotalRepeats, TRASH, RepeatMasker);
3. the kernel killed **none of its processes for memory** (checked in the kernel log for that container;
   `OOM_KILLS` file if any);
4. no known error messages in its log where the tool hides failures (HELIANO).

Exit code 0 alone is not enough: three tools reported success with missing output (`docs/lessons.md`).
After a batch, run `tools/check_oom.sh <date>` and `tools/check_completeness.py <genome>`.

## 8. Timing, restarts and reporting

- Wall time, CPU time and peak memory come from GNU time **inside** the container (`time.log`); the run log
  (`runs/run_log_<machine>.csv`) has one line per container with start, end, exit code, image and load.
- `time.log` covers the whole tool. Exceptions: per-sequence runs (sum the `*/time.log`), WindowMasker (sum
  `time_counts.log` + `time_mask.log`). `time_ltrharvest.log` is part of LTR_retriever's `time.log`, not extra.
- A run is timed in one piece whenever possible. If a tool needs restarts (HiTE), every segment is a run-log
  line; report **total wall time, time lost to hangs, and computing time** separately, plus the number of
  restarts (`tools/hite_watchdog.sh` writes when each hang began).
- Peak memory = `Maximum resident set size` of the largest single process, not the container total.
- Runtimes are comparable only within one machine: report the machine with every runtime, and note runs that
  started under heavy load (load average above the number of physical cores).
- A tool that does not finish within the allocation is a result: report "did not complete" with the reason,
  and keep the evidence (logs, sizes) before deleting large intermediates.

## 9. Conflict of interest: TotalRepeats

TotalRepeats is developed by a co-author. Safeguards: frozen release (v.4.1.3, commit 8ef1795,
`config/totalrepeats_frozen.txt`, JAR md5 checked before every run); default settings; run and scored only by
the other authors; no input from the developer on parameters or results; no results shared with the developer
before the scoring rules are fixed; disclosure in the paper.

## 10. Scoring inputs

`tools/to_bed.py <genome>` converts every tool's main output to 0-based BED (`scoring/<genome>/`), checks each
interval against the chromosome lengths and counts problems instead of fixing them. The main output per tool
and its coordinate convention are in each tool's note. Truth sets and category rules: `docs/genomes/<name>.md`.
