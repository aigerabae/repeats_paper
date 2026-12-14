# Lessons from the CHM13 runs (prom, Nov–Dec 2026)

What went wrong, how we found it, and what the scripts now do about it. Read before running a new genome.

## Silent failures: exit 0 with missing output

| Tool | What happened | How it was found | Now |
|---|---|---|---|
| **TRASH** (whole genome) | Every R worker held the whole genome (~15 GB); 16 workers exceeded 56 GB. The kernel killed 11 of 16 workers within 5 min (30 Nov 18:05–18:06). R's `mclapply` returned empty results for them ("scheduled cores … did not deliver results") and TRASH exited 0 with output for 7 of 24 chromosomes. | Repeat counts 4× lower than the per-chromosome run; per-chromosome table; `journalctl -k` | TRASH always runs with one file per chromosome (10b); DONE needs every sequence in the output and no lost workers; every run is checked for memory kills |
| **HELIANO** (BioContainers image) | The image has BusyBox `sort`, which rejects `sort --parallel=16`. HELIANO carried on and exited 0 in 1 s with empty output files. | First log line `sort: unrecognized option`; runtime under 1 s | Own image with GNU tools (`docker/heliano`); known error messages in the log count as failure; positive control (HELIANO's own *Fusarium* example) before human |
| **MISA** | Once exited 0 without the expected output. | Output check | DONE needs one `.gff` per sequence |

## Memory

- **EDTA** did not complete on CHM13. Its SINE step (AnnoSINE) aligned ~190,000 SINE candidates back to the
  genome, each hitting the cap of 50,000 alignments (human Alu copy number): 1.65 TB of alignments (~9.7 billion
  lines), 2.4 TB in the SINE folder. AnnoSINE's first step (nhmmer, 58.5 GB) had already been killed for memory
  on 28 Nov and AnnoSINE continued; it then stalled at the 56 GB limit for days. A 192 GB rerun would very likely
  fail the same way. Reported as "did not complete". Watch disk use of any EDTA run on a genome rich in SINEs.
- **Earl Grey**: TEstrainer's default memory budget (64 GiB) is above the container limit: `-B 48`.
- `time.log`'s peak memory is the largest single process. A tool with many workers can exceed the container
  limit while `time.log` shows much less (TRASH: 18 GB in `time.log`, killed at 56 GB total).
- Check the kernel log after every batch: `tools/check_oom.sh <date>`. On CHM13 all 13 kills were explained
  (11 TRASH, 1 EDTA, 1 in a colleague's pipeline).

## Hangs

- **HiTE 3.3.3** deadlocked four times at the start of step 3.1 (`coarse_boundary.py`): its 12 worker processes
  sat at 0 CPU time for days. Resuming (`--recover 1`) gets past it, so the hang is random, not tied to a region.
  Costs on CHM13: 233.6 h total wall time in 7 segments, ~96 h of it hung (8.7, 59.1, 1.9, 26.2 h).
  Each resume also re-checks finished chunks (~1 h per finished chunk).
  → Run HiTE under `tools/hite_watchdog.sh`: it stops a hung container and resumes within ~1 h.
- A leftover **HelitronScanner** java process (from HiTE's step 3.3) kept one core at 100% for ~42 h after HiTE
  had moved on. It hid hang #3 from the watchdog's CPU rule. → The watchdog also treats 6 h without any file
  written (output or temp folder) as a hang.
- Hangs were found late (2.5 days) because nobody looked. Check `tools/status.sh` daily during long runs.

## Images and environments

- BioContainers images are BusyBox-based. Tools that call GNU options (`ps -o rss`, `grep` options,
  `sort --parallel`) break, sometimes silently. Earl Grey's TEstrainer failed twice on chr21 (BusyBox `ps` prints
  RSS as "28m"); fixed by adding GNU tools in `/opt/gnu` (`docker/earlgrey`). An earlier workaround, a `ps`
  wrapper mounted into the container, is in the `chm13-run` commit for the record and is no longer used.
- Earl Grey refuses to start unless RepeatMasker is configured with Dfam, even in de novo mode, and the image
  ships none; FamDB inside it also needs a `famdb.conf` (classification failed at the end of RepeatModeler
  without it). See `docs/tools/earlgrey.md`.
- Containers run as our user, not root: tools that write into their own install folder fail
  ("Permission denied"); mount a writable folder there (Earl Grey's RepeatMasker Libraries).
- The `test` genome is too small for some tools (EDTA: no intact LTRs; HELIANO: no Helitrons). Use a real
  chromosome as the validation run for TE tools.

## Machine

- prom was shut down without warning on 27 Nov (08:11); every running job restarted from scratch (interrupted
  runs kept in `runs_interrupted/`).
- `Ctrl-c` on a run script does not stop its container: check `docker ps` and `docker stop` it.
- Never edit a script while it runs (bash reads it as it goes): copy, edit, run the copy.
- Logs written inside containers are in UTC; prom is UTC+5. Compare times carefully (a wrong time zone once made
  a hang look like recent activity).
- The status script labelled TotalRepeats "not ours" because it was started from an image digest; match
  containers by their CPU set, not by image name.
- Two runs of the same tool must not share an output folder: scripts delete the folder at the start of a fresh
  run (keep anything you need first).

## Bookkeeping

- Measure what you report: LTR_retriever's `time.log` already includes its LTRharvest step
  (`time_ltrharvest.log` is a part of it, not an addition).
- Several tools write more than one plausible output; the scoring file for each tool is fixed in its note
  (e.g. Earl Grey's `filteredRepeats.bed` exists twice, identical: score once).
- Record image IDs for locally built images; a tag alone does not identify an image.
