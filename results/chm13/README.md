# CHM13 result tables (prom)

Copy here from `$BASE` on prom (small text files only):
- `run_log_prom.csv`: lines for chm13 (and chr21/test validation runs, marked as such)
- `completeness.tsv`: `python3 tools/check_completeness.py chm13 --tsv results/chm13/completeness.tsv`
- `conversion_summary.tsv`: from `scoring/chm13/` after `python3 tools/to_bed.py chm13`
- `watchdog_hite.log`: `runs/hite/chm13/watchdog.log`
