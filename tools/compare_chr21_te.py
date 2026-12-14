#!/usr/bin/env python3
"""
Sanity check of TE annotations on CHM13 chr21: HiTE (chr21 validation run) next to the RepeatMasker runs
we already have, all compared with the T2T truth annotation (Hoyt et al. RepeatMasker 2022Apr14).
Counts base pairs; no external packages. CHM13 only. Run:
    BASE=/path/to/benchmark python3 tools/compare_chr21_te.py
"""
import glob, os, re

BASE = os.environ.get("BASE", "/data/rkalendar/benchmark2")   # CHM13-specific sanity check (chr21); set BASE for another machine
CHR = "chr21"
TE = ("LINE", "SINE", "LTR", "DNA", "RC", "Retroposon")
CLASSES = TE + ("Satellite", "Simple_repeat", "Low_complexity", "Unknown")

def merge(iv):
    iv = sorted(iv); out = []
    for s, e in iv:
        if e <= s: continue
        if out and s <= out[-1][1]: out[-1][1] = max(out[-1][1], e)
        else: out.append([s, e])
    return out

def size(m): return sum(e - s for s, e in m)

def inter(a, b):
    i = j = t = 0
    while i < len(a) and j < len(b):
        s, e = max(a[i][0], b[j][0]), min(a[i][1], b[j][1])
        if e > s: t += e - s
        if a[i][1] < b[j][1]: i += 1
        else: j += 1
    return t

def top(c):
    c = c.split("/")[0].rstrip("?")
    if c in ("DNA",): return "DNA"
    return c

def read_out(path, seq=CHR):            # RepeatMasker .out: 1-based, end included; class/family in column 11
    by = {}
    for line in open(path):
        p = line.split()
        if len(p) < 11 or not p[0].isdigit() or p[4] != seq: continue
        by.setdefault(top(p[10]), []).append((int(p[5]) - 1, int(p[6])))
    return {k: merge(v) for k, v in by.items()}

def read_gff(path, seq=CHR):            # fallback when no .out: GFF, 1-based; class from attributes if present
    by = {}
    for line in open(path):
        if line.startswith("#"): continue
        p = line.rstrip("\n").split("\t")
        if len(p) < 9 or p[0] != seq: continue
        m = re.search(r"(?:Classification|class|Class)=([^;]+)", p[8])
        c = top(m.group(1)) if m else "unclassified"
        by.setdefault(c, []).append((int(p[3]) - 1, int(p[4])))
    return {k: merge(v) for k, v in by.items()}

# ---- truth (T2T RepeatMasker annotation, BED 0-based) ----
truth = {}
for line in open(f"{BASE}/truth/chm13/chm13v2.0_RepeatMasker_4.1.2p1.2022Apr14.bed"):
    p = line.split("\t")
    if p[0] != CHR: continue
    truth.setdefault(top(p[6]), []).append((int(p[1]), int(p[2])))
truth = {k: merge(v) for k, v in truth.items()}
truth_te = merge([iv for k in TE for iv in truth.get(k, [])])
truth_all = merge([iv for v in truth.values() for iv in v])

# ---- tools ----
tools = {}
f = f"{BASE}/runs/repeatmasker_dfam/chm13/{CHR}/{CHR}.fa.out"
if os.path.exists(f): tools["RepeatMasker+Dfam (reference)"] = read_out(f)
f = f"{BASE}/runs/repeatmasker_rmod2lib/chm13/{CHR}/{CHR}.fa.out"
if os.path.exists(f): tools["RepeatModeler2 library"] = read_out(f)
outs = glob.glob(f"{BASE}/runs/hite/{CHR}/out/*.out")
gffs = glob.glob(f"{BASE}/runs/hite/{CHR}/out/*.gff")
if outs: tools["HiTE"] = read_out(outs[0]); hite_src = outs[0]
elif gffs: tools["HiTE"] = read_gff(gffs[0]); hite_src = gffs[0]
else: hite_src = None

L = 45090682
print(f"chr21 length {L:,} bp | truth: any repeat {size(truth_all):,} bp ({size(truth_all)/L:.1%}), TEs {size(truth_te):,} bp ({size(truth_te)/L:.1%})")
print(f"HiTE input: {hite_src}\n")

print(f"{'tool':32s} {'called':>11s} {'% chr21':>8s} {'in truth':>9s} {'TE recall':>10s}")
for name, by in tools.items():
    allm = merge([iv for v in by.values() for iv in v])
    print(f"{name:32s} {size(allm):>11,} {size(allm)/L:>8.1%} {inter(allm, truth_all)/max(1,size(allm)):>9.1%} {inter(allm, truth_te)/size(truth_te):>10.1%}")

print("\nRecall of each truth class (share of its bp covered by any call of the tool):")
print(f"{'class':16s} {'truth bp':>11s} " + " ".join(f"{n[:14]:>15s}" for n in tools))
for c in CLASSES:
    t = truth.get(c, [])
    if not t: continue
    row = []
    for by in tools.values():
        allm = merge([iv for v in by.values() for iv in v])
        row.append(f"{inter(allm, t)/size(t):>15.1%}")
    print(f"{c:16s} {size(t):>11,} " + " ".join(row))

if "HiTE" in tools:
    print("\nHiTE: bp per HiTE class, and share of it inside the truth class of the same name:")
    for c, m in sorted(tools["HiTE"].items(), key=lambda kv: -size(kv[1])):
        same = inter(m, truth.get(c, []))
        print(f"  {c:16s} {size(m):>11,} bp   same class in truth: {same/max(1,size(m)):.1%}")
