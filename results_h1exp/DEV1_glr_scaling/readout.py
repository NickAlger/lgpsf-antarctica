#!/usr/bin/env python3
"""DEV1 read-out: the GLR build breakdown ([PENCIL-GLRD-TIME]) against the node count.

For each region: the max over ranks (the time the build waits for), averaged over the two
passes; speedup and parallel efficiency relative to 8 nodes; max/mean (load imbalance); bytes
and calls per rank.  Usage: python3 readout.py  (from this folder, after sync)."""
import glob, os, re, collections

HERE = os.path.dirname(os.path.abspath(__file__))
row_re = re.compile(r"\[PENCIL-GLRD-TIME\] iter 0 step 1 row (\S+)\s+max\s+(\S+) mean\s+(\S+) bytes (\S+) calls (\S+)")
hdr_re = re.compile(r"\[PENCIL-GLRD-TIME\] iter 0 step 1 ell (\d+): total max (\S+) mean (\S+) s \| mem MB range (\S+) T (\S+) eig (\S+) \| nloc max (\S+) mean (\S+) \| nnzB max (\S+) mean (\S+)")

runs = collections.defaultdict(list)          # nodes -> [ {region: (max, mean, bytes, calls)}, hdr ]
for d in sorted(glob.glob(os.path.join(HERE, "n??_p?"))):
    nodes = int(os.path.basename(d)[1:3])
    rows, hdr = {}, None
    for line in open(os.path.join(d, "run.log"), errors="replace"):
        m = row_re.search(line)
        if m: rows[m.group(1)] = tuple(float(x) for x in m.groups()[1:])
        m = hdr_re.search(line)
        if m: hdr = [float(x) for x in m.groups()]
    runs[nodes].append((rows, hdr))

N = sorted(runs)
regions = list(runs[N[0]][0][0].keys())
avg = lambda xs: sum(xs) / len(xs)
tmax = {n: {r: avg([rr[0][r][0] for rr in runs[n]]) for r in regions} for n in N}
tmean = {n: {r: avg([rr[0][r][1] for rr in runs[n]]) for r in regions} for n in N}
tot = {n: avg([rr[1][1] for rr in runs[n]]) for n in N}
n0 = N[0]

print("GLR build, one-shot ell 22000, time = max over ranks (s), mean of %s passes" % "/".join(str(len(runs[n])) for n in N))
print("%-11s" % "region" + "".join("%9d" % n for n in N) + "   speedup %d->%d  eff   | max/mean at %d, %d" % (n0, N[-1], n0, N[-1]))
for r in regions + ["TOTAL"]:
    t = [tot[n] if r == "TOTAL" else tmax[n][r] for n in N]
    if max(t) < 0.05: continue
    sp = t[0] / t[-1] if t[-1] > 0 else float("nan")
    eff = sp / (N[-1] / n0)
    imb = "" if r == "TOTAL" else "  %5.2f  %5.2f" % (tmax[n0][r] / max(tmean[n0][r], 1e-12), tmax[N[-1]][r] / max(tmean[N[-1]][r], 1e-12))
    print("%-11s" % r + "".join("%9.1f" % x for x in t) + "   %6.2f        %4.2f  |%s" % (sp, eff, imb))
print("\nper-rank bytes / calls (pass 1):")
for r in ["orth_red", "t_red", "zs_exch", "matvec"]:
    print("%-11s" % r + "".join("  %9.3g/%-6.0f" % (runs[n][0][0][r][2], runs[n][0][0][r][3]) for n in N))
print("\nheader (pass 1): nodes  nloc max/mean  nnzB max/mean (ratio)  mem MB range/T/eig")
for n in N:
    h = runs[n][0][1]
    print("  %3d   %6.0f/%-7.1f %9.0f/%-9.0f (%5.1f)   %5.0f/%5.0f/%5.0f" % (n, h[6], h[7], h[8], h[9], h[8] / h[9], h[3], h[4], h[5]))
