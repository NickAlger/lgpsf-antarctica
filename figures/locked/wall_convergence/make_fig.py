#!/usr/bin/env python
"""Prototype: convergence vs WALL CLOCK for several ant_map_solve runs, three panels:
(a) ||g|| vs wall, (b) J - J* vs wall, and, with --table, the wall-clock breakdown as a LaTeX table body.

Usage: make_fig.py --group LABEL=LOG [--group ...] [--out fig.pdf] [--xmax HOURS]

The x axis is truncated at --xmax (default 1.25 x the longest LGPSF run); a run that
continues past it is annotated at its exit point with its final value.

Checkpoints: (t at the start of iteration k, ||g_k||, J_k) and the final state.  Markers:
square = pencil build (always from the GN Hessian, --pencil-build-gn 1), open circle =
GN -> full Hessian switch.  J* = the lowest cost any run reached.
"""
import argparse, os, sys, re
import numpy as np
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import os, sys
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools")); sys.path.insert(0, ROOT)
import stamp; stamp.install()   # LGA_STAMP banner (Makefile), no-op when unset
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import tikz_out
import diag_tables as dt

GLRD = re.compile(r"\[PENCIL-GLRD\] iter (\d+): .* t_engine ([\d.]+)s \(F ([\d.]+)s dense ([\d.]+)s\)")
PENC = re.compile(r"\[PENCIL\] iter (\d+): .* t=([\d.]+)/([\d.]+)/([\d.]+)s sym=([\d.]+)s")

def load(path):
    d = dt.parse_any(path, exclude_instrument=True)   # a single log, or 'seg1.log+seg2.log+...' (R3)
    n = max(d["time"]) + 1
    pts, builds, switch, ks = [], [], None, []
    for k in range(n):
        t = d["time"][k].get("start")
        if t is None or k >= len(d["grads"]) or k >= len(d["costs"]) or not d["costs"][k]:
            continue
        pts.append((t[1], d["grads"][k], d["costs"][k][0])); ks.append(k)
        if k in d["builds"]:
            builds.append((len(pts) - 1, "full" if d["builds"][k]["full"] else "GN"))
        if switch is None and dt.stage_of(d, k) == 3:
            switch = len(pts) - 1
    done = d["done"] if d["done"] else d["t_last"]
    if d["foot"] is not None and len(d["grads"]) > n:
        pts.append((done, d["grads"][n], d["costs"][n][0])); ks.append(n)
    # the Newton step's directional derivative g^T p per iteration ("search/descent inner product"): near the minimum a
    # full step lowers J by ~ |g^T p| / 2, which estimates J - J* where the printed cost no longer resolves it (2026-10-29;
    # checked where it does: rep3's iterations 26 and 27, 0.0123 vs 0.012 and 0.0026 vs 0.003).  Single logs only.
    gtp = {}
    if "+" not in path:
        it = None
        with open(path, errors="replace") as f:
            for line in f:
                m = re.search(r"Optimization iter (\d+),", line)
                if m: it = int(m.group(1)); continue
                m = re.search(r"search/descent inner product ([-\d.e+]+)", line)
                if m and it is not None: gtp[it] = abs(float(m.group(1)))
    ph = dict(build=0., solve=0., ls=0.)
    for k in d["time"]:
        ph["build"] += d["time"][k].get("pencil build", (0,))[0] or 0
        ph["solve"] += d["time"][k].get("Hessian solve", (0,))[0] or 0
        ph["ls"] += d["time"][k].get("line search + gradient", (0,))[0] or 0
    F = probe = fit = 0.
    for seg in path.split("+"):
        with open(seg, errors="replace") as f:
            for line in f:
                m = GLRD.search(line)
                if m: F += float(m.group(3))
                m = PENC.search(line)
                if m: probe += float(m.group(2)); fit += float(m.group(3))
    comp = [("probes", probe), ("PSF fit", fit), ("GLR", F), ("build, rest", ph["build"] - probe - fit - F),
            ("Hessian solves", ph["solve"]), ("line search + gradient", ph["ls"]),
            ("other", done - ph["build"] - ph["solve"] - ph["ls"])]
    return dict(pts=np.array(pts), builds=builds, switch=switch, done=done, comp=comp, ks=ks, gtp=gtp,
                converged=dt.met_rtol(d))

