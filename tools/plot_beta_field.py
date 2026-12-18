#!/usr/bin/env python
"""Plot basal-friction fields from ant_map_solve --field-dump files.

A field dump is <prefix>_basal.rankNN with "x y z beta mass" per owned basal
node (x, y in km, polar-stereographic frame of the ALBMAP netCDF; beta in
ymir's log parameterization: beta_SI = exp(beta) * m0/(l0^2 t0)).  The
"truth" (the balance-velocity heuristic ant_init_beta) is recomputed from the
netCDF at the dumped nodes, in the same units, so MAP and truth are directly
comparable.

Usage:
  plot_beta_field.py --dump PREFIX --label "..." [--dump PREFIX --label ...]
                     --out FIG.png [--region x0 x1 y0 y1] [--continent]

  --continent : one row per dump over the whole domain (scatter), plus truth
  --region    : zoom box in km (default: the PIG 2457 footprint); tripcolor

Run under the tttt env (matplotlib, scipy).
"""
import argparse
import glob
import os
import re
import sys

import numpy as np
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import matplotlib.tri as mtri
from scipy.io import netcdf_file
from scipy.interpolate import RegularGridInterpolator

NC = os.path.join(os.environ.get("YMIR_REPO", os.path.expanduser("~/repos/ymir-uqice")), "example/antarctica/velocitydata/ymir_albmap.nc")
L0, T0, M0 = 1.0e3, 31557600.0, 1.0e24          # ant_units.h
BETA_SCALE = M0 / (L0 * L0 * T0)                  # Pa s / m per unit of exp(beta)
BETA_MIN_SI, BETA_MAX_SI = 1.0e9, 1.0e11          # the ini's beta-min / beta-max
BALU_MIN_SI, BALU_MAX_SI = 1.0e-7, 1.0e-4         # m/s, ant_units.h
PIG_BOX = (-1800.0, -980.0, -410.0, 105.0)        # km, the 2457 mesh footprint


def read_dump(prefix, beta_petsc=None):
    """Ranks in NUMERIC order: with beta_petsc, a PETSc binary Vec written by
    --save-beta in a run at the same rank count on the same mesh (the p4est
    partition is deterministic), the vector's global ordering is the
    concatenation of each rank's owned basal nodes in rank order, so the dump
    supplies the coordinates and the vector the field."""
    files = glob.glob(prefix + "_basal.rank*")
    if not files:
        sys.exit("no files match %s_basal.rank*" % prefix)
    files.sort(key=lambda f: int(re.search(r"rank(\d+)$", f).group(1)))
    d = np.vstack([np.loadtxt(f) for f in files])
    x, y, beta, mass = d[:, 0], d[:, 1], d[:, 3], d[:, 4]
    if np.abs(x).max() > 1.0e5:                    # metres -> km
        x, y = x / 1e3, y / 1e3
    if beta_petsc:
        hdr = np.fromfile(beta_petsc, dtype=">i4", count=2)
        assert hdr[0] == 1211214, "not a PETSc Vec: %s" % beta_petsc
        v = np.fromfile(beta_petsc, dtype=">f8", offset=8)
        assert v.size == hdr[1] == x.size, (v.size, hdr[1], x.size)
        beta = v
    return x, y, beta, mass


def log10_beta_si(beta_stored):
    return beta_stored / np.log(10.0) + np.log10(BETA_SCALE)


# Isaac et al. (2015) Figures 3 and 7 plot exp(beta)^(1/3) in (Pa/(km/a))^(1/3),
# low = red, high = blue.  Their Robin coefficient exp(beta) is our beta_SI
# [Pa s/m] expressed per (km/a): 1 Pa s/m = (1e3 m/km)/(3.15576e7 s/a) Pa/(km/a).
PA_PER_KM_A = 1.0e3 / 31557600.0


def paper_cbrt(log10_beta_si_val):
    """(beta [Pa/(km/a)])^(1/3) from log10 beta_SI [Pa s/m]."""
    return np.cbrt(10.0 ** log10_beta_si_val * PA_PER_KM_A)


_truth_interp = None


def truth_log10_beta(x_km, y_km):
    """ant_init_beta from the netCDF balance-velocity magnitude (m/a)."""
    global _truth_interp
    if _truth_interp is None:
        f = netcdf_file(NC, mmap=True)
        x1 = np.array(f.variables["x1"][:], dtype=float)
        y1 = np.array(f.variables["y1"][:], dtype=float)
        balu = np.array(f.variables["balvelmag"][:], dtype=float)   # (ny, nx), m/a
        _truth_interp = RegularGridInterpolator((y1, x1), balu, bounds_error=False,
                                                fill_value=0.0)
    v = _truth_interp(np.c_[y_km * 1e3, x_km * 1e3]) / T0   # m/s
    v = np.clip(v, BALU_MIN_SI, BALU_MAX_SI)
    lo, hi = np.log(BALU_MIN_SI), np.log(BALU_MAX_SI)
    beta = BETA_MIN_SI + (hi - np.log(v)) / (hi - lo) * (BETA_MAX_SI - BETA_MIN_SI)
    return np.log10(beta)


