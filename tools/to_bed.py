#!/usr/bin/env python3
"""
Convert every tool's output for one genome to one BED format for scoring.

Output, per tool, in $BASE/scoring/<genome>/:
  <tool>.raw.bed     all features: chrom, start (0-based), end (exclusive), label, score(.), strand
  <tool>.merged.bed  overlapping/adjacent features merged (what base-level scoring uses)
and conversion_summary.tsv there, with counts and checks (features, kept, dropped, sequences with results).

Coordinate rules (input -> BED half-open, 0-based):
  GFF/GFF3, RepeatMasker .out, TRF .ngs, mreps, TRASH csv, HelitronScanner headers: 1-based, end included
      -> start-1, end
  dustmasker / WindowMasker "interval" format: 0-based, end included -> start, end+1
  BED inputs: taken as BED (0-based, end exclusive)
Every interval is checked against the chromosome lengths; out-of-range or inverted intervals are counted
and dropped (never silently fixed).

Usage: nice -n 10 python3 tools/to_bed.py <genome> [tool ...]      (no tools = all)
"""
import csv, glob, gzip, os, re, subprocess, sys
from collections import defaultdict

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
_env = os.environ.get("MACHINE_ENV", f"{REPO}/config/machine.env")
BASE = subprocess.run(["bash", "-c", f'source "{_env}" && echo "$BASE"'], capture_output=True, text=True).stdout.strip()
ARGS = [a for a in sys.argv[1:] if not a.startswith("-")]
if not ARGS: sys.exit("usage: to_bed.py <genome> [tool ...]")
G = ARGS.pop(0)
_rows = [l.rstrip("\n").split("\t") for l in open(f"{REPO}/config/genomes.tsv") if l.strip() and not l.startswith("#")]
_row = [r for r in _rows[1:] if r[0] == G] or sys.exit(f"genome {G} not in config/genomes.tsv")
FASTA = f"{BASE}/{_row[0][_rows[0].index('fasta')]}"
FA = os.path.basename(FASTA); FS = re.sub(r"\.(fa|fasta|fna)$", "", FA)
OUTD = f"{BASE}/scoring/{G}"
R = f"{BASE}/runs"

# tool: (format, glob relative to runs/<folder>/<genome> with {g}=genome, {fa}=FASTA file name, {fs}=its stem; folder if different from tool)
TOOLS = {
    "repeatmasker_dfam":     ("rmout",   "*/*.fa.out", None),
    "repeatmasker_rmod2lib": ("rmout",   "*/*.fa.out", None),
    "edta":                  ("gff",     "{g}.fa.mod.EDTA.TEanno.gff3", None),
    "earlgrey":              ("bed",     "{g}_EarlGrey/{g}_summaryFiles/{g}.filteredRepeats.bed", None),
    "hite":                  ("gff",     "out/HiTE.gff", None),
    "hite_fulllength":       ("gff",     "out/HiTE.full_length.gff", "hite"),
    "ltr_finder":            ("gff",     "{g}.fa.finder.combine.gff3", None),
    "ltr_retriever":         ("gff",     "{g}.fa.mod.pass.list.gff3", None),
    "tir_learner":           ("gff",     "out/TIR-Learner-Result/TIR-Learner_FinalAnn.gff3", None),
    "tir_learner_filter":    ("gff",     "out/TIR-Learner-Result/TIR-Learner_FinalAnn_filter.gff3", "tir_learner"),
    "helitronscanner":       ("helhdr",  "{g}*draw.hel.fa", None),
    "heliano":               ("bed",     "heliano_out/RC.representative.bed", None),
    "trf":                   ("trfngs",  "{g}.trf.ngs", None),
    "mreps":                 ("mreps",   "*.mreps", None),
    "ultra":                 ("bed",     "{g}.ultra.bed", None),
    "misa":                  ("gff",     "*.gff", None),
    "trash":                 ("trash",   "out/all.repeats.from.*.fa.csv", "trash_perchrom"),
    "srf":                   ("bed",     "{g}.srf-aln.bed", None),
    "dustmasker":            ("interval","{g}.dust.intervals", None),
    "windowmasker":          ("interval","{g}.wm.intervals", None),
    "tantan":                ("bed",     "{g}.tantan.bed", None),
    "longdust":              ("bed",     "{g}.longdust.bed", None),
    "red":                   ("bed",     "rpt/{fs}.bed", None),
    "totalrepeats":          ("gff",     "out/{fa}_*.gff", None),
}

