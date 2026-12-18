#!/usr/bin/env python3
"""The MAP drag fields of a regularization sweep side by side, to judge under- and over-regularization
by eye (dev/PLAN.md, F6).

  beta_maps.py --run 1=<dir> --run 0.316=<dir> ... [--box NAME=x0,x1,y0,y1 ...] [--out beta_maps]

A run directory holds beta/beta.petsc (the final bank: sync.sh <family> --map).  A run without it falls
back on its latest beta/beta.petsc.itNN and says so in its panel title; a run with neither gets an
empty panel.  The title also carries the run's status (converged / iteration cap / running) and its
relative gradient, from run.log.

Written, per view (the continent, then each box; coordinates in km, polar stereographic):
  <out>_<view>.png        log10 drag coefficient, one panel per gamma, one colour scale
  <out>_<view>_step.png   the change in log10 drag from each gamma to the next smaller one (what the
                          extra freedom buys: coherent structure, or speckle), one symmetric scale
The default boxes are the Amundsen sector (fig_map's zoom), the Siple Coast and the Lambert basin."""
import argparse, glob, os, re, sys
import numpy as np
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import matplotlib.tri as mtri

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "..", "tools"))
import basalmesh
import diag_tables as dt
from plot_beta_iterates import read_vec, stored_to_log10_si
from beta_law import add_law_args, resolve_law

BOXES = [("amundsen", (-1850, -1050, -750, 150)), ("siple", (-1000, -100, -1000, -250)), ("lambert", (1300, 2300, 200, 1100))]


def status(d, rtol):
    log = os.path.join(d, "run.log")
    if not os.path.exists(log):
        return "no log"
    st, rel, nit = dt.run_status(dt.parse(log, exclude_instrument=True), rtol)
    if rel is None:
        return "no iterate yet"
    if st == "running" and dt.job_ended(d):
        st = "ended at the walltime" if dt.job_ended(d) == "walltime" else "job " + dt.job_ended(d)
    return st if st == "converged" else "%s, iteration %d, rel. gradient %.0e" % (st.upper(), nit, rel)


def bank(d):
    """(path, note): the final bank, else the latest saved iterate"""
    b = os.path.join(d, "beta", "beta.petsc")
    if os.path.exists(b):
        return b, ""
    its = sorted(glob.glob(b + ".it[0-9]*[0-9]"), key=lambda s: int(re.search(r"\.it(\d+)$", s).group(1)))
    its = [s for s in its if not s.endswith(".info")]
    return (its[-1], "bank of iterate %d" % int(re.search(r"\.it(\d+)$", its[-1]).group(1))) if its else (None, "bank not synced")


