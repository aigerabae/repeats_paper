#!/usr/bin/env python3
"""
Which tools have complete results on CHM13, and what is missing (v2, 2026-12-14).

For each tool:
  status     COMPLETE / OK-no-marker (all checks pass but the script never writes DONE) / INCOMPLETE / not run
  time       wall time summed over all time logs (time.log, time_*.log, chr*/time.log); peak = max; all exits 0?
  run log    segments, total wall, last exit, image (digest / local image ID+build date / tag only)
  scoring    the exact file(s) to score, whether present, non-empty, and how many (24 expected for per-chromosome)

Usage:  python3 scripts/check_completeness.py [--no-count] [--tsv out.tsv]
"""
import csv, glob, os, re, subprocess, sys

BASE = os.environ.get("BENCH_BASE", "/data/rkalendar/benchmark2")
G = "chm13"
COUNT = "--no-count" not in sys.argv
TSV = sys.argv[sys.argv.index("--tsv") + 1] if "--tsv" in sys.argv else None

# tool folder: (scoring files glob relative to runs/<tool>/chm13, expected file count, note)
SCORE = {
    "repeatmasker_dfam":     ("chr*/chr*.fa.out", 24, "reference (truth built with RM+Dfam)"),
    "repeatmodeler2":        ("chm13-families.fa", 1, "library; scored via repeatmasker_rmod2lib"),
    "repeatmasker_rmod2lib": ("chr*/chr*.fa.out", 24, ""),
    "edta":                  ("*.EDTA.TEanno.gff3", 1, "did not complete (AnnoSINE)"),
    "earlgrey":              ("chm13_EarlGrey/chm13_summaryFiles/chm13.filteredRepeats.bed", 1, "identical copy in mergedRepeats/looseMerge: score once"),
    "hite":                  ("out/HiTE.gff", 1, "full-length only: out/HiTE.full_length.gff"),
    "ltr_finder":            ("chm13.fa.finder.combine.gff3", 1, ""),
    "ltr_retriever":         ("chm13.fa.mod.pass.list.gff3", 1, "intact LTR-RTs; runtime incl. LTRharvest step (time_ltrharvest.log)"),
    "tir_learner":           ("out/TIR-Learner-Result/TIR-Learner_FinalAnn.gff3", 1, "primary; _filter.gff3 as sensitivity check"),
    "helitronscanner":       ("chm13*draw.hel.fa", 2, "coordinates in FASTA headers, both strands"),
    "heliano":               ("heliano_out/RC.representative.bed", 1, "not run yet"),
    "trf":                   ("chm13.trf.ngs", 1, ""),
    "mreps":                 ("chr*.mreps", 24, ""),
    "ultra":                 ("chm13.ultra.bed", 1, ""),
    "misa":                  ("chr*.gff", 24, ""),
    "trash":                 ("out/all.repeats.from.chm13.fa.csv", 1, "whole-genome run; see trash_perchrom"),
    "trash_perchrom":        ("out/all.repeats.from.chr*.fa.csv", 24, ""),
    "srf":                   ("chm13.srf-aln.bed", 1, "SRF units aligned back to the genome"),
    "dustmasker":            ("chm13.dust.intervals", 1, ""),
    "tantan":                ("chm13.tantan.bed", 1, ""),
    "longdust":              ("chm13.longdust.bed", 1, ""),
    "windowmasker":          ("chm13.wm.intervals", 1, ""),
    "red":                   ("rpt/chm13v2.0.bed", 1, ""),
    "totalrepeats":          ("out/chm13v2.0.fa_*.gff", 24, "per chromosome; .msk = soft-masked FASTA"),
    "repet":                 ("*.gff3", 1, "conditional"),
    "inpactor2":             ("*", 1, "optional (plants)"),
    "censor":                ("*", 1, "optional"),
    "repeatexplorer2":       ("*", 1, "pending (needs reads)"),
}
# tools logged per chromosome in the run log (genome field "CHM13:chrN")
RUNLOG_NAME = {"repeatmasker_dfam": "RepeatMasker-Dfam4.0", "repeatmasker_rmod2lib": "RepeatMasker-RM2lib"}

def norm(s): return re.sub(r"[^a-z0-9]", "", s.lower().replace("-resumed", ""))
def hms(s): s = int(s); return f"{s//3600}h{(s%3600)//60:02d}m"
def secs(e):
    p = [float(x) for x in e.split(":")]
    return p[0]*3600 + p[1]*60 + p[2] if len(p) == 3 else p[0]*60 + p[1]

rows = list(csv.DictReader(open(f"{BASE}/runs/run_log_prom.csv")))
def runlog(tool):
    if tool in RUNLOG_NAME:
        return [r for r in rows if r["tool"] == RUNLOG_NAME[tool] and r["genome"].startswith("CHM13:chr")]
    k = norm(tool)
    m = [r for r in rows if r["genome"].lower() == G and norm(r["tool"]) == k]
    if not m:   # loose fallback, never onto the RepeatMasker rows
        m = [r for r in rows if r["genome"].lower() == G and not r["tool"].startswith("RepeatMasker")
             and (k in norm(r["tool"]) or norm(r["tool"]) in k)]
    return m