def opener(p): return gzip.open(p, "rt") if p.endswith(".gz") else open(p, errors="replace")

def chrom_sizes():
    cache = f"{OUTD}/{G}.sizes"
    for p in (FASTA + ".fai", cache):
        if os.path.exists(p):
            return {l.split("\t")[0]: int(l.split("\t")[1]) for l in open(p)}
    sizes, name, n = {}, None, 0
    with open(FASTA) as f:
        for l in f:
            if l.startswith(">"):
                if name: sizes[name] = n
                name, n = l[1:].split()[0], 0
            else: n += len(l.strip())
    sizes[name] = n
    with open(cache, "w") as f:
        for k, v in sizes.items(): f.write(f"{k}\t{v}\n")
    return sizes

# ---- parsers: yield (chrom, start0, end_excl, label, strand) ----
def p_gff(fp):
    for l in opener(fp):
        if l.startswith("#") or not l.strip(): continue
        c = l.rstrip("\n").split("\t")
        if len(c) < 5 or not c[3].isdigit() or not c[4].isdigit(): continue
        if c[2] == "region": continue   # whole-sequence header feature (MISA writes one per sequence), not a repeat
        st = c[6] if len(c) > 6 and c[6] in "+-" else "."
        yield c[0], int(c[3]) - 1, int(c[4]), c[2], st

def p_bed(fp):
    for l in opener(fp):
        if l.startswith(("#", "track", "browser")) or not l.strip(): continue
        c = re.split(r"\t| +", l.strip())
        if len(c) < 3 or not c[1].lstrip("-").isdigit() or not c[2].isdigit(): continue
        lab = c[3] if len(c) > 3 else "."
        st = c[5] if len(c) > 5 and c[5] in "+-" else "."
        yield c[0], int(c[1]), int(c[2]), lab, st

def p_rmout(fp):
    for l in opener(fp):
        c = l.split()
        if len(c) < 11 or not c[0].isdigit(): continue
        st = "-" if c[8] == "C" else "+"
        yield c[4], int(c[5]) - 1, int(c[6]), c[10], st      # label = class/family

def p_interval(fp):          # dustmasker / windowmasker: ">chr" then "a - b" (0-based, end included)
    chrom = None
    for l in opener(fp):
        if l.startswith(">"): chrom = l[1:].split()[0]; continue
        m = re.match(r"\s*(\d+)\s*-\s*(\d+)", l)
        if m and chrom: yield chrom, int(m.group(1)), int(m.group(2)) + 1, "masked", "."

def p_trfngs(fp):            # "@chr" then: start end period copies consensus ... (1-based)
    chrom = None
    for l in opener(fp):
        if l.startswith("@"): chrom = l[1:].split()[0]; continue
        c = l.split()
        if chrom and len(c) > 3 and c[0].isdigit() and c[1].isdigit():
            yield chrom, int(c[0]) - 1, int(c[1]), f"period={c[2]}", "."

def p_mreps(fp):             # "Processing sequence 'chr21'" then "from -> to : size <per.> ..."
    chrom = None
    for l in opener(fp):
        m = re.match(r"\s*Processing sequence '([^']+)'", l)
        if m: chrom = m.group(1).split()[0]; continue
        m = re.match(r"\s*(\d+)\s*->\s*(\d+)\s*:\s*\d+\s*<(\d+)>", l)
        if m and chrom: yield chrom, int(m.group(1)) - 1, int(m.group(2)), f"period={m.group(3)}", "."

def p_trash(fp):             # csv: start,end,width,seq,strand,class,region.name,seq.name (1-based)
    with opener(fp) as f:
        for r in csv.DictReader(f):
            st = r.get("strand") if r.get("strand") in ("+", "-") else "."
            yield r["seq.name"], int(r["start"]) - 1, int(r["end"]), r.get("class") or "NA", st

