#!/usr/bin/env python
"""The beta bank of a run (--save-beta X --save-beta-iters 1: X.itNN at each
Newton iteration's start, X = the latest), one panel per iterate, in the
Isaac et al. (2015) Fig. 3 convention (cube root of the Robin coefficient in
Pa/(km/a), red = low, blue = high), on a field dump's coordinates (same mesh
and rank count as the run).  Last panel: latest minus first, in decades.

Usage: plot_beta_iterates.py --dump fielddump/fd_albmap75_long \\
           --bank prior_dump/beta_real_isaacprior_real_r1.petsc --out FIG.png \\
           [--paper-range 1 1000] [--label "real_r1 (exp law)"]

A long run's bank is too big for one panel per iterate: --select takes a comma
list of iterate names (it00,it15,latest) or every:N, and --ncol sets the grid.
The dump is read ONCE for the coordinates and each iterate comes straight from
its PETSc Vec, so the cost is one loadtxt however many iterates are drawn.
"""
import argparse
import glob
import os
import sys

import numpy as np
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from plot_beta_field import read_dump, paper_cbrt, log10_beta_si, BETA_SCALE, triangulation  # noqa: E402


def read_vec(path, n):
    """A --save-beta PETSc binary Vec, checked against the dump's node count."""
    hdr = np.fromfile(path, dtype=">i4", count=2)
    assert hdr[0] == 1211214, "not a PETSc Vec: %s" % path
    v = np.fromfile(path, dtype=">f8", offset=8)
    assert v.size == hdr[1] == n, (path, v.size, hdr[1], n)
    return v


def select_iterates(names, spec):
    """Indices into names to draw.  None/'all' = every one; 'every:N' = every
    Nth plus the last; otherwise a comma list of names."""
    if not spec or spec == "all":
        return list(range(len(names)))
    if spec.startswith("every:"):
        step = int(spec.split(":", 1)[1])
        idx = list(range(0, len(names), step))
        if idx[-1] != len(names) - 1:
            idx.append(len(names) - 1)
        return idx
    want = [w.strip() for w in spec.split(",") if w.strip()]
    missing = [w for w in want if w not in names]
    assert not missing, "no iterate named %s (have %s)" % (missing, names)
    return [names.index(w) for w in want]