def image_info(img, start):
    if "@sha256:" in img or img.startswith("sha256:"): return "digest", ""
    if not img: return "NONE", ""
    try:
        out = subprocess.run(["docker", "inspect", "--format", "{{.Id}} {{.Created}}", img],
                             capture_output=True, text=True, timeout=20).stdout.split()
    except Exception: out = []
    if len(out) < 2: return "tag, image gone", ""
    built_ok = out[1][:19] < start[:19].replace("+05:00", "")   # rough: build (UTC) vs start (local) date
    return ("local ID" if built_ok else "local ID, BUILT AFTER RUN?"), f"{img} = {out[0][:19]}… built {out[1][:16]}"

def time_logs(d):
    fs = sorted(set(glob.glob(f"{d}/time.log") + glob.glob(f"{d}/time_*.log") + glob.glob(f"{d}/chr*/time.log")))
    tot, peak, bad = 0.0, 0, []
    for f in fs:
        t = open(f, errors="replace").read()
        e = re.search(r"Elapsed \(wall clock\) time.*?: (\S+)", t)
        r = re.search(r"Maximum resident set size \(kbytes\): (\d+)", t)
        x = re.search(r"Exit status: (\d+)", t)
        if e: tot += secs(e.group(1))
        if r: peak = max(peak, int(r.group(1)))
        if not x or x.group(1) != "0": bad.append(os.path.relpath(f, d))
    return fs, tot, peak, bad

def lines(fp):
    if not COUNT or os.path.getsize(fp) > 50 * 1024**3: return None
    with open(fp, "rb") as f: return sum(1 for _ in f)

out, notes = [], []
print(f"{'tool':22} {'status':14} {'time (sum) / peak':22} {'run log: segs/total/exit':26} {'image':28} scoring file(s)")
print("-" * 160)
for tool, (pat, nexp, note) in SCORE.items():
    d = f"{BASE}/runs/{tool}/{G}"
    if not os.path.isdir(d):
        print(f"{tool:22} {'not run':14} {'':22} {'':26} {'':28} - {note}")
        out.append([tool, "not run", "", "", "", "", "", "", note]); continue
    miss = []
    fs, tot, peak, bad = time_logs(d)
    tstr = f"{hms(tot)} / {peak/1e6:.1f}GB" if fs else "no time log"
    if not fs: miss.append("time log")
    if bad: miss.append("time exit!=0: " + ",".join(bad[:3]))
    rl = runlog(tool)
    if rl:
        rtot = sum(float(r["wall_seconds"] or 0) for r in rl); last = rl[-1]
        rstr = f"{len(rl)} / {hms(rtot)} / {last['exit_code']}"
        if last["exit_code"] != "0": miss.append("last run exit " + last["exit_code"])
        kind, detail = image_info(last.get("image", ""), last["start"])
        if kind in ("NONE", "tag, image gone") or "AFTER" in kind: miss.append("image: " + kind)
        if detail: notes.append(f"{tool}: {detail}")
        if len(rl) > 1 and tool not in RUNLOG_NAME:
            notes.append(f"{tool}: {len(rl)} segments; runtime = run-log total {hms(rtot)}, not the time log")
    else:
        rstr, kind = "missing", ""; miss.append("run-log entry")
    files = sorted(glob.glob(f"{d}/{pat}", recursive=True))
    nonempty = [f for f in files if os.path.getsize(f) > 0]
    if len(nonempty) < nexp: miss.append(f"scoring files {len(nonempty)}/{nexp}")
    n = sum((lines(f) or 0) for f in nonempty) if COUNT else None
    sstr = (os.path.relpath(files[0], d) if len(files) == 1 else f"{pat} x{len(files)}") if files else f"MISSING {pat}"
    if n is not None and files: sstr += f" ({n:,} lines)"
    done = os.path.exists(f"{d}/DONE")
    status = ("COMPLETE" if done else "OK-no-marker") if not miss else "INCOMPLETE"
    print(f"{tool:22} {status:14} {tstr:22} {rstr:26} {kind:28} {sstr}" + (f"  [{note}]" if note else ""))
    if miss: print(f"{'':22} └ missing: {'; '.join(miss)}")
    out.append([tool, status, hms(tot) if fs else "", f"{peak/1e6:.1f}" if fs else "", rstr, kind,
                ";".join(os.path.relpath(f, BASE) for f in files), "; ".join(miss), note])

print("\nNotes:"); [print("  " + n) for n in notes]
if TSV:
    with open(TSV, "w", newline="") as f:
        w = csv.writer(f, delimiter="\t")
        w.writerow(["tool", "status", "time_sum", "peak_GB", "runlog", "image", "scoring_files", "missing", "note"])
        w.writerows(out)
    print(f"\nTable written to {TSV}")