def grid(tri_all, x, y, fields, titles, box, cmap, vmin, vmax, label, out, ncol=3):
    """one panel per field (None = empty panel) on one colour scale; box = (x0, x1, y0, y1) or None"""
    if box:
        x0, x1, y0, y1 = box
        t = tri_all.triangles
        keep = ((x[t] >= x0 - 30) & (x[t] <= x1 + 30) & (y[t] >= y0 - 30) & (y[t] <= y1 + 30)).any(axis=1)
        tri = mtri.Triangulation(x, y, t[keep])
        aspect = (y1 - y0) / (x1 - x0)
    else:
        tri = tri_all
        x0, x1, y0, y1 = -2700, 2700, -2400, 2400
        aspect = (y1 - y0) / (x1 - x0)
    n = len(fields); nrow = -(-n // ncol); w = 5.6
    fig, axs = plt.subplots(nrow, ncol, figsize=(w * ncol + 0.9, w * aspect * nrow + 0.5 * nrow + 0.3), squeeze=False)
    pc = None
    for k, ax in enumerate(axs.flat):
        ax.set_xticks([]); ax.set_yticks([])
        for s in ax.spines.values(): s.set_visible(bool(box)); s.set_color("#9ca3af")
        if k >= n:
            ax.set_visible(False); continue
        ax.set_aspect("equal"); ax.set_xlim(x0, x1); ax.set_ylim(y0, y1)
        if fields[k] is None:
            ax.text(0.5, 0.5, "no field", ha="center", va="center", transform=ax.transAxes, color="gray")
        else:
            pc = ax.tripcolor(tri, fields[k], vmin=vmin, vmax=vmax, cmap=cmap, shading="gouraud", rasterized=True)
        ax.set_title(titles[k], fontsize=9.5)
    fig.subplots_adjust(left=0.01, right=0.93, top=1 - 0.35 / fig.get_figheight(), bottom=0.01, wspace=0.03, hspace=0.5 / (w * aspect))
    if pc is not None:
        cax = fig.add_axes([0.94, 0.25, 0.012, 0.5])
        cb = fig.colorbar(pc, cax=cax); cb.set_label(label, fontsize=9); cb.ax.tick_params(labelsize=8)
    fig.savefig(out, dpi=170); plt.close(fig)
    print("wrote", out)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--run", action="append", required=True, help="GAMMA=<run dir>, largest gamma first")
    ap.add_argument("--box", action="append", default=None, help="NAME=x0,x1,y0,y1 in km (replaces the default boxes)")
    ap.add_argument("--mesh", default=basalmesh.DEFAULT)
    ap.add_argument("--rtol", type=float, default=1e-5)
    ap.add_argument("--log-range", type=float, nargs=2, default=(8.5, 13.8))
    ap.add_argument("--step-range", type=float, default=1.0, help="half-width of the step maps' scale, decades")
    ap.add_argument("--out", default="beta_maps")
    add_law_args(ap)
    a = ap.parse_args()

    boxes = BOXES
    if a.box:
        boxes = [(s.split("=", 1)[0], tuple(float(v) for v in s.split("=", 1)[1].split(","))) for s in a.box]
    x, y, tri, _ = basalmesh.load(a.mesh)
    labs, fields, titles = [], [], []
    for s in a.run:
        lab, d = s.split("=", 1)
        b, note = bank(d)
        f = None
        if b:
            f = stored_to_log10_si(read_vec(b, x.size), *resolve_law(a, b))
        labs.append(lab); fields.append(f)
        titles.append("gamma = %s   (%s)" % (lab, "; ".join(v for v in (status(d, a.rtol), note) if v)))
    have = [k for k, f in enumerate(fields) if f is not None]
    if not have:
        sys.exit("no bank in any run directory (results_h1exp/common/sync.sh <family> --map)")
    # roughness in one number per field: the RMS jump of log10 drag across a mesh edge
    e = np.unique(np.sort(np.concatenate([tri.triangles[:, [0, 1]], tri.triangles[:, [1, 2]], tri.triangles[:, [2, 0]]]), axis=1), axis=0)
    print("%-10s %12s %12s %14s" % ("gamma", "min log10", "max log10", "RMS edge jump"))
    for k in have:
        print("%-10s %12.2f %12.2f %14.4f" % (labs[k], fields[k].min(), fields[k].max(), np.sqrt(np.mean((fields[k][e[:, 0]] - fields[k][e[:, 1]]) ** 2))))
    # the step from each gamma to the next smaller one that has a field
    steps, stitles = [], []
    for i, j in zip(have[:-1], have[1:]):
        steps.append(fields[j] - fields[i]); stitles.append("gamma %s  ->  %s" % (labs[i], labs[j]))
    for name, box in [("continent", None)] + boxes:
        grid(tri, x, y, fields, titles, box, "viridis", a.log_range[0], a.log_range[1],
             "log10 drag coefficient [Pa s/m]", "%s_%s.png" % (a.out, name))
        if steps:
            grid(tri, x, y, steps, stitles, box, "RdBu_r", -a.step_range, a.step_range,
                 "change in log10 drag coefficient", "%s_%s_step.png" % (a.out, name))


if __name__ == "__main__":
    main()