def stored_to_log10_si(b, law, lo, up, sc):
    """log10 of the Robin coefficient in Pa s/m from the STORED parameter.
    exp law (beta-type 2): coefficient = exp(beta) * BETA_SCALE.
    arctan law (beta-type 3, Isaac et al. 2015 configs): coefficient =
    exp((u - l) atan(s beta') / pi + (u + l) / 2) * BETA_SCALE with l, u the
    logs of the bounds in code units (ant_map_solve converts low/up-bound
    from Pa s/m before use)."""
    if law == "exp":
        return log10_beta_si(b)
    l, u = np.log(lo / BETA_SCALE), np.log(up / BETA_SCALE)
    lnb = (u - l) * np.arctan(sc * b) / np.pi + 0.5 * (u + l)
    return lnb / np.log(10.0) + np.log10(BETA_SCALE)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--dump", required=True)
    ap.add_argument("--bank", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--label", default="")
    ap.add_argument("--paper-range", type=float, nargs=2, default=None)
    from beta_law import add_law_args, resolve_law
    add_law_args(ap)                  # --law / bounds; default: the run's manifest (V9)
    ap.add_argument("--max-edge", type=float, default=110.0,
                    help="Delaunay triangles with an edge longer than this [km] are masked (holes, "
                         "concave coast); 110 suits the continental meshes' interior")
    ap.add_argument("--only", default=None,
                    help="draw one iterate (e.g. 'latest' or 'it03') large, plus its change from it00")
    ap.add_argument("--select", default=None,
                    help="which iterates to draw: 'every:N', or a comma list of names "
                         "(it00,it15,latest); default all of them")
    ap.add_argument("--ncol", type=int, default=None, help="panels per row (default 2 or 3)")
    ap.add_argument("--change-max", type=float, default=None,
                    help="colour half-range [decades] of the change panel; default max(1, p99 |d|) "
                         "capped at 4, which hides sub-decade changes on a converged field")
    ap.add_argument("--change-ref", default=None,
                    help="the last panel is (shown iterate - THIS iterate); default the first shown")
    ap.add_argument("--dpi", type=int, default=130)
    ap.add_argument("--color", choices=["paper", "log10"], default="paper",
                    help="paper: cube root of the coefficient in Pa/(km/a) (Isaac et al. 2015 Figs 3/7); "
                         "log10: log10 of the coefficient in Pa s/m, range from --log-range or the 0.5-99.5 percentiles")
    ap.add_argument("--log-range", type=float, nargs=2, default=None)
    a = ap.parse_args()
    law = resolve_law(a, a.bank)
    a.law = law[0]
    allits = sorted((p for p in glob.glob(a.bank + ".it[0-9]*") if not p.endswith(".info")), key=lambda p: int(p.rsplit(".it", 1)[1]))   # it100+ too (cap 250), PETSc .info sidecars skipped
    allfiles = allits + [a.bank]
    allnames = [os.path.basename(f).split(".")[-1] for f in allits] + ["latest"]
    x, y, _, _ = read_dump(a.dump)               # coordinates once; the bank has the fields
    sel = select_iterates(allnames, a.select)
    if a.change_ref and allnames.index(a.change_ref) not in sel:
        sel = sorted(set(sel) | {allnames.index(a.change_ref)})
    files = [allfiles[i] for i in sel]
    names = [allnames[i] for i in sel]
    print("bank %s: %d iterates, drawing %d (%s)" % (a.bank, len(allnames), len(names),
                                                     ", ".join(names)))
    fields = [stored_to_log10_si(read_vec(f, x.size), *law) for f in files]
    same = np.abs(fields[-1] - fields[-2]).max() if len(fields) > 1 else None
    if a.color == "paper":
        q = [paper_cbrt(v) for v in fields]
        lo, hi = a.paper_range if a.paper_range else (min(v.min() for v in q), max(v.max() for v in q))
        cmap, clabel = "RdBu", r"exp($\beta$)$^{1/3}$ [(Pa/(km/a))$^{1/3}$]"
    else:
        q = fields
        allv = np.concatenate(fields[1:] if len(fields) > 1 else fields)
        lo, hi = a.log_range if a.log_range else (np.percentile(allv, 0.5), np.percentile(allv, 99.5))
        cmap, clabel = "viridis", "log10 beta_SI [Pa s/m]"
    import plot_beta_field
    tri = triangulation(x, y, a.max_edge)      # the mesh: colour between the nodes, holes masked
    meshnote = ("exact basal mesh %s (%d triangles)" % (plot_beta_field._basal_mesh, tri.triangles.shape[0])
                if plot_beta_field._basal_mesh else
                "Delaunay of the nodes, edges > %.0f km masked" % a.max_edge)
    if a.only:
        sel = [i for i, nm in enumerate(names) if nm == a.only]
        assert sel, "no iterate named %s (have %s)" % (a.only, names)
        show = [(q[sel[0]], names[sel[0]], fields[sel[0]])]
    else:
        show = list(zip(q, names, fields))
    n = len(show) + 1
    ncol = a.ncol or (2 if a.only else min(n, 3))
    nrow = (n + ncol - 1) // ncol
    size = 9.0 if a.only else 5.6
    fig, axs = plt.subplots(nrow, ncol, figsize=(size * ncol, (size - 0.4) * nrow))
    axs = np.atleast_1d(axs).ravel()
    for ax, (val, nm, lv) in zip(axs, show):
        pc = ax.tripcolor(tri, val, vmin=lo, vmax=hi, cmap=cmap, shading="gouraud", rasterized=True)
        ax.set_aspect("equal"); ax.set_title("%s   log10 beta_SI in [%.1f, %.1f]" % (nm, lv.min(), lv.max()), fontsize=9)
        ax.set_xticks([]); ax.set_yticks([])
        fig.colorbar(pc, ax=ax, fraction=0.04, pad=0.02, label=clabel)
    ref = fields[names.index(a.change_ref)] if a.change_ref else fields[0]
    refname = a.change_ref or names[0]
    d = (show[-1][2] if a.only else fields[-1]) - ref
    ax = axs[len(show)]
    m = a.change_max or max(1.0, min(4.0, np.percentile(np.abs(d), 99)))
    pc = ax.tripcolor(tri, d, vmin=-m, vmax=m, cmap="RdBu_r", shading="gouraud", rasterized=True)
    ax.set_aspect("equal"); ax.set_title("%s - %s  [decades]  (|d| > 1 dec: %.1f%% of nodes, max |d| %.2f)" % (show[-1][1], refname, 100 * (np.abs(d) > 1).mean(), np.abs(d).max()), fontsize=9)
    ax.set_xticks([]); ax.set_yticks([])
    fig.colorbar(pc, ax=ax, fraction=0.04, pad=0.02, label="log10 change")
    for ax in axs[len(show) + 1:]:
        ax.axis("off")
    conv = "Isaac et al. (2015) Fig. 3 colour convention" if a.color == "paper" else "log10 of the coefficient in Pa s/m"
    fig.suptitle("%s: beta iterates (%s law), %s, range [%.3g, %.3g]; %s" % (a.label, a.law, conv, lo, hi, meshnote), fontsize=11)
    fig.tight_layout(rect=[0, 0, 1, 0.96])
    fig.savefig(a.out, dpi=a.dpi)
    print("wrote", a.out)
    for nm, v in zip(names, fields):
        print("  %-7s log10 beta_SI: min %.2f  1%% %.2f  median %.2f  99%% %.2f  max %.2f" % (nm, v.min(), np.percentile(v, 1), np.median(v), np.percentile(v, 99), v.max()))
    if same is not None:
        print("  latest vs %s: max |diff| = %.3g" % (names[-2], same))


if __name__ == "__main__":
    main()
