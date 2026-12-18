#!/usr/bin/env python
"""PRODUCTION generator of F2 (strong scaling of the preconditioner) from the R10 jobs
(results/R10_strong_scaling/n<NN>_pass<P>/run.log, ymir --spectral timing at a fixed probe
count) and, for panel (c), the four fixed-count builds at four nodes (K = 10 / 25 / 50 / 100).

  make_fig.py --runs 'results/R10_strong_scaling/n*_pass*' [--counts 'results/R10_strong_scaling/k*_n04'] \
              [--out strong_scaling.pdf] [--table efficiency_body.tex]

Per run log: the build phases -- probes, LG-PSF row fits (with the per-rank max / mean),
symmetrization, GLR F stage and dense stage -- from the [PENCIL], [PENCIL-GLRD] and
[PENCIL-FIT] lines; the applies -- inverse (Htilde^-1 v), forward (Htilde v), Hessian (H v)
medians -- from the [SPEC-TIMING] lines; memory from the [SPEC-TIMING] memory line and PETSc's
-memory_view.  Two passes per node count are plotted as two markers; the line joins the
minimum.  Panels: (a) build components vs nodes, (b) applies vs nodes, both log-log with
ideal-scaling guides through the smallest N; (c) build components vs probe count at four
nodes.  The table: parallel efficiency of the total build and of the inverse apply relative
to the smallest N that ran, and the max resident memory per node.
"""
import argparse, glob, os, re, sys
import numpy as np
import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
import matplotlib.ticker
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "tools"))
import stamp; stamp.install()   # LGA_STAMP banner (Makefile), no-op when unset

R = {
    "k": re.compile(r"--pencil-k (\d+)"),      # the fit probe count N (hd above = N + held-out QC probes)
    "pencil": re.compile(r"\[PENCIL\] iter 0: .*hd=(\d+) .*t=([\d.]+)/([\d.]+)/([\d.]+)s sym=([\d.]+)s"),
    "glrd": re.compile(r"\[PENCIL-GLRD\] iter 0: .*t_engine ([\d.]+)s \(F ([\d.]+)s dense ([\d.]+)s"),
    "fit": re.compile(r"\[PENCIL-FIT\] iter 0: fit wall per rank max=([\d.]+) mean=([\d.]+)"),
    "build": re.compile(r"\[TIME\] iter 0 pencil build: dt=([\d.]+) s"),
    "timing": re.compile(r"\[SPEC-TIMING\] (inverse|forward|hessian) \([^)]*\): n=(\d+)\s+mean ([\d.]+) s\s+median ([\d.]+) s\s+min ([\d.]+) s\s+max ([\d.]+) s"),
    "hkry": re.compile(r"\[SPEC-TIMING\] hessian: (\d+) Stokes Krylov iterations over (\d+) timed applies \+ 1 warm-up \(([\d.]+) per apply\)"),
    "mem": re.compile(r"\[SPEC-TIMING\] memory: max resident per rank ([\d.]+) GB, sum over (\d+) ranks ([\d.]+) GB"),
    "memview": re.compile(r"Maximum \(over computational time\) process memory:\s+total ([\d.e+]+) max ([\d.e+]+) min ([\d.e+]+)"),
    "ranks": re.compile(r"\[SPEC-TIMING\] start: (\d+) ranks"),
}


def parse(log):
    d = dict(log=log)
    for line in open(log, errors="replace"):
        for key, rx in R.items():
            m = rx.search(line)
            if not m:
                continue
            g = m.groups()
            if key == "k" and "k" not in d:
                d["k"] = int(g[0])
            elif key == "pencil":
                d.update(probes=int(g[0]), t_probes=float(g[1]), t_fit=float(g[2]), t_rest=float(g[3]), t_sym=float(g[4]))
            elif key == "glrd":
                d.update(t_engine=float(g[0]), t_F=float(g[1]), t_dense=float(g[2]))
            elif key == "fit":
                d.update(fit_max=float(g[0]), fit_mean=float(g[1]))
            elif key == "build":
                d["t_build"] = float(g[0])
            elif key == "timing":
                d["t_" + g[0] + "_median"] = float(g[3]); d["t_" + g[0] + "_min"] = float(g[4])
            elif key == "hkry":
                d["kry_per_apply"] = float(g[2])
            elif key == "mem":
                d.update(mem_max_rank=float(g[0]), mem_sum=float(g[2]))
            elif key == "memview":
                d.update(mv_total=float(g[0]), mv_max=float(g[1]))
            elif key == "ranks":
                d["ranks"] = int(g[0])
    if "ranks" in d:
        d["nodes"] = d["ranks"] / 48.0     # fractional for sub-node dev runs
    return d


COMP = [("t_probes", "probes (Hessian applies)", "#1f77b4"), ("t_fit", "LG-PSF row fits", "#d62728"),
        ("t_sym", "symmetrization", "#8c564b"), ("t_F", "GLR: F stage", "#2ca02c"), ("t_dense", "GLR: dense stage", "#9467bd")]
APPL = [("t_inverse_median", r"inverse apply $\tilde H^{-1} v$", "#d62728"), ("t_forward_median", r"forward apply $\tilde H v$", "#1f77b4"),
        ("t_hessian_median", "Hessian apply $H v$ (reference)", "k")]