# The exact basal mesh (ant_map_solve --dump-basal-mesh PREFIX, read by basal_mesh.py):
# ANT_BASAL_MESH=<prefix> in the environment, or set_basal_mesh(prefix), makes
# triangulation() return the spectral elements' GLL sub-quad triangles on the dump's
# nodes instead of a Delaunay of the node cloud (which bridges bays and inlets and is
# masked by edge length).  Callers keep their signature; the fallback stays.
_basal_mesh = os.environ.get("ANT_BASAL_MESH") or None


def set_basal_mesh(elem_prefix):
    """Use <elem_prefix>_elem.rank* for every later triangulation(); None = Delaunay."""
    global _basal_mesh
    _basal_mesh = elem_prefix or None


def triangulation(x, y, max_edge_km, elem_prefix=None):
    """Triangulation of the basal nodes: the exact mesh when an element dump is set
    (elem_prefix argument, set_basal_mesh, or ANT_BASAL_MESH), else the Delaunay with
    triangles longer than max_edge_km [km] masked."""
    prefix = elem_prefix or _basal_mesh
    if prefix:
        sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
        from basal_mesh import load_mesh
        print("triangulation: exact basal mesh %s" % prefix)
        return load_mesh(prefix, x, y)
    tri = mtri.Triangulation(x, y)
    t = tri.triangles
    e = np.max([np.hypot(x[t[:, i]] - x[t[:, j]], y[t[:, i]] - y[t[:, j]])
                for i, j in ((0, 1), (1, 2), (2, 0))], axis=0)
    tri.set_mask(e > max_edge_km)
    print("triangulation: Delaunay of %d nodes, %d of %d triangles with an edge > %g km masked "
          "(set ANT_BASAL_MESH=<--dump-basal-mesh prefix> for the exact mesh)"
          % (x.size, int((e > max_edge_km).sum()), t.shape[0], max_edge_km))
    return tri