def p_helhdr(fp):            # ">chr1_#SUB_324065-334862 [forward] ..." ; reverse file has start>end
    for l in opener(fp):
        if not l.startswith(">"): continue
        m = re.match(r">(.+?)_#SUB_(\d+)-(\d+)\s+\[(\w+)\]", l)
        if not m: continue
        a, b = int(m.group(2)), int(m.group(3))
        yield m.group(1), min(a, b) - 1, max(a, b), "Helitron", "+" if m.group(4) == "forward" else "-"

PARSE = {"gff": p_gff, "bed": p_bed, "rmout": p_rmout, "interval": p_interval, "trfngs": p_trfngs,
         "mreps": p_mreps, "trash": p_trash, "helhdr": p_helhdr}

def convert(tool, sizes, summ):
    fmt, pat, folder = TOOLS[tool]
    d = f"{R}/{folder or tool}/{G}"
    files = sorted(glob.glob(f"{d}/{pat.format(g=G, fa=FA, fs=FS)}"))
    if not files:
        summ.append([tool, fmt, 0, 0, 0, 0, 0, 0, "", "NO INPUT FILES"]); print(f"{tool}: no input"); return
    iv = defaultdict(list); n = bad_chr = bad_rng = 0; chroms = set()
    raw = open(f"{OUTD}/{tool}.raw.bed.tmp", "w")
    for fp in files:
        for c, s, e, lab, st in PARSE[fmt](fp):
            n += 1
            if c not in sizes: bad_chr += 1; continue
            if s < 0 or e <= s or e > sizes[c]: bad_rng += 1; continue
            chroms.add(c); iv[c].append((s, e))
            raw.write(f"{c}\t{s}\t{e}\t{lab}\t.\t{st}\n")
    raw.close()
    order = sorted(sizes, key=lambda x: (len(x), x))
    os.system(f"LC_ALL=C sort -k1,1 -k2,2n -k3,3n -S 2G -T {OUTD} {OUTD}/{tool}.raw.bed.tmp > {OUTD}/{tool}.raw.bed"
              f" && rm {OUTD}/{tool}.raw.bed.tmp")
    tot = 0
    with open(f"{OUTD}/{tool}.merged.bed", "w") as m:
        for c in order:
            if c not in iv: continue
            cur_s = cur_e = None
            for s, e in sorted(iv[c]):
                if cur_e is None or s > cur_e:
                    if cur_e is not None: m.write(f"{c}\t{cur_s}\t{cur_e}\n"); tot += cur_e - cur_s
                    cur_s, cur_e = s, e
                else: cur_e = max(cur_e, e)
            if cur_e is not None: m.write(f"{c}\t{cur_s}\t{cur_e}\n"); tot += cur_e - cur_s
    gsize = sum(sizes.values())
    flag = []
    if bad_chr: flag.append(f"{bad_chr} unknown chrom")
    if bad_rng: flag.append(f"{bad_rng} out of range/inverted")
    if len(chroms) < len(sizes): flag.append(f"only {len(chroms)}/{len(sizes)} chroms")
    summ.append([tool, fmt, len(files), n, n - bad_chr - bad_rng, bad_chr, bad_rng, len(chroms),
                 f"{tot/1e6:.1f}", "; ".join(flag) or "ok"])
    print(f"{tool:22} {n:>10,} features  kept {n-bad_chr-bad_rng:>10,}  chroms {len(chroms):>2}  merged {tot/1e6:8.1f} Mb  {'; '.join(flag) or 'ok'}")
    del iv

if __name__ == "__main__":
    os.makedirs(OUTD, exist_ok=True)
    sizes = chrom_sizes()
    todo = ARGS or list(TOOLS)
    summ = []
    for t in todo:
        if t not in TOOLS: print(f"unknown tool {t}"); continue
        convert(t, sizes, summ)
    with open(f"{OUTD}/conversion_summary.tsv", "a" if ARGS else "w") as f:
        w = csv.writer(f, delimiter="\t")
        if not ARGS:
            w.writerow(["tool", "format", "files", "features", "kept", "unknown_chrom", "bad_range", "chroms", "merged_Mb", "flags"])
        w.writerows(summ)
    print(f"\nBED files and conversion_summary.tsv in {OUTD}")
