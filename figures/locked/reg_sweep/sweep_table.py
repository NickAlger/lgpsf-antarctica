#!/usr/bin/env python
"""Regularization sweep: F6 (a row of MAP log10 drag maps over alpha + the L-curve) and T3
(solver cost per rung), from the R5 rungs' logs and banks (dev/PLAN.md, F6 + T3).

  sweep_table.py --rung 100=<dir> --rung 31.6=<dir> ... [--cold 10=<dir>] [--warm-from ...]
              [--out reg_sweep.pdf] [--table reg_sweep_body.tex]

A rung directory holds run.log and (optionally) beta/beta.petsc; a rung without its bank still
gets its L-curve point and table row, and its map panel says the bank is missing.  --cold names
a cold-start run at one of the rung alphas (R2 rep6 at alpha = 10): an extra L-curve point and
table row, and the warm-vs-cold MAP difference printed (dev/PLAN.md: they should agree to tolerance).

L-curve: the misfit component of the cost (km^2) against the regularization seminorm (the
un-weighted factor of ymir's "regul. component of cost: (alpha^2) * R" line), both at the final
iterate (the last cost evaluation before "Done optimizing").
T3 per rung: Newton iterations, CG iterations, linearized Stokes solves (probe solves in
parentheses), pencil builds, GLR kept rank / ell at the last build, wall.  The counts come from
the Newton table's own parser (figures/locked/newton_table/make_table.py), so T1 and T3 agree.
"""
import argparse, os, re, sys, importlib.util
import numpy as np
import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
import matplotlib.ticker
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools")); sys.path.insert(0, ROOT)
import stamp; stamp.install()   # LGA_STAMP banner (Makefile), no-op when unset
import basalmesh
import diag_tables as dt
from plot_beta_iterates import read_vec, stored_to_log10_si
from beta_law import add_law_args, resolve_law

_spec = importlib.util.spec_from_file_location("make_table", os.path.join(ROOT, "figures", "locked", "newton_table", "make_table.py"))
make_table = importlib.util.module_from_spec(_spec); _spec.loader.exec_module(make_table)


def final_terms(log):
    """(misfit km^2, alpha^2, seminorm R) at the last cost evaluation before 'Done optimizing'."""
    mis = reg = None
    for line in open(log, errors="replace"):
        m = re.search(r"regul\. component of cost: \(([\d.e+-]+)\) \* ([\d.e+-]+)", line)
        if m:
            reg = (float(m.group(1)), float(m.group(2)))
        m = re.search(r"misfit component of cost: ([\d.e+-]+) km\^2", line)
        if m:
            mis = float(m.group(1))
        if "Done optimizing" in line:
            break
    return mis, reg[0], reg[1]


def last_glr(log):
    d = dt.parse(log, exclude_instrument=True)
    kept = None
    for i in sorted(d["builds"]):
        g = d["builds"][i].get("glrd")
        if g:
            kept = (g["kept"], g["ell"])
    return kept, len(d["builds"])