def by_nodes(runs):
    out = {}
    for d in runs:
        if "nodes" in d:
            out.setdefault(d["nodes"], []).append(d)
    return dict(sorted(out.items()))


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--runs", required=True, help="glob of R10 run directories")
    ap.add_argument("--counts", default=None, help="glob of the fixed-count builds at four nodes (panel c)")
    ap.add_argument("--out", default="strong_scaling.pdf"); ap.add_argument("--table", default=None)
    ap.add_argument("--note", default="")
    a = ap.parse_args()
    runs = [parse(os.path.join(d, "run.log")) for d in sorted(glob.glob(a.runs)) if os.path.exists(os.path.join(d, "run.log"))]
    groups = by_nodes(runs)
    if not groups:
        sys.exit("no parsable runs under " + a.runs)
    N = np.array(list(groups))
    ncol = 3 if a.counts else 2
    fig, axs = plt.subplots(1, ncol, figsize=(4.2 * ncol, 4.0))
    for ax, comps, title in [(axs[0], COMP, "(a) build components"), (axs[1], APPL, "(b) single-vector applies")]:
        for key, lab, c in comps:
            ys = [[d[key] for d in groups[n] if key in d] for n in N]
            ok = [i for i, y in enumerate(ys) if y]
            if not ok:
                continue
            for i in ok:
                ax.loglog([N[i]] * len(ys[i]), ys[i], ls="", marker="o", ms=3, color=c, alpha=0.6)
            ymin = np.array([min(ys[i]) for i in ok]); nn = N[ok]
            ax.loglog(nn, ymin, color=c, lw=1.5, label=lab)
            ax.loglog(nn, ymin[0] * nn[0] / nn, color=c, lw=0.8, ls="--", alpha=0.5)
        ax.set_xlabel("nodes (48 ranks each)", fontsize=9); ax.set_ylabel("wall [s]", fontsize=9)
        ax.xaxis.set_minor_formatter(matplotlib.ticker.NullFormatter())
        ax.set_xticks(N); ax.set_xticklabels(["%g" % n for n in N], fontsize=8)
        ax.set_title(title, fontsize=10); ax.grid(True, which="both", alpha=0.25); ax.legend(fontsize=7)
    if a.counts:
        cr = [parse(os.path.join(d, "run.log")) for d in sorted(glob.glob(a.counts)) if os.path.exists(os.path.join(d, "run.log"))]
        cr = sorted([d for d in cr if "probes" in d], key=lambda d: d["probes"])
        ks = np.array([d.get("k", d["probes"]) for d in cr])
        for key, lab, c in COMP:
            ys = np.array([d.get(key, np.nan) for d in cr])
            axs[2].loglog(ks, ys, marker="o", ms=3, color=c, lw=1.5, label=lab)
        axs[2].xaxis.set_minor_formatter(matplotlib.ticker.NullFormatter())
        axs[2].set_xlabel("probes N (each build also applies 5 held-out QC probes)", fontsize=9); axs[2].set_ylabel("wall [s]", fontsize=9)
        axs[2].set_xticks(ks); axs[2].set_xticklabels([str(k) for k in ks], fontsize=8)
        axs[2].set_title("(c) build components vs probe count, 4 nodes", fontsize=10)
        axs[2].grid(True, which="both", alpha=0.25); axs[2].legend(fontsize=7)
    if a.note:
        fig.suptitle(a.note, color="red", fontsize=10)
    fig.tight_layout()
    fig.savefig(a.out, dpi=150); fig.savefig(os.path.splitext(a.out)[0] + ".png", dpi=110)
    print("wrote", a.out)
    # the table
    n0 = N[0]
    ref_build = min(d.get("t_build", np.inf) for d in groups[n0]); ref_inv = min(d.get("t_inverse_median", np.inf) for d in groups[n0])
    rows = []
    for n in N:
        tb = min(d.get("t_build", np.inf) for d in groups[n]); ti = min(d.get("t_inverse_median", np.inf) for d in groups[n])
        mem = max(d.get("mv_max", d.get("mem_max_rank", 0.0) * 1e9) for d in groups[n])   # bytes per rank
        rows.append((n, tb, ref_build * n0 / (tb * n) if np.isfinite(tb) else np.nan, ti, ref_inv * n0 / (ti * n) if np.isfinite(ti) else np.nan, mem * 48 / 1e9))
    out = [r"\begin{tabular}{r|rr|rr|r}", r"nodes & build [s] & eff. & inverse apply [s] & eff. & max memory / node [GB] \\ \hline"]
    for n, tb, eb, ti, ei, mem in rows:
        out.append("%g & %.0f & %.2f & %.3f & %.2f & %.0f \\\\" % (n, tb, eb, ti, ei, mem))
    out.append(r"\end{tabular}")
    if a.table:
        open(a.table, "w").write("\n".join(out) + "\n"); print("wrote", a.table)
    for r_ in rows:
        print("nodes %5g: build %8.1f s (eff %.2f)  inverse %.4f s (eff %.2f)  mem/node %.1f GB" % r_)


if __name__ == "__main__":
    main()
