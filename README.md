# repeats_paper: benchmark of repeat-identification tools

A neutral benchmark of ~24 repeat-identification tools (TE annotators, structural finders, tandem and satellite
finders, low-complexity and k-mer maskers) on simulated genomes and complete (T2T) genomes, for a manuscript in
preparation. This repository holds everything needed to run the tools the same way on any genome and machine.

- **[PROTOCOL.md](PROTOCOL.md)**: the rules (resources, settings, when a run counts, timing, conflict of interest)
- **[docs/lessons.md](docs/lessons.md)**: what went wrong on CHM13 and what the scripts now do about it. Read first.
- **[docs/tools/](docs/tools/README.md)**: one note per tool (version, command, settings and why, outputs)
- **[docs/genomes/](docs/genomes/)**: how each genome and truth set was obtained; checklist for a new genome
- **[docs/results_chm13.md](docs/results_chm13.md)**: CHM13 status, runtime and memory

The commit tagged **`chm13-run`** holds the scripts exactly as they produced the CHM13 results.

## Layout

```
config/      machine.env.example, prom.env      per-machine paths and CPU slots
             genomes.tsv                        per-genome inputs and species settings
             images.env                         every container image, pinned
             totalrepeats_frozen.txt            frozen TotalRepeats release (conflict of interest)
scripts/     01_ … 13_  one script per tool group; each takes a genome name
             lib/       shared code (slots, timing, run log, DONE rule, memory-kill check)
docker/      Dockerfiles for the 5 locally built images
tools/       prepare_genome, build_images, fetch_totalrepeats, status, check_oom, check_completeness,
             to_bed (scoring input), hite_watchdog, memory_watchdog
docs/        protocol details, tool notes, genome notes, lessons
results/     small result tables per genome (run logs, completeness, conversion summaries)
```

Data never go into git: genomes, Dfam, run outputs and temp files live in the project folder `BASE` on each
machine (`genomes/`, `dfam/`, `runs/`, `tmp/`, `scoring/`, `bin/`, `tools/` for fetched tool sources).

## Setting up a machine (once)

```bash
git clone <this repository> && cd repeats_paper
cp config/machine.env.example config/machine.env      # set MACHINE, BASE, SLOTS (lscpu -e=CPU,NODE,CORE)
source config/machine.env && mkdir -p $BASE/{bin,genomes,dfam/4.0,runs,tmp,tools/misa}
cp /usr/bin/time $BASE/bin/time                       # GNU time, mounted into every container
#   Dfam 4.0 partitions -> $BASE/dfam/4.0                (docs/genomes/chm13.md §3)
#   misa.pl + misa.ini   -> $BASE/tools/misa            (copy from prom; docs/tools/misa.md)
bash tools/build_images.sh                            # pulls pinned images, builds the 5 local ones
bash tools/fetch_totalrepeats.sh                      # frozen TotalRepeats, JAR md5 checked
```
Record the five local image IDs that `build_images.sh` prints in the tool notes for your machine.

## Running a genome

1. Prepare it and add a row to `config/genomes.tsv` (checklist: [docs/genomes/adding_a_genome.md](docs/genomes/adding_a_genome.md)):
   ```bash
   bash tools/prepare_genome.sh <name> <download.fa.gz>
   ```
2. Check every command before running anything:
   ```bash
   DRY_RUN=1 bash scripts/05_tandem_trf_red_mreps_ultra_misa.sh <name>
   ```
3. Setup check on the 2 Mb `test` genome, then a validation chromosome for the TE tools, then the genome.
   Long runs go in tmux; each script picks a free slot (or `SLOT=A`):
   ```bash
   tmux new -s slot1
   bash scripts/01_lowcomplexity_dustmasker_tantan_longdust.sh <name> && bash scripts/02_kmer_windowmasker.sh <name> \
     && bash scripts/05_tandem_trf_red_mreps_ultra_misa.sh <name>
   # Ctrl-b d
   ```
   | Script | Tools | CHM13 time (16 cores) |
   |---|---|---|
   | 01 | dustmasker, tantan, longdust | < 1 h |
   | 02 | WindowMasker | < 1 h |
   | 03 → 04 → 03b | RepeatMasker + Dfam; RepeatModeler2; RepeatMasker + its library | 12 h; 33 h; 12 h |
   | 05 | TRF, Red, mreps, ULTRA, MISA | ~37 h (TRF 34 h) |
   | 06 | EDTA | did not complete on human (days) |
   | 07 | LTR_FINDER, LTR_retriever | 18 h |
   | 08 | Earl Grey | 4 days |
   | 09 | HelitronScanner, TIR-Learner | 20 h |
   | 10, 10b | SRF; TRASH per chromosome | 1 h; 31 h |
   | 11 + watchdog | HiTE (`bash tools/hite_watchdog.sh <name>` in a second tmux) | 6+ days |
   | 12 | TotalRepeats | 4 h |
   | 13 | HELIANO (positive control first) | not yet run |
4. Watch: `bash tools/status.sh <name>`. After the runs: `bash tools/check_oom.sh <start date>`,
   `python3 tools/check_completeness.py <name>`, `python3 tools/to_bed.py <name>`.

Every run writes `runs/<tool>/<genome>/` (output, `time.log`, tool log, `DONE` when it passes the checks) and
one line per container to `runs/run_log_<machine>.csv`.

## Rules in one paragraph

Same allocation for every run (16 physical cores on one NUMA node, 56 GB, no swap), timing inside the
container, images pinned, default settings unless a written reason, a run counts only if it exits 0 **and**
its output is checked **and** no process was killed for memory. Colleagues' work (and on prom, the sequencer)
comes first. Details: [PROTOCOL.md](PROTOCOL.md).
