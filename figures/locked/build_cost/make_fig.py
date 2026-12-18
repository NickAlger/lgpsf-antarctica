#!/usr/bin/env python
"""F8 (dev/PLAN.md): what one preconditioner build costs, and how the cost grows with the rank.

  make_fig.py --run 1=results_h1exp/B1_sweep/g1e0 --run 0.316=... [--extra DIR ...] \\
              [--out build_cost.pdf] [--table build_cost_body.tex] [--note "PROTOTYPE ..."]

Everything is read from run.log; no run is made for this figure.  Per build (Newton iteration):
  [PENCIL] iter N: ... nnz= ... hd= ... t=<probes>/<fit>/...        probes, row fits, nonzeros
  [PENCIL-GLRD-TIME] iter N step S ell L: ... + its component rows   the low-rank step, per step
  [PENCIL-GLRD-ADAPT] iter N: final ell L kept K status ... steps S  width, kept rank, status
  [TIME] iter N pencil build: dt=                                    the whole build
The component rows are means over ranks; they are grouped as
  prior solves      zt_solve + z_solve        (the Cholesky factor of the prior, both sides)
  sparse matvecs    matvec                    (the fitted operator on the sketch block)
  orthogonalization orth_local + orth_red     (BCGS2)
  projected matrix  t_gemm + t_red + t_scatter
  eigensolve        eig + eig_work            (ScaLAPACK pdsyevd)
and whatever is left of the build (symmetrization, the a-priori ellipsoids, small GLR rows) is "other".

Panel (a): ONE build per gamma, the last completed build of each --run (the build nearest the run's final
iterate), stacked; under each bar the sketch width; the bars whose sketch ended RANK-CAPPED are bracketed.
Panel (c): the five components of the low-rank step against the sketch width, log-log, one point per
ONE-SHOT build (a build that reached its width in a single step; the first build of a run grows in steps
and is left out) of every --run and --extra directory; the line joins the medians of the widths that
cluster.  Every time is as measured (until 2026-11-04 the matvec times were scaled to a common number of nonzeros
on the fullest rank, which bounds the blocked matvec and differs up to eightfold between the fitted operators;
Nick: the reader wants the real cost, and (a) shows raw times).  Guides: slopes
1, 2 and 3 (the eigensolve steepens towards 3 at the largest widths).
--ladder (tag I onward, 2026-10-28): every build climbs the fixed doubling ladder (4k -> 8k -> ... -> 48k), so there is
no one-shot build past the first rung.  Panel (c) then has one point per COMPLETED build at its final width, each
component summed over the build's rungs: what a build that ends at that width costs.
Panel (b), under (a) on the same gamma axis: how the Newton wall time of each run splits into preconditioner
builds, Hessian solves (CG) and line search + gradient, from the [TIME] stamps of the completed iterations
(--newton GAMMA=DIR names another run directory for a gamma's split, e.g. while the bar of (a) comes from a
one-build job).
The table: the numbers of panel (a) and the three shares of (b).
"""
import argparse, os, re, sys
import numpy as np
import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "tools"))
import stamp; stamp.install()   # LGA_STAMP banner (Makefile), no-op when unset
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

# categorical colours in a FIXED order (the stack's order): adjacent pairs are the ones that must separate
COMP = [("probes", "probes (Hessian applies)", "#2a78d6", None),
        ("fit", "LG-PSF row fits", "#eb6834", None),
        ("prior", "GLR: prior solves", "#1baf7a", "o"),
        ("matvec", "GLR: sparse matvecs", "#eda100", "s"),
        ("orth", "GLR: orthogonalization", "#e87ba4", "^"),
        ("T", "GLR: projected matrix", "#008300", "D"),
        ("eig", "GLR: eigensolve", "#4a3aa7", "v")]
OTHER = ("other", "other", "#b9b8b0")
INK, MUTED, GRID = "#0b0b0b", "#52514e", "#e4e3dc"
GROUP = dict(prior=("zt_solve", "z_solve"), matvec=("matvec",), orth=("orth_local", "orth_red"),
             T=("t_gemm", "t_red", "t_scatter"), eig=("eig", "eig_work"))


