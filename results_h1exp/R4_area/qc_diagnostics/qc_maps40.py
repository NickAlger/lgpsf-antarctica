#!/usr/bin/env python
"""Per-row qcE of the area study (R4) on albmap_40, as a field on each mesh (2026-11-01; see README.md here).

qcE over a row set S = sqrt(sum_S num / sum_S den), num / den from the fits' per-row QC sidecars
(tools/fitdump.py load_qc; fit_c<call>_k<N>.qc.rank<r>); a single row's qcE is sqrt(num_i / den_i), as production computes it
(no pooling).  Rows are placed at their nodes: the sidecar's gid is the beta ordering, which indexes the --write-beta-x/y
coordinates (B3_coords/albmap40 for the continent, inputs/coords40/ for the discs).

  python qc_maps40.py [--k 100]        -> qc_maps40.png, and the qcE table on stdout (qc_maps40.txt)

Top row: the continent and each disc's own fit.  Bottom row: the continental fit in each disc's window, with its qcE over the
rows inside the circle.  Inputs: R4_area/<run>/fitdump/*.qc.rank* (synced separately, see README.md), the coordinates above.
Peak memory ~1.1 GB, ~30 s.
"""
import argparse, os, sys
import numpy as np
import matplotlib; matplotlib.use("Agg"); import matplotlib.pyplot as plt; import matplotlib.tri as mtri
from scipy.spatial import cKDTree, Delaunay
HERE = os.path.dirname(os.path.abspath(__file__)); RES = os.path.normpath(os.path.join(HERE, "..", ".."))
sys.path.insert(0, os.path.join(RES, "..", "tools"))
import fitdump
from petsc_vec import read_vec

CX, CY = -1375., -150.            # the discs' centre (km), R4_area/run.sh
DISCS = [300, 500, 1000, 2000]
VR = (np.log10(0.02), np.log10(1.0))


def rows(prefix, xf, yf, k):
    tag, g, num, den, nq = fitdump.load_qc(prefix, k=k)
    x, y = read_vec(xf), read_vec(yf)
    return x[g], y[g], num, den


def tri_of(x, y):
    """Delaunay of the nodes without the triangles that bridge a gap (longest edge > 3x the local node spacing)."""
    P = np.c_[x, y]; s = Delaunay(P).simplices; h = cKDTree(P).query(P, k=2)[0][:, 1]
    e = np.stack([np.hypot(*(P[s[:, (j + 1) % 3]] - P[s[:, j]]).T) for j in range(3)], 1).max(1)
    return mtri.Triangulation(x, y, s, mask=e > 3 * h[s].max(1))


qc = lambda n, d: np.sqrt(n.sum() / d.sum())
rowqc = lambda n, d: np.sqrt(n / np.where(d > 0, d, np.nan))


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--k", type=int, default=100, help="probe count (10 / 25 / 55 / 100)")
    ap.add_argument("--out", default=os.path.join(HERE, "qc_maps40.png"))
    a = ap.parse_args()
    cx, cy, cn, cd = rows(RES + "/R4_area/albmap40/fitdump/fit", RES + "/B3_coords/albmap40/x.petsc", RES + "/B3_coords/albmap40/y.petsc", a.k)
    print(f"N = {a.k}\ncontinent: {cx.size} rows, qcE {qc(cn, cd):.4f}")
    D = {}
    for r in DISCS:
        x, y, n, d = rows(RES + f"/R4_area/r{r}/fitdump/fit", HERE + f"/../inputs/coords40/r{r}_x.petsc", HERE + f"/../inputs/coords40/r{r}_y.petsc", a.k)
        inside = np.hypot(cx - CX, cy - CY) <= r
        D[r] = dict(x=x, y=y, n=n, d=d, inside=inside)
        print(f"r{r}: {x.size} rows, qcE {qc(n, d):.4f}; the continental fit over its {inside.sum()} rows inside the circle {qc(cn[inside], cd[inside]):.4f}")

    fig, AX = plt.subplots(2, 5, figsize=(27, 11), gridspec_kw=dict(width_ratios=[1.5, 1, 1, 1, 1]))
    AX[1, 0].axis("off")
    CTRI = tri_of(cx, cy); cq = np.log10(rowqc(cn, cd)); th = np.linspace(0, 2 * np.pi, 300)
    kw = dict(vmin=VR[0], vmax=VR[1], cmap="magma_r", shading="gouraud", rasterized=True)
    im = AX[0, 0].tripcolor(CTRI, cq, **kw)
    for r in DISCS:
        AX[0, 0].plot(CX + r * np.cos(th), CY + r * np.sin(th), "c-", lw=0.8)
    AX[0, 0].set_title(f"continent: qcE {qc(cn, cd):.3f} (N = {a.k}; per row)", fontsize=10)
    for j, r in enumerate(DISCS):
        e = D[r]; p = 1.05 * r
        top, bot = AX[0, j + 1], AX[1, j + 1]
        top.tripcolor(tri_of(e["x"], e["y"]), np.log10(rowqc(e["n"], e["d"])), **kw)
        top.set_title(f"r{r}, its own fit: qcE {qc(e['n'], e['d']):.3f}", fontsize=10)
        bot.tripcolor(CTRI, cq, **kw)
        bot.set_title(f"continental fit, rows inside r{r}: qcE {qc(cn[e['inside']], cd[e['inside']]):.3f}", fontsize=10)
        for ax in (top, bot):
            ax.plot(CX + r * np.cos(th), CY + r * np.sin(th), "c-", lw=0.8)
            ax.set_xlim(CX - p, CX + p); ax.set_ylim(CY - p, CY + p)
    for ax in AX.ravel():
        ax.set_aspect("equal"); ax.set_xticks([]); ax.set_yticks([])
    cb = fig.colorbar(im, ax=AX, shrink=0.8); t = [0.02, 0.05, 0.1, 0.2, 0.5, 1.0]
    cb.set_ticks(np.log10(t)); cb.set_ticklabels([str(v) for v in t]); cb.set_label("per-row qcE")
    fig.savefig(a.out, dpi=70, bbox_inches="tight"); print("wrote", a.out)


if __name__ == "__main__":
    main()
