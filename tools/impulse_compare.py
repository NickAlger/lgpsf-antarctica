#!/usr/bin/env python
"""Compare the true impulse responses (ymir --spectral impulse) across meshes: the
function-space check of the M3 design.  phi = M^-1 H_d M^-1 e_i is a FUNCTION (X), so
away from the node it should agree between meshes up to discretization error; the node's
own value is a mass-scaled spike and is expected to change with the mesh.  A wrong mass
scaling shows up as an order-of-magnitude jump between meshes (Nick, 2026-09-22).

  impulse_compare.py <dir_coarse> <dir_fine> [--radius 60] [--exclude 2.0] [--k 0,1,2]

Each dir holds impulse.txt, phi_<k>.petsc, coords_x.petsc, coords_y.petsc (the driver's own
coordinates, the mesh frame; --write-beta-x/y is the map frame, ~18 km off, never mixed in).  For each
response k: the fine phi is interpolated (P1, Delaunay on the fine node cloud) at the
coarse nodes inside `radius` km of the node and outside `exclude` x (the coarse mesh's
local spacing) of it; reported: the peak |phi| on each mesh (with the node's own value
shown separately), the relative L2 difference over the window, and the relative
difference of the window integrals (the mass-weighted sums, the quantity a wrong M would
scale).
"""
import argparse, os, sys
import numpy as np
from scipy.spatial import cKDTree
from scipy.interpolate import LinearNDInterpolator


def vec(p):
    return np.fromfile(p, dtype=">f8", offset=8)


def load(d):
    x, y = vec(os.path.join(d, "coords_x.petsc")), vec(os.path.join(d, "coords_y.petsc"))   # the mesh frame (ant_spectral.h): never --write-beta-x/y here
    rows = [l.split() for l in open(os.path.join(d, "impulse.txt")) if not l.startswith("#")]
    info = {int(r[0]): dict(node=int(r[1]), x=float(r[2]), y=float(r[3]), own=float(r[7]), mx=float(r[8]), mn=float(r[9]), mass=float(r[10])) for r in rows}
    return x, y, info


def local_spacing(x, y):
    d, _ = cKDTree(np.c_[x, y]).query(np.c_[x, y], k=2)
    return d[:, 1]


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("coarse"); ap.add_argument("fine")
    ap.add_argument("--radius", type=float, default=60.0); ap.add_argument("--exclude", type=float, default=2.0)
    ap.add_argument("--k", default=None)
    a = ap.parse_args()
    xc, yc, ic = load(a.coarse); xf, yf, jf = load(a.fine)
    hc = local_spacing(xc, yc)
    ks = [int(s) for s in a.k.split(",")] if a.k else sorted(ic)
    print("coarse %s: %d nodes, median spacing %.2f km; fine %s: %d nodes, median spacing %.2f km" %
          (a.coarse, xc.size, np.median(hc), a.fine, xf.size, np.median(local_spacing(xf, yf))))
    for k in ks:
        pc = vec(os.path.join(a.coarse, "phi_%02d.petsc" % k)); pf = vec(os.path.join(a.fine, "phi_%02d.petsc" % k))
        c, f = ic[k], jf[k]
        interp = LinearNDInterpolator(np.c_[xf, yf], pf)
        r = np.hypot(xc - c["x"], yc - c["y"])
        hn = hc[c["node"]]
        win = (r < a.radius) & (r > a.exclude * hn)
        pfc = interp(np.c_[xc[win], yc[win]])
        ok = np.isfinite(pfc)
        pcw, pfw = pc[win][ok], pfc[ok]
        # window integrals with the coarse mesh's nodal areas (~ spacing^2 as a proxy for the lumped mass)
        w = hc[win][ok] ** 2
        l2 = np.linalg.norm(pcw - pfw) / max(np.linalg.norm(pfw), 1e-300)
        ic_, if_ = np.sum(w * pcw), np.sum(w * pfw)
        print("k=%d  node coarse %d at (%.1f, %.1f), fine %d at (%.1f, %.1f), %.2f km apart" %
              (k, c["node"], c["x"], c["y"], f["node"], f["x"], f["y"], np.hypot(c["x"] - f["x"], c["y"] - f["y"])))
        print("     own value (mass-scaled spike, mesh-dependent): coarse %.4e (mass %.3e)  fine %.4e (mass %.3e)  ratio %.3f  (mass ratio %.3f)" %
              (c["own"], c["mass"], f["own"], f["mass"], c["own"] / f["own"] if f["own"] else float("nan"), c["mass"] / f["mass"]))
        pk_c = np.max(np.abs(pcw)); pk_f = np.max(np.abs(pfw))
        print("     window r in (%.1f, %.0f) km, %d coarse nodes: peak |phi| coarse %.4e  fine(at coarse nodes) %.4e  ratio %.3f" %
              (a.exclude * hn, a.radius, ok.sum(), pk_c, pk_f, pk_c / pk_f if pk_f else float("nan")))
        print("     relative L2 difference %.3f ; window integral ratio coarse/fine %.3f" % (l2, ic_ / if_ if if_ else float("nan")))


if __name__ == "__main__":
    main()
