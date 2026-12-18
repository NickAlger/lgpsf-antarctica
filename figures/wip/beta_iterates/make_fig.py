#!/usr/bin/env python
"""Prototype: beta iterates at gradient milestones.  Top row: log10 of the basal drag
coefficient [Pa s/m] at iteration 0 and at the first iterate with rel_g below each
threshold, then the MAP.  Bottom row: the change since the previous column, in decades.

Usage: make_fig.py --log RUN.log --bank BETA.petsc [--mesh results/common/mesh/albmap75_basal.npz]
                   [--thresholds 1e-1,1e-2,1e-3,1e-4,1e-5] [--out beta_iterates.pdf]
                   [--law exp|atan]   (default: the law from the bank's run manifest)
"""
import argparse, glob, os, re, sys
import numpy as np
import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
import os, sys
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools")); sys.path.insert(0, ROOT)
import stamp; stamp.install()   # LGA_STAMP banner (Makefile), no-op when unset
import basalmesh
from plot_beta_iterates import read_vec, stored_to_log10_si
from beta_law import add_law_args, resolve_law

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--log", required=True); ap.add_argument("--bank", required=True)
    ap.add_argument("--mesh", default=basalmesh.DEFAULT)
    ap.add_argument("--thresholds", default="1e-1,1e-2,1e-3,1e-4,1e-5")
    ap.add_argument("--by", choices=["grad", "cost"], default="grad", help="milestones on rel_g or on the cost gap J - J*")
    ap.add_argument("--out", default="beta_iterates.pdf")
    ap.add_argument("--log-range", type=float, nargs=2, default=(8.5, 13.8))
    ap.add_argument("--diff-max", type=float, default=1.0)
    ap.add_argument("--iters", default=None, help="explicit columns K,K,... (2026-11-02: the REG run at the LGPSF figure's iterations); "
                    "replaces --thresholds")
    ap.add_argument("--jstar", type=float, default=None, help="J* for the labels (default: the run's lowest cost); e.g. the LGPSF MAP's "
                    "for the REG run, whose own lowest cost is far from it")
    ap.add_argument("--title", default=None, help="a line above the figure")
    ap.add_argument("--compare-bank", default=None, help="a third row: this run minus that run's bank at the same k (its final bank "
                    "past its last iterate), e.g. REG minus LGPSF")
    ap.add_argument("--compare-label", default="LGPSF")
    add_law_args(ap)
    a = ap.parse_args()
    law = resolve_law(a, a.bank)
    g = [float(m.group(1)) for m in re.finditer(r"Gradient norm: ([\d.e+-]+)", open(a.log, errors="replace").read())]
    g0 = g[0]; n = len(g) - 1
    J = [float(m.group(1)) for m in re.finditer(r"Optimization cost functional ([\d.e+-]+)", open(a.log, errors="replace").read())]
    Jstar = min(J) if a.jstar is None else a.jstar
    cols = [(0, r"$k=0$")]
    for thr in ([] if a.iters else [float(t) for t in a.thresholds.split(",")]):
        if a.by == "grad":
            k = next((i for i, x in enumerate(g) if x / g0 < thr), None)
            lab = r"$k=%d$  ($\|\mathbf{g}\|/\|\mathbf{g}_0\| < 10^{%d}$)" % (k or 0, round(np.log10(thr)))
        else:
            k = next((i for i, x in enumerate(J) if x - Jstar < thr), None)
            e = np.log10(thr)
            lab = r"$k=%d$  ($J - J^* < 10^{%s}$)" % (k or 0, ("%d" % round(e)) if abs(e - round(e)) < 1e-9 else ("%.1f" % e))
        if k is None or k >= n or any(k == c[0] for c in cols): continue
        cols.append((k, lab))
    if a.iters:
        cols = []
        for k in [int(v) for v in a.iters.split(",")]:
            if k > n: sys.exit("--iters %d: the run has %d iterations" % (k, n))
            gap = J[k] - Jstar if k < len(J) else float("nan")
            cols.append((k, r"$k=%d$  ($J - J^*$ = %.3g)" % (k, gap)))
    else:
        cols.append((n, r"MAP ($k=%d$)" % n))
    x, y, tri, _ = basalmesh.load(a.mesh)
    def beta(k):
        f = a.bank if k == n and not os.path.exists("%s.it%02d" % (a.bank, k)) else "%s.it%02d" % (a.bank, k)
        return stored_to_log10_si(read_vec(f, x.size), *law)
    fields = [beta(k) for k, _ in cols]
    ref = fields[-1]
    nc = len(cols)
    nr = 3 if a.compare_bank else 2
    fig, axs = plt.subplots(nr, nc, figsize=(2.9 * nc, 2.9 * nr))
    def other(k):
        f = "%s.it%02d" % (a.compare_bank, k)
        if os.path.exists(f):
            return stored_to_log10_si(read_vec(f, x.size), *law), "k=%d" % k
        return stored_to_log10_si(read_vec(a.compare_bank, x.size), *law), "MAP"
    for j, ((k, title), f) in enumerate(zip(cols, fields)):
        ax = axs[0, j]
        pc0 = ax.tripcolor(tri, f, vmin=a.log_range[0], vmax=a.log_range[1], cmap="viridis", shading="gouraud", rasterized=True)
        ax.set_title(title, fontsize=8)
        ax = axs[1, j]
        if j > 0:                      # change since the previous column
            d = f - fields[j - 1]
            pc1 = ax.tripcolor(tri, d, vmin=-a.diff_max, vmax=a.diff_max, cmap="RdBu_r", shading="gouraud", rasterized=True)
            ax.set_title(r"$k=%d \to %d$:  $|d| > 0.1$ dec on %.0f%% of nodes" % (cols[j - 1][0], k, 100 * (np.abs(d) > 0.1).mean()), fontsize=8)
        else:
            ax.axis("off")
        if a.compare_bank:
            o, olab = other(k); d = f - o
            pc2 = axs[2, j].tripcolor(tri, d, vmin=-a.diff_max, vmax=a.diff_max, cmap="PuOr_r", shading="gouraud", rasterized=True)
            axs[2, j].set_title(r"minus %s at %s:  $|d| > 0.1$ dec on %.0f%%" % (a.compare_label, olab, 100 * (np.abs(d) > 0.1).mean()), fontsize=8)
    for ax in axs.ravel():
        ax.set_aspect("equal"); ax.set_xticks([]); ax.set_yticks([])
    for ax in axs[:, :].ravel():
        if ax.axison: 
            for s in ax.spines.values(): s.set_visible(False)
    fig.subplots_adjust(left=0.01, right=0.92, top=0.93, bottom=0.02, wspace=0.03, hspace=0.12)
    cb = fig.colorbar(pc0, ax=axs[0, :].tolist(), fraction=0.02, pad=0.01)
    cb.set_label(r"$\log_{10}$ basal drag coefficient [Pa s/m]", fontsize=8); cb.ax.tick_params(labelsize=7)
    cb = fig.colorbar(pc1, ax=axs[1, :].tolist(), fraction=0.02, pad=0.01)
    cb.set_label("change since the previous column  [decades]", fontsize=8); cb.ax.tick_params(labelsize=7)
    if a.compare_bank:
        cb = fig.colorbar(pc2, ax=axs[2, :].tolist(), fraction=0.02, pad=0.01)
        cb.set_label("this run minus %s  [decades]" % a.compare_label, fontsize=8); cb.ax.tick_params(labelsize=7)
    if a.title:
        fig.suptitle(a.title, fontsize=10)
    fig.savefig(a.out, dpi=150)
    print("columns:", [c[0] for c in cols])
    for j, ((k, _), f) in enumerate(zip(cols, fields)):
        d = f - (fields[j - 1] if j else ref)
        print("  it%02d  rel_g %.2e  |d|>0.1 dec: %.1f%%  |d|>1 dec: %.1f%%  max %.2f" % (k, g[k] / g0, 100 * (np.abs(d) > 0.1).mean(), 100 * (np.abs(d) > 1).mean(), np.abs(d).max()))

if __name__ == "__main__":
    main()