def panel_field(ax, x, y, val, title, vmin, vmax, cmap, region, max_edge):
    tri = triangulation(x, y, max_edge)
    pc = ax.tripcolor(tri, val, vmin=vmin, vmax=vmax, cmap=cmap, shading="gouraud")
    ax.set_aspect("equal")
    ax.set_xlim(region[0], region[1]); ax.set_ylim(region[2], region[3])
    ax.set_title(title, fontsize=10)
    ax.set_xlabel("x [km]"); ax.set_ylabel("y [km]")
    return pc


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--dump", action="append", required=True)
    ap.add_argument("--label", action="append", default=[])
    ap.add_argument("--out", required=True)
    ap.add_argument("--region", type=float, nargs=4, default=PIG_BOX)
    ap.add_argument("--continent", action="store_true")
    ap.add_argument("--paper-style", action="store_true",
                    help="Isaac et al. (2015) Fig. 3/7 convention: exp(beta)^(1/3) in "
                         "(Pa/(km/a))^(1/3), red = low, blue = high (continent view)")
    ap.add_argument("--paper-range", type=float, nargs=2, default=None,
                    help="colorbar limits in (Pa/(km/a))^(1/3) for --paper-style "
                         "(default: the data's own range)")
    ap.add_argument("--beta-petsc", action="append", default=None,
                    help="per --dump (repeat; '-' = use the dump's own beta): a PETSc Vec "
                         "from --save-beta of a run at the same rank count, plotted on the "
                         "dump's coordinates")
    ap.add_argument("--max-edge", type=float, action="append", default=None,
                    help="per --dump (repeat): mask Delaunay triangles with an edge longer "
                         "than this [km]; default 25 (PIG 2457 has 3-16 km elements; the "
                         "continental meshes need ~100 in the interior)")
    a = ap.parse_args()
    labels = a.label + ["dump %d" % i for i in range(len(a.label), len(a.dump))]
    edges = (a.max_edge or []) + [25.0] * (len(a.dump) - len(a.max_edge or []))
    bp = (a.beta_petsc or []) + ["-"] * (len(a.dump) - len(a.beta_petsc or []))
    dumps = [read_dump(p, None if b == "-" else b) for p, b in zip(a.dump, bp)]
    vmin, vmax = np.log10(BETA_MIN_SI), np.log10(BETA_MAX_SI)
    seq, div = "cividis", "RdBu_r"

    if a.paper_style:
        x, y, b, _ = dumps[0]
        q = paper_cbrt(log10_beta_si(b))
        qt = paper_cbrt(truth_log10_beta(x, y))
        lo, hi = a.paper_range if a.paper_range else (min(q.min(), qt.min()), max(q.max(), qt.max()))
        fig, axs = plt.subplots(1, 2, figsize=(13, 6.4))
        for ax, val, title in ((axs[0], q, labels[0]), (axs[1], qt, "synthetic truth (balance-velocity heuristic)")):
            order = np.argsort(-val)          # draw low (red) values on top
            pc = ax.scatter(x[order], y[order], c=val[order], s=0.6, vmin=lo, vmax=hi,
                            cmap="RdBu", linewidths=0, rasterized=True)
            ax.set_aspect("equal"); ax.set_title(title, fontsize=10)
            ax.set_xlabel("x [km]"); ax.set_ylabel("y [km]")
            fig.colorbar(pc, ax=ax, fraction=0.04, pad=0.02, label=r"exp($\beta$)$^{1/3}$  [(Pa/(km/a))$^{1/3}$]")
        fig.suptitle("Isaac et al. (2015) Fig. 3 convention: cube root of the Robin coefficient in Pa/(km/a); "
                     "colour range [%.3g, %.3g]" % (lo, hi))
        fig.tight_layout(rect=[0, 0, 1, 0.95])
        fig.savefig(a.out, dpi=150)
        print("wrote", a.out, "range of our field: [%.1f, %.1f], truth: [%.1f, %.1f]" % (q.min(), q.max(), qt.min(), qt.max()))
        return

    if a.continent:
        x, y, b, _ = dumps[0]
        fig, axs = plt.subplots(1, 3, figsize=(18, 6.2))
        lb, lt = log10_beta_si(b), truth_log10_beta(x, y)
        for ax, val, title, cm, lo, hi in (
                (axs[0], lb, labels[0], seq, vmin, vmax),
                (axs[1], lt, "truth (balance-velocity heuristic), same nodes", seq, vmin, vmax),
                (axs[2], lb - lt, "MAP - truth [decades]", div, -1.0, 1.0)):
            order = np.argsort(val) if cm == seq else np.argsort(np.abs(val))
            pc = ax.scatter(x[order], y[order], c=val[order], s=0.6, vmin=lo, vmax=hi,
                            cmap=cm, linewidths=0, rasterized=True)
            ax.set_aspect("equal"); ax.set_title(title, fontsize=10)
            ax.set_xlabel("x [km]"); ax.set_ylabel("y [km]")
            r = a.region
            ax.plot([r[0], r[1], r[1], r[0], r[0]], [r[2], r[2], r[3], r[3], r[2]],
                    "k-", lw=0.8)
            fig.colorbar(pc, ax=ax, fraction=0.04, pad=0.02,
                         label="log10 beta [Pa s/m]" if cm == seq else "decades")
        n = len(x)
        fig.suptitle("basal friction, %d basal nodes; box = PIG 2457 footprint" % n)
        fig.tight_layout(rect=[0, 0, 1, 0.95])
        fig.savefig(a.out, dpi=150)
        print("wrote", a.out)
        return

    # zoom: one row per dump (MAP, truth on those nodes, difference)
    nd = len(dumps)
    fig, axs = plt.subplots(nd, 3, figsize=(17, 6.0 * nd), squeeze=False)
    for i, (x, y, b, _) in enumerate(dumps):
        r = a.region
        sel = (x > r[0] - 50) & (x < r[1] + 50) & (y > r[2] - 50) & (y < r[3] + 50)
        x, y, b = x[sel], y[sel], b[sel]
        lb, lt = log10_beta_si(b), truth_log10_beta(x, y)
        me = edges[i]
        p0 = panel_field(axs[i, 0], x, y, lb, "MAP log10 beta", vmin, vmax, seq, r, me)
        panel_field(axs[i, 1], x, y, lt, "truth on the same nodes", vmin, vmax, seq, r, me)
        p2 = panel_field(axs[i, 2], x, y, lb - lt, "MAP - truth [decades]", -1.0, 1.0,
                         div, r, me)
        axs[i, 0].text(0.0, 1.10, "%s  (%d nodes in view)" % (labels[i], len(x)),
                       transform=axs[i, 0].transAxes, fontsize=11, fontweight="bold",
                       va="bottom")
        fig.colorbar(p0, ax=axs[i, :2].tolist(), orientation="horizontal",
                     fraction=0.045, pad=0.14, label="log10 beta [Pa s/m]")
        fig.colorbar(p2, ax=axs[i, 2], orientation="horizontal", fraction=0.045,
                     pad=0.14, label="decades")
    fig.savefig(a.out, dpi=150, bbox_inches="tight")
    print("wrote", a.out)


if __name__ == "__main__":
    main()