def rung(spec):
    a, d = spec.split("=", 1)
    return float(a), a, d


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--rung", action="append", required=True, help="ALPHA=<run dir>, in continuation order")
    ap.add_argument("--cold", default=None, help="ALPHA=<run dir> of a cold-start run at a rung's alpha")
    ap.add_argument("--independent", action="store_true", help="every rung is its own cold start (the h1exp sweep, B1), not a continuation")
    ap.add_argument("--mesh", default=basalmesh.DEFAULT)
    ap.add_argument("--log-range", type=float, nargs=2, default=(8.5, 13.8))
    ap.add_argument("--out", default="reg_sweep.pdf"); ap.add_argument("--table", default="reg_sweep_body.tex")
    add_law_args(ap)
    a = ap.parse_args()

    rungs = [rung(s) for s in a.rung]
    cold = rung(a.cold) if a.cold else None
    x, y, tri, _ = basalmesh.load(a.mesh)

    def bank(d):
        b = os.path.join(d, "beta", "beta.petsc")
        return b if os.path.exists(b) else None

    def field(d):
        b = bank(d)
        if b is None:
            return None
        law = resolve_law(a, b)
        return stored_to_log10_si(read_vec(b, x.size), *law)

    # ---- F6: maps + L-curve
    n = len(rungs)
    fig = plt.figure(figsize=(2.9 * n + 4.6, 3.6))
    gs = fig.add_gridspec(1, n + 2, width_ratios=[0.06] + [1] * n + [1.35], wspace=0.08)
    pc = None
    fields = {}
    for j, (av, lab, d) in enumerate(rungs):
        ax = fig.add_subplot(gs[0, j + 1]); ax.set_aspect("equal"); ax.set_xticks([]); ax.set_yticks([])
        for s in ax.spines.values(): s.set_visible(False)
        f = field(d); fields[lab] = f
        if f is None:
            ax.text(0.5, 0.5, "bank not synced", ha="center", va="center", transform=ax.transAxes, color="gray")
        else:
            pc = ax.tripcolor(tri, f, vmin=a.log_range[0], vmax=a.log_range[1], cmap="viridis", shading="gouraud", rasterized=True)
        ax.set_title(r"$\alpha = %s$" % lab, fontsize=9)
    if pc is not None:
        cax = fig.add_subplot(gs[0, 0])
        cb = fig.colorbar(pc, cax=cax)
        cax.yaxis.set_ticks_position("left"); cax.yaxis.set_label_position("left")
        cb.set_label(r"$\log_{10}$ drag coefficient [Pa s/m]", fontsize=8); cb.ax.tick_params(labelsize=7)
    ax = fig.add_subplot(gs[0, n + 1])
    pts = []
    for av, lab, d in rungs:
        mis, a2, R = final_terms(os.path.join(d, "run.log"))
        pts.append((R, mis)); ax.annotate(r"$\alpha=%s$" % lab, (R, mis), textcoords="offset points", xytext=(5, 3), fontsize=7)
    pts = np.array(pts)
    ax.loglog(pts[:, 0], pts[:, 1], "o-", color="k", ms=4, lw=1, label="independent cold starts" if a.independent else "continuation (first rung cold)")
    if cold:
        mis, a2, R = final_terms(os.path.join(cold[2], "run.log"))
        ax.loglog([R], [mis], "s", mfc="none", mec="#d62728", ms=8, label=r"cold start, $\alpha=%s$" % cold[1])
    ax.set_xlabel("regularization seminorm $R(m)$", fontsize=8); ax.set_ylabel(r"misfit [km$^2$]", fontsize=8)
    ax.yaxis.set_label_position("right"); ax.yaxis.tick_right()
    # the sweep spans about a decade: label the 1-2-5 ticks, not only the decades
    for axis in (ax.xaxis, ax.yaxis):
        axis.set_major_locator(matplotlib.ticker.LogLocator(subs=(1, 2, 5)))
        axis.set_major_formatter(matplotlib.ticker.LogFormatterSciNotation(labelOnlyBase=False))
        axis.set_minor_formatter(matplotlib.ticker.NullFormatter())
    ax.tick_params(labelsize=7); ax.grid(True, which="both", alpha=0.25); ax.legend(fontsize=7)
    ax.set_title("L-curve", fontsize=9)
    fig.subplots_adjust(left=0.05, right=0.93, top=0.86, bottom=0.14)
    fig.savefig(a.out, dpi=150); fig.savefig(os.path.splitext(a.out)[0] + ".png", dpi=110)
    print("wrote", a.out)

    # ---- T3
    rows = []
    specs = [(r[0], r[1], r[2], "cold" if (i == 0 or a.independent) else "warm") for i, r in enumerate(rungs)] + ([(cold[0], cold[1], cold[2], "cold")] if cold else [])
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import lcurve
    def jdjr(av, d):
        """J_d and J_r at the run's final iterate, exactly as the L-curve has them (the solver's cost units)"""
        r = lcurve.load(float(av), d, 1e-5)
        return r["jd"][-1], r["jr"][-1]
    for av, lab, d, kind in specs:
        log = os.path.join(d, "run.log")
        its, final, tot = make_table.load(log)
        kept, nb = last_glr(log)
        mis, a2, R = final_terms(log)
        rows.append((lab, kind, tot, nb, kept, mis, R))
        print("alpha %-5s %-4s %2d its %4d CG %5d Stokes (%d probes) %d builds kept %s  %.2f h  misfit %.4g  R %.4g%s"
              % (lab, kind, tot["n"], tot["ncg"], tot["stokes"], tot["probes"], nb, kept, tot["wall_h"], mis, R,
                 "" if tot["converged"] else "  NOT CONVERGED"))
    # --independent (h1exp, 2026-11-02, Nick): every run is a cold start, so no "start" column, and the weight is gamma;
    # Stokes = every linearized solve, (in builds) both solves of every probe apply (make_table's count since 2026-11-02)
    wname = r"$\gamma$" if a.independent else r"$\alpha$"
    if a.independent:
        out = [r"\begin{tabular}{l r r r r r r r r}",
               wname + r" & Newton & CG & Stokes (in builds) & builds & GLR kept / $\ell$ & wall [h] & $J_d$ & $J_r$ \\ \hline"]   # as the L-curve: lcurve.load, the solver\'s units (2026-11-02, Nick)
    else:
        out = [r"\begin{tabular}{l l r r r r r r r r}",
               wname + r" & start & Newton & CG & Stokes (probes) & builds & GLR kept / $\ell$ & wall [h] & misfit [km$^2$] & $R(m)$ \\ \hline"]
    for (lab, kind, tot, nb, kept, mis, R), (av, _, d, _) in zip(rows, specs):
        start = "" if a.independent else "%s & " % kind
        out.append((r"%s & %s%d%s & %d & %d (%d) & %d & %s & %.1f & " + (r"%.0f & %.0f \\" if a.independent else r"%.4g & %.3g \\"))
                   % (lab, start, tot["n"], "" if tot["converged"] else r"$^\ast$", tot["ncg"], tot["stokes"], tot["probes"], nb,
                      "%d / %d" % kept if kept else "---", tot["wall_h"], *(jdjr(av, d) if a.independent else (mis, R))))
    out.append(r"\end{tabular}")
    open(a.table, "w").write("\n".join(out) + "\n")
    print("wrote", a.table)

    # ---- warm vs cold MAP at the same alpha
    if cold and fields.get(cold[1]) is not None:
        fc = field(cold[2])
        if fc is not None:
            dd = fields[cold[1]] - fc
            print("warm vs cold MAP at alpha %s: |d log10 beta| max %.3g, mean %.3g, >0.1 dec on %.2f%% of nodes"
                  % (cold[1], np.abs(dd).max(), np.abs(dd).mean(), 100 * (np.abs(dd) > 0.1).mean()))


if __name__ == "__main__":
    main()
