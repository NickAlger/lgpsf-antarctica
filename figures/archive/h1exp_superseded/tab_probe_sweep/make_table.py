#!/usr/bin/env python
"""The probe-count sweep at the adopted gamma's MAP, from [PENCIL-SWEEP] lines (2026-10-28, prototype for collaborators):
qcE / nnz / fitted rows at each probe count for every run directory given, one column group per run.

  make_table.py --run LABEL=DIR [--run LABEL=DIR ...] [--out probe_sweep_body.tex]

R4c (results_h1exp/R4_area/albmap40*: 100 held-out probes) and the FR repeats (R11_rowfit/fr_*_sweep_V4: 50 held out;
fr_a and fr_b share a probe seed, fr_c has another, D6).  The last row is the spread of qcE over the FR runs."""
import argparse, os, re
ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
ap.add_argument("--run", action="append", required=True); ap.add_argument("--out", default="probe_sweep_body.tex")
a = ap.parse_args()
runs = []
for spec in a.run:
    lab, d = spec.split("=", 1); rows = {}
    for l in open(os.path.join(d, "run.log"), errors="replace"):
        m = re.search(r"\[PENCIL-SWEEP\] k=(\d+) \(\+(\d+) held out\): qcE=([0-9.]+) qcM=([0-9.]+) nnz=(\d+) fit=(\d+) fallback=(\d+)", l)
        if m: rows[int(m.group(1))] = dict(ho=int(m.group(2)), qcE=float(m.group(3)), nnz=int(m.group(5)), fit=int(m.group(6)), fb=int(m.group(7)))
    runs.append((lab, rows))
ks = sorted(set(k for _, r in runs for k in r))
out = [r"\begin{tabular}{r|" + "rrr|" * (len(runs) - 1) + "rrr}",
       r"probes & " + " & ".join(r"\multicolumn{3}{c%s}{%s (%d held out)}" % ("|" if i < len(runs) - 1 else "", lab, next(iter(r.values()))["ho"]) for i, (lab, r) in enumerate(runs)) + r" \\",
       " & " + " & ".join(["qc$_E$ & nnz [$10^6$] & fitted \\%"] * len(runs)) + r" \\ \hline"]
for k in ks:
    cells = []
    for _, r in runs:
        e = r.get(k)
        cells += ["---"] * 3 if e is None else ["%.4f" % e["qcE"], "%.0f" % (e["nnz"] / 1e6), "%.1f" % (100.0 * e["fit"] / (e["fit"] + e["fb"]))]
    out.append("%d & %s \\\\" % (k, " & ".join(cells)))
out.append(r"\end{tabular}")
open(a.out, "w").write("\n".join(out) + "\n")
for k in ks:
    print("k=%3d " % k + "  ".join("%s %.4f" % (lab, r[k]["qcE"]) for lab, r in runs if k in r))
print("wrote", a.out)