def parse(d):
    """{newton it: build} for one run directory."""
    builds, cur = {}, None
    for l in open(os.path.join(d, "run.log"), errors="replace"):
        m = re.search(r"\[PENCIL-GLRD-TIME\] iter (\d+) step (\d+) ell (\d+): total max [0-9.]+ mean ([0-9.]+) s .*nnzB max (\d+)", l)
        if m:
            b = builds.setdefault(int(m.group(1)), dict(steps_seen=[]))
            cur = dict(ell=int(m.group(3)), total=float(m.group(4)), rows={}); b["steps_seen"].append(cur)
            b["nnzmax"] = int(m.group(5)); continue
        m = re.search(r"\[PENCIL-GLRD-TIME\] iter \d+ step \d+ row (\S+)\s+max\s+[0-9.]+ mean\s+([0-9.]+)", l)
        if m and cur is not None: cur["rows"][m.group(1)] = float(m.group(2)); continue
        m = re.search(r"\[PENCIL-GLRD-ADAPT\] iter (\d+): final ell (\d+) kept (\d+) status (\S+) steps (\d+)", l)
        if m: builds.setdefault(int(m.group(1)), dict(steps_seen=[])).update(ell=int(m.group(2)), kept=int(m.group(3)), status=m.group(4), steps=int(m.group(5))); continue
        m = re.search(r"\[PENCIL\] iter (\d+): .* nnz=(\d+) .* hd=(\d+) .* t=([0-9.]+)/([0-9.]+)/", l)
        if m: builds.setdefault(int(m.group(1)), dict(steps_seen=[])).update(nnz=int(m.group(2)), hd=int(m.group(3)), probes=float(m.group(4)), fit=float(m.group(5))); continue
        m = re.search(r"\[TIME\] iter (\d+) pencil build: dt=([0-9.]+) s", l)
        if m: builds.setdefault(int(m.group(1)), dict(steps_seen=[]))["build"] = float(m.group(2))
    out = {}
    for it, b in builds.items():
        if not all(k in b for k in ("ell", "nnz", "build")) or len(b["steps_seen"]) != b["steps"]:
            continue                                   # an unfinished build
        for key, rows in GROUP.items():
            b[key] = sum(s["rows"].get(r, 0.0) for s in b["steps_seen"] for r in rows)
        b["glr"] = sum(s["total"] for s in b["steps_seen"])
        b["other"] = max(b["build"] - b["probes"] - b["fit"] - sum(b[k] for k in GROUP), 0.0)
        out[it] = b
    return out


def newton_split(d):
    """(builds, Hessian solves, line search + gradient) seconds and the number of Newton iterations stamped."""
    t = dict(build=0.0, hess=0.0, ls=0.0); its = set()
    for l in open(os.path.join(d, "run.log"), errors="replace"):
        m = re.search(r"\[TIME\] iter (\d+) (pencil build|Hessian solve|line search \+ gradient): dt=([0-9.]+) s", l)
        if m:
            t[{"pencil build": "build", "Hessian solve": "hess", "line search + gradient": "ls"}[m.group(2)]] += float(m.group(3))
            if m.group(2) != "pencil build": its.add(int(m.group(1)))
    return t, len(its)