def estimate_gap(r):
    """J_k - J* for each point from the Newton steps: (1/2) sum_{j >= k} |g_j^T p_j|, the last iterate's own term (no step is
    taken from it) extrapolated as the previous one times (|g_k| / |g_{k-1}|)^2.  NaN where a term is missing."""
    ks, g, gtp = r["ks"], r["pts"][:, 1], r["gtp"]
    terms = []
    for idx, k in enumerate(ks):
        if k in gtp:
            terms.append(0.5 * gtp[k])
        elif idx == len(ks) - 1 and idx > 0 and ks[idx - 1] in gtp:
            terms.append(0.5 * gtp[ks[idx - 1]] * (g[idx] / g[idx - 1]) ** 2)
        else:
            terms.append(np.nan)
    terms = np.array(terms)
    return np.array([terms[i:].sum() for i in range(len(terms))])


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--group", action="append", required=True)
    ap.add_argument("--out", default="wall_convergence.pdf")
    ap.add_argument("--xmax", type=float, default=None)
    ap.add_argument("--table", default=None, help="write the wall-breakdown table body (LaTeX) here")
    ap.add_argument("--jfull", action="append", default=[],
                    help="LABEL=DIR: R12's full-precision costs for that run (DIR/it<NN>_prod/run.log, [COST-FULL]); they replace "
                         "the printed J at those iterates, and J* becomes the lowest of them.  R12 must run at the Newton "
                         "runs' rank count (J at a fixed beta depends on it: a known property of the solver, not a bug)")
    ap.add_argument("--tikz", default=None, help="also write the figure as pgfplots code (a standalone tikzpicture to \\input)")
    ap.add_argument("--colors", default=None, help="comma-separated matplotlib colours, one per --group in order")
    ap.add_argument("--last-estimate", action="store_true",
                    help="with --jfull: the last iterate of each run drawn from the Newton-step estimate (open circle, dotted), not from J - J*")
    a = ap.parse_args()
    jfull = {}
    for spec in a.jfull:
        lab, d = spec.split("=", 1); jfull[lab] = {}
        for sub in sorted(os.listdir(d)):
            m = re.match(r"it(\d+)_prod$", sub)
            log = os.path.join(d, sub, "run.log")
            if m and os.path.exists(log):
                for line in open(log, errors="replace"):
                    mm = re.search(r"\[COST-FULL\] J ([-\d.e+]+)", line)
                    if mm: jfull[lab][int(m.group(1))] = float(mm.group(1)); break
    runs = []
    for g in a.group:
        lab, path = g.split("=", 1)
        runs.append((lab, load(path)))
    Jstar = min(r["pts"][:, 2].min() for _, r in runs)
    if jfull:
        Jstar = min(v for d in jfull.values() for v in d.values())   # the lowest cost evaluated to 17 digits
    # the cost is printed to 7 significant digits (%e with 6 decimals): J - J* below one step of the last digit is not
    # resolved and reads as 0 -- off a log axis.  Such points are drawn AT that floor, open and dotted (2026-10-29: the
    # J - J* curve used to drop off at 5.35 h while the |g| panel ran on to 6.16 h).
    Jres = 10.0 ** (np.floor(np.log10(abs(Jstar))) - 6)
    xmax = a.xmax or 1.25 * max(r["done"] for lab, r in runs if lab.startswith("LGPSF")) / 3600.
    colors = ["#1f77b4", "#2ca02c", "#a05a3c", "#9467bd", "#d62728"]
    if a.colors:
        colors = a.colors.split(",")   # one per --group, in order (2026-11-02: REG black)
    fig, (ax, bx) = plt.subplots(1, 2, figsize=(11, 4.8))
    ax, bx = tikz_out.Rec(ax), tikz_out.Rec(bx)          # record every primitive for --tikz
    for i, (lab, r) in enumerate(runs):
        t = r["pts"][:, 0] / 3600.
        for axis, col in ((ax, 1), (bx, 2)):
            y = r["pts"][:, col] - (Jstar if col == 2 else 0)
            full = np.array([col == 2 and k in jfull.get(lab, {}) for k in r["ks"]])
            if full.any():
                y = y.astype(float).copy()
                y[full] = [jfull[lab][k] - Jstar for k, f in zip(r["ks"], full) if f]
                last = len(y) - 1
                if a.last_estimate and full[last]:
                    # the last iterate (2026-11-02, Nick): J* is only a proxy (the reference run's last value), so J - J* there
                    # is not trusted; draw the Newton-step estimate instead -- open circle, dotted last segment -- which also
                    # gives the reference run its last point
                    est = estimate_gap(r)[last]
                    y[last] = est if np.isfinite(est) else np.nan
                    full = full.copy(); full[last] = False
                y[full & (y <= 0)] = np.nan               # J* itself: off a log axis
                pre = ~full
                pre[last] = pre[last] and not a.last_estimate
                axis.semilogy(t[pre], y[pre], "-", color=colors[i], lw=1.4, label=lab, marker=".", ms=4)
                j0 = int(np.argmax(full)); seg = slice(max(j0 - 1, 0), last if a.last_estimate else None)
                axis.semilogy(t[seg], y[seg], "-", color=colors[i], lw=1.4)
                axis.plot(t[full], y[full], "D", color=colors[i], ms=4, zorder=4)
                if a.last_estimate:
                    axis.semilogy(t[last - 1:last + 1], y[last - 1:last + 1], ":", color=colors[i], lw=1.4)
                    axis.plot(t[last], y[last], "o", mfc="white", mec=colors[i], ms=5, zorder=5)
            elif col == 2 and (y < Jres).any():
                low = y < Jres
                est = estimate_gap(r)
                ok = low & np.isfinite(est)
                y = np.where(ok, est, np.where(low, Jres, y))   # no estimate (no g^T p): at the resolution floor
                first = int(np.argmax(low))
                axis.semilogy(t[:first + 1], y[:first + 1], "-", color=colors[i], lw=1.4, label=lab, marker=".", ms=4)
                axis.semilogy(t[first:], y[first:], ":", color=colors[i], lw=1.4)
                axis.plot(t[low], y[low], "o", mfc="none", mec=colors[i], ms=4, zorder=4)
            else:
                axis.semilogy(t, y, "-", color=colors[i], lw=1.4, label=lab, marker=".", ms=4)
            for j, kind in r["builds"]:      # every build is from the GN Hessian (--pencil-build-gn 1)
                axis.plot(t[j], y[j], "s", color=colors[i], ms=6, mec="k", mew=0.5, zorder=5)
            if r["switch"] is not None:
                axis.plot(t[r["switch"]], y[r["switch"]], "o", mfc="none", mec=colors[i], ms=11, mew=1.5, zorder=6)
            if t[-1] > xmax:
                yexit = np.exp(np.interp(xmax, t, np.log(y)))
                axis.text(0.985 * xmax, yexit / 1.6, "%s continues to %.0f h,\nreaching %.1e" % (lab, t[-1], y[-1]),
                          ha="right", va="top", fontsize=8, color=colors[i])
    for axis, yl in ((ax, r"$\|\mathbf{g}\|$"), (bx, r"$J - J^*$")):
        axis.set_xlim(0, xmax); axis.set_xlabel("wall time [h]"); axis.set_ylabel(yl)
        axis.grid(True, which="both", alpha=0.3)
    ax.legend(fontsize=8, loc="lower left")
    # legend for the markers
    from matplotlib.lines import Line2D
    h = [Line2D([], [], marker="s", color="gray", ls="", mec="k", ms=6, label="build"),
         Line2D([], [], marker="o", color="gray", ls="", mfc="none", ms=10, mew=1.5, label=r"GN $\to$ full-Hessian switch"),
         Line2D([], [], marker="o", color="gray", ls=":", mfc="none", ms=4,
                label=r"$J - J^*$ below the printed precision (%.0e): $\frac{1}{2}\sum_{j \geq k} |g_j^T p_j|$" % Jres)]
    if jfull:
        h[-1] = Line2D([], [], marker="D", color="gray", ls="-", ms=4, label=r"$J$ evaluated to 17 digits")
        if a.last_estimate:
            h.append(Line2D([], [], marker="o", color="gray", ls=":", mfc="white", ms=5,
                            label=r"last iterate: $\frac{1}{2}|g^T p|$ estimate"))
        print("J* = %.17e (%s's last iterate)" % min(((min(d.values()), l) for l, d in jfull.items())))
    marker_handles = h   # drawn under BOTH panels, one row, after tight_layout (2026-11-02, Nick)
    # the breakdown table (LaTeX body): rows = components, columns = runs, hours (%)
    if a.table:
        # the table's columns: the preconditioned runs first, REG last (2026-11-02); the plot keeps the given order (colours)
        runs = [x for x in runs if not x[0].startswith("REG")] + [x for x in runs if x[0].startswith("REG")]
        names = [c[0] for c in runs[0][1]["comp"]]
        # 4 pt column padding and none outside (2026-11-02): the body fits JCP's 390 pt in \footnotesize as copied
        lines = [r"{\setlength{\tabcolsep}{4pt}\begin{tabular}{@{}l" + " r" * len(runs) + "@{}}", r"\hline",
                 " & " + " & ".join(lab for lab, _ in runs) + r" \\", r"\hline"]
        pretty = {"probes": "build: Hessian probes", "PSF fit": "build: LG-PSF row fits",   # "build", not "pencil build" (2026-11-02, Nick)
                  "GLR": "build: GLR stage", "build, rest": "build: rest",
                  "Hessian solves": "Newton solves", "line search + gradient": "line search + gradient",
                  "other": "other"}   # other = setup and the initial state solve (in the caption)
        for name in names:
            cells = []
            for _, r in runs:
                v = dict(r["comp"])[name] / 3600.
                cells.append("---" if v < 1e-3 else "%.1f h (%.0f\\%%)" % (v, 100 * v / (r["done"] / 3600.)))
            lines.append(pretty[name] + " & " + " & ".join(cells) + r" \\")
        lines.append(r"\hline")
        lines.append("builds & " + " & ".join("%d" % len(r["builds"]) for _, r in runs) + r" \\")
        lines.append("total & " + " & ".join("%.1f h%s" % (r["done"] / 3600., "" if r["converged"] else " (budget)") for _, r in runs) + r" \\")
        lines.append(r"\hline")
        lines.append(r"\end{tabular}}")
        open(a.table, "w").write("\n".join(lines) + "\n")
    fig.tight_layout()
    fig.legend(handles=marker_handles, fontsize=8, loc="upper center", bbox_to_anchor=(0.5, 0.0), ncol=len(marker_handles),
               frameon=False)
    fig.savefig(a.out, dpi=150, bbox_inches="tight")
    if a.tikz:
        entries = [("build", "build"), ("switch", r"GN $\to$ full-Hessian switch")]
        if jfull:
            entries.append(("full", r"Computed $\Jitalic$"))
            if a.last_estimate:
                entries.append(("estimate", r"last iterate: $\frac{1}{2}|\mathbf{g}^T \mvechat|$"))
        else:
            entries.append(("floor", r"$J - J^*$ below the printed precision: $\frac{1}{2}\sum_{j \geq k} |g_j^T p_j|$"))
        tikz_out.write(a.tikz, ax, bx, xmax, (r"$\|\mathbf{g}\|$", r"$J - J^*$"), entries,
                       titles=("Gradient norm", "Cost gap"))   # 2026-11-02, Nick
        print("wrote", a.tikz)   # the marker legend sits below the axes
    for lab, r in runs:
        print(lab, "%.2f h" % (r["done"] / 3600), " ".join("%s=%.2fh" % (k, v / 3600) for k, v in r["comp"]))

if __name__ == "__main__":
    main()