def gamma_label(g):
    """10^k on the half-decade grid (3.16 = 10^0.5): 10^0, 10^-0.5, 10^-1, ..."""
    e = round(2 * np.log10(g)) / 2
    return (r"$10^{%d}$" % e) if e == int(e) else (r"$10^{%.1f}$" % e)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--run", action="append", default=[], metavar="GAMMA=DIR", help="one bar of panel (a), in this order")
    ap.add_argument("--extra", action="append", default=[], metavar="DIR", help="more builds for panel (c) only")
    ap.add_argument("--newton", action="append", default=[], metavar="GAMMA=DIR", help="the run whose Newton wall split stands for this gamma in (b) (default: the --run directory)")
    ap.add_argument("--out", default="build_cost.pdf"); ap.add_argument("--table", default=None)
    ap.add_argument("--note", default=None, help="a red line across the top (PROTOTYPE ...)")
    ap.add_argument("--tikz", default=None, help="also write the figure as pgfplots code (build_cost_tikz.py)")
    ap.add_argument("--ladder", action="store_true", help="panel (c) from every completed build, summed over its ladder (tag I onward)")
    a = ap.parse_args()

    newton_dir = {float(sp.split("=", 1)[0]): sp.split("=", 1)[1] for sp in a.newton}
    runs = []
    for spec in a.run:
        g, d = spec.split("=", 1)
        if not os.path.exists(os.path.join(d, "run.log")):
            print("skipping gamma %s: no run.log in %s" % (g, d), file=sys.stderr); continue
        b = parse(d)
        if not b:
            print("skipping gamma %s: no completed build in %s" % (g, d), file=sys.stderr); continue
        nd = newton_dir.get(float(g), d)
        split, nits = newton_split(nd) if os.path.exists(os.path.join(nd, "run.log")) else (dict(build=0.0, hess=0.0, ls=0.0), 0)
        runs.append(dict(gamma=float(g), dir=d, builds=b, it=max(b), last=b[max(b)], split=split, nits=nits))
    if not runs: sys.exit("no run with a completed build")
    keep = (lambda b: True) if a.ladder else (lambda b: b["steps"] == 1)
    oneshot = [b for r in runs for b in r["builds"].values() if keep(b)]
    for d in a.extra:
        if os.path.exists(os.path.join(d, "run.log")):
            oneshot += [b for b in parse(d).values() if keep(b)]

    plt.rcParams.update({"font.size": 8, "axes.edgecolor": MUTED, "axes.labelcolor": INK, "xtick.color": MUTED,
                         "ytick.color": MUTED, "text.color": INK, "axes.linewidth": 0.6, "legend.frameon": False})
    fig = plt.figure(figsize=(7.4, 4.9))
    gs = fig.add_gridspec(2, 2, width_ratios=[1.12, 1.0], height_ratios=[2.25, 1.0])
    ax = fig.add_subplot(gs[0, 0]); cx = fig.add_subplot(gs[1, 0], sharex=ax); bx = fig.add_subplot(gs[:, 1])

    # ---- (a) one build per gamma, stacked
    x = np.arange(len(runs)); bottom = np.zeros(len(runs)); handles = []
    for key, lab, col, _ in COMP + [OTHER + (None,)]:
        h = np.array([r["last"][key] for r in runs])
        handles.append(ax.bar(x, h, 0.62, bottom=bottom, color=col, edgecolor="white", linewidth=0.7, label=lab))
        bottom += h
    plt.setp(ax.get_xticklabels(), visible=False)
    ax.set_ylabel("wall time of one build (s)")
    ax.set_ylim(0, bottom.max() * 1.22); ax.set_xlim(-0.6, len(runs) - 0.4)
    capped = [i for i, r in enumerate(runs) if r["last"]["status"] == "RANK-CAPPED"]
    if capped:
        y = bottom[capped].max() * 1.05
        ax.plot([capped[0] - 0.31, capped[-1] + 0.31], [y, y], color=MUTED, lw=0.8)
        ax.text(0.5 * (capped[0] + capped[-1]), y * 1.015, "rank-capped", ha="center", va="bottom", fontsize=7, color=MUTED)
    ax.legend(handles[::-1], [h.get_label() for h in handles[::-1]], loc="upper left", fontsize=7, handlelength=1.1, handleheight=0.9, labelspacing=0.3, borderaxespad=0.2)
    ax.yaxis.grid(True, color=GRID, lw=0.6); ax.set_axisbelow(True)
    for s in ("top", "right"): ax.spines[s].set_visible(False)
    ax.tick_params(length=2.5)
    ax.text(-0.21, 1.03, "(a)", transform=ax.transAxes, fontsize=9, fontweight="bold")

    # ---- (b) the Newton wall time of each run, split (the same gamma axis as (a))
    SPLIT = [("build", "preconditioner builds", "#3d3d3a"), ("hess", "Hessian solves (CG)", "#9c9b94"), ("ls", "line search + gradient", "#d3d2ca")]
    tot = np.array([sum(r["split"].values()) for r in runs]); tot[tot == 0] = np.nan
    bot = np.zeros(len(runs)); hc = []
    for key, lab, col in SPLIT:
        h = 100.0 * np.array([r["split"][key] for r in runs]) / tot
        hc.append(cx.bar(x, h, 0.62, bottom=bot, color=col, edgecolor="white", linewidth=0.7, label=lab))
        if key == "build":
            for xi, hi_ in zip(x, h):
                if np.isfinite(hi_): cx.text(xi, hi_ / 2, "%.0f" % hi_, ha="center", va="center", fontsize=6.5, color="white")
        bot += np.nan_to_num(h)
    cx.set_ylim(0, 100); cx.set_yticks([0, 50, 100]); cx.set_ylabel("share of the Newton\nwall time (%)")
    cx.set_xticks(x)
    cx.set_xticklabels(["%s\n%s" % (gamma_label(r["gamma"]), ("%.0fk" % (r["last"]["ell"] / 1e3))) for r in runs], fontsize=7)
    cx.set_xlabel(r"regularization weight $\gamma$ (upper) and sketch width $\ell$ (lower)")
    cx.legend(hc, [h.get_label() for h in hc], loc="lower left", bbox_to_anchor=(-0.02, 1.0), ncol=3, fontsize=6.5, handlelength=1.0, columnspacing=0.9, handletextpad=0.4, borderaxespad=0.15)
    for sp in ("top", "right"): cx.spines[sp].set_visible(False)
    cx.tick_params(length=2.5)
    cx.text(-0.21, 1.06, "(b)", transform=cx.transAxes, fontsize=9, fontweight="bold")

    # ---- (c) the low-rank step's components against the sketch width
    ell = np.array([b["ell"] for b in oneshot], float)
    order = np.argsort(ell); edges = [0] + [i + 1 for i in range(len(order) - 1) if ell[order[i + 1]] > 1.15 * ell[order[i]]] + [len(order)]
    clusters = [order[edges[i]:edges[i + 1]] for i in range(len(edges) - 1)]      # widths within 15% of each other
    lines = []; bdata = []                             # bdata: panel (c) for --tikz (points, cluster medians)
    for key, lab, col, mk in COMP[2:]:
        y = np.array([b[key] for b in oneshot])
        bx.loglog(ell, y, ls="", marker=mk, ms=4.2, mfc=col, mec="white", mew=0.5, zorder=3)
        med = [np.median(y[c]) for c in clusters]
        bdata.append(dict(key=key, lab=lab.replace("GLR: ", ""), col=col, mk=mk, ell=ell.copy(), y=y,
                          mell=[float(np.median(ell[c])) for c in clusters], med=[float(v) for v in med]))
        h, = bx.loglog([np.median(ell[c]) for c in clusters], med, color=col, lw=1.6, zorder=2, marker=mk, ms=4.2, mec="white", mew=0.5,
                       label=lab.replace("GLR: ", ""))
        lines.append((med[-1], h))
    lo, hi = ell.min(), ell.max()
    x0 = 16000.0
    for slope, name in ((1, r"$\propto \ell$"), (2, r"$\propto \ell^2$"), (3, r"$\propto \ell^3$")):
        xs = np.array([x0, hi]); bx.loglog(xs, 1.1 * (xs / x0) ** slope, color=MUTED, lw=0.7, ls=(0, (4, 3)), zorder=1)
        bx.text(hi * 1.05, 1.1 * (hi / x0) ** slope, name, fontsize=7, color=MUTED, va="center", ha="left")
    bx.set_xlabel(r"sketch width $\ell$"); bx.set_ylabel("wall time in the low-rank step (s)")
    bx.set_xlim(lo / 1.25, hi * 1.75); bx.set_ylim(0.3, 4000)
    ticks = [4000, 8000, 16000, 32000, 48000]
    bx.set_xticks(ticks); bx.set_xticklabels(["4k", "8k", "16k", "32k", "48k"]); bx.minorticks_off()
    lines.sort(key=lambda t: -t[0])                    # the legend in the order of the lines at the largest width
    bx.legend([h for _, h in lines], [h.get_label() for _, h in lines], loc="upper left", fontsize=7, handlelength=1.8, labelspacing=0.3, borderaxespad=0.2)
    bx.grid(True, which="major", color=GRID, lw=0.6); bx.set_axisbelow(True)
    for s in ("top", "right"): bx.spines[s].set_visible(False)
    bx.tick_params(length=2.5)
    bx.text(-0.16, 1.015, "(c)", transform=bx.transAxes, fontsize=9, fontweight="bold")

    fig.tight_layout(w_pad=1.6, h_pad=2.2)
    if a.note:
        fig.subplots_adjust(top=0.90); fig.suptitle(a.note, color="red", fontsize=7.5, y=0.985)
    fig.savefig(a.out, dpi=150); fig.savefig(os.path.splitext(a.out)[0] + ".png", dpi=160)
    print("wrote %s (+ .png): %d bars, %d builds in panel (c)" % (a.out, len(runs), len(oneshot)) + (" (ladder builds, summed over their rungs)" if a.ladder else ""))

    if a.tikz:
        import build_cost_tikz
        build_cost_tikz.write(a.tikz, runs, COMP, OTHER, SPLIT, bdata, lo, hi, gamma_label)
        print("wrote", a.tikz)
    if a.table:
        with open(a.table, "w") as f:
            f.write("%% gamma & Newton it & probes & ell & kept & status & probes s & fits s & prior & matvec & orth & T & eig & other & build s & Newton its stamped & builds %% & Hessian solves %% & line search + gradient %%\n")
            for r in runs:
                b = r["last"]
                tt = sum(r["split"].values()) or float("nan")
                f.write("%s & %d & %d & %d & %d & %s & %.0f & %.0f & %.0f & %.0f & %.0f & %.0f & %.0f & %.0f & %.0f & %d & %.0f & %.0f & %.0f \\\\\n"
                        % (gamma_label(r["gamma"]), r["it"], b["hd"] - 5, b["ell"], b["kept"], "capped" if b["status"] == "RANK-CAPPED" else "tolerance",
                           b["probes"], b["fit"], b["prior"], b["matvec"], b["orth"], b["T"], b["eig"], b["other"], b["build"],
                           r["nits"], 100 * r["split"]["build"] / tt, 100 * r["split"]["hess"] / tt, 100 * r["split"]["ls"] / tt))
        print("wrote " + a.table)


if __name__ == "__main__":
    main()
