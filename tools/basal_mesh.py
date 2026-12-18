#!/usr/bin/env python
"""The exact basal mesh for plotting: ymir's basal-face spectral elements
(ant_map_solve --dump-basal-mesh PREFIX), each (N+1)x(N+1) node patch split
into its N^2 GLL sub-quads and each sub-quad into two triangles, on the node
set of a --field-dump basal file.  Replaces the Delaunay triangulation of the
node cloud, which bridges bays and inlets and has to be masked by edge length.

Dump format (one file per rank, elements are owned by exactly one rank):
  <prefix>_elem.rank<r>    header "# N=<order> nelem=<count>", then one line
                           per element: the (N+1)^2 node coordinates "x y ..."
                           in tensor order (first in-face direction fastest)
  <prefix>_elemid.rank<r>  same layout, the nodes' global ids in the basal
                           cvec numbering (= the --save-beta Vec order); not
                           needed here, the nodes are matched by (x, y)

The coordinates are the same numbers the field dump writes (same coordinate
function in ymir), so the match is exact up to the metres->km rescale.

Usage:
  from basal_mesh import load_mesh
  tri = load_mesh(elem_prefix, x, y)          # matplotlib.tri.Triangulation
The plotting scripts pick it up through plot_beta_field.triangulation() when
ANT_BASAL_MESH=<elem_prefix> is in the environment.  Command line:
  basal_mesh.py --elem PREFIX --dump FDPREFIX [--out mesh_vs_delaunay.png]
validates the match and draws the field on the exact mesh vs the Delaunay.
"""
import argparse
import glob
import hashlib
import os
import re
import sys

import numpy as np
import matplotlib.tri as mtri
from scipy.spatial import cKDTree


def _rank_files(prefix, kind):
    files = glob.glob("%s_%s.rank*" % (prefix, kind))
    files.sort(key=lambda f: int(re.search(r"rank(\d+)$", f).group(1)))
    return files


def read_elements(elem_prefix):
    """N, coords (nelem, N+1, N+1, 2) indexed [element, slow, fast, xy] in the
    dump's units, and the per-rank element counts."""
    files = _rank_files(elem_prefix, "elem")
    if not files:
        raise FileNotFoundError("no files match %s_elem.rank*" % elem_prefix)
    N, blocks, per_rank = None, [], []
    for f in files:
        with open(f) as fh:
            m = re.match(r"#\s*N=(\d+)\s+nelem=(\d+)", fh.readline())
        assert m, "bad header in %s" % f
        n, ne = int(m.group(1)), int(m.group(2))
        assert N is None or n == N, "order differs across ranks (%d vs %d)" % (n, N)
        N = n
        per_rank.append(ne)
        if ne == 0:
            continue
        d = np.loadtxt(f, comments="#", ndmin=2)
        assert d.shape == (ne, 2 * (N + 1) ** 2), (f, d.shape, ne)
        blocks.append(d)
    coords = np.vstack(blocks).reshape(-1, N + 1, N + 1, 2)
    return N, coords, per_rank


def element_triangles(idx):
    """idx (nelem, N+1, N+1) node ids -> (nelem * N^2 * 2, 3) triangles, element
    by element, every sub-quad cut along its (fast, slow) -> (fast+1, slow+1)
    diagonal."""
    c00, c10 = idx[:, :-1, :-1], idx[:, :-1, 1:]
    c01, c11 = idx[:, 1:, :-1], idx[:, 1:, 1:]
    t = np.stack([np.stack([c00, c10, c11], -1), np.stack([c00, c11, c01], -1)], -2)
    return t.reshape(-1, 3)


def _node_key(x, y):
    h = hashlib.sha1()
    h.update(np.ascontiguousarray(x, dtype=float).tobytes())
    h.update(np.ascontiguousarray(y, dtype=float).tobytes())
    return "%d:%s" % (x.size, h.hexdigest())


def build_triangles(elem_prefix, node_x, node_y, tol=1e-6, verbose=True):
    """Match the element nodes to (node_x, node_y) and return (triangles, info)."""
    N, coords, per_rank = read_elements(elem_prefix)
    nelem = coords.shape[0]
    xy = coords.reshape(-1, 2)
    # the field-dump readers rescale metres to km when |x| > 1e5; follow the node frame
    big_e, big_n = np.abs(xy[:, 0]).max() > 1.0e5, np.abs(node_x).max() > 1.0e5
    if big_e and not big_n:
        xy = xy / 1.0e3
    elif big_n and not big_e:
        xy = xy * 1.0e3
    dist, idx = cKDTree(np.column_stack([node_x, node_y])).query(xy)
    nbad = int((dist > tol).sum())
    if nbad:
        raise ValueError("basal_mesh: %d of %d element nodes have no field-dump node within "
                         "%g (max distance %.3g): different mesh, rank count or frame?"
                         % (nbad, xy.shape[0], tol, dist.max()))
    idx = idx.reshape(nelem, N + 1, N + 1)
    tri = element_triangles(idx)
    ts = np.sort(tri, axis=1)
    degenerate = (ts[:, 0] == ts[:, 1]) | (ts[:, 1] == ts[:, 2])
    _, first = np.unique(ts, axis=0, return_index=True)
    keep = np.zeros(tri.shape[0], bool)
    keep[first] = True
    ndup = int((~keep).sum())
    keep &= ~degenerate
    tri = tri[keep]
    # a uniform counter-clockwise orientation
    x, y = node_x[tri], node_y[tri]
    area2 = (x[:, 1] - x[:, 0]) * (y[:, 2] - y[:, 0]) - (x[:, 2] - x[:, 0]) * (y[:, 1] - y[:, 0])
    cw = area2 < 0
    tri[cw] = tri[cw][:, ::-1]
    info = dict(N=N, nelem=nelem, per_rank=per_rank, nodes_matched=int(xy.shape[0]),
                max_match_dist=float(dist.max()), ntri=int(tri.shape[0]),
                ntri_expected=int(nelem * N * N * 2), nduplicate=ndup,
                ndegenerate=int(degenerate.sum()), nflipped=int(cw.sum()),
                nodes_used=int(np.unique(tri).size))
    if verbose:
        print("basal_mesh: %s: N=%d, %d elements on %d ranks, %d/%d element nodes matched "
              "(max distance %.2g), %d triangles (expected %d; %d duplicate, %d degenerate "
              "dropped), %d of %d nodes used"
              % (elem_prefix, N, nelem, len(per_rank), info["nodes_matched"], xy.shape[0],
                 info["max_match_dist"], info["ntri"], info["ntri_expected"], ndup,
                 info["ndegenerate"], info["nodes_used"], node_x.size))
    return tri, info


def load_mesh(elem_prefix, node_x, node_y, tol=1e-6, verbose=True):
    """matplotlib.tri.Triangulation of (node_x, node_y) with the exact mesh's
    triangles; cached in <elem_prefix>_tri.npz keyed on the node arrays."""
    node_x = np.ascontiguousarray(node_x, dtype=float)
    node_y = np.ascontiguousarray(node_y, dtype=float)
    cache = elem_prefix + "_tri.npz"
    key = _node_key(node_x, node_y)
    tri = None
    if os.path.exists(cache):
        try:
            z = np.load(cache)
            if str(z["key"]) == key:
                tri = z["triangles"]
                if verbose:
                    print("basal_mesh: %s (cached): N=%d, %d elements, %d triangles"
                          % (elem_prefix, int(z["N"]), int(z["nelem"]), tri.shape[0]))
        except Exception as e:                      # a stale or foreign cache: rebuild
            print("basal_mesh: ignoring cache %s (%s)" % (cache, e))
    if tri is None:
        tri, info = build_triangles(elem_prefix, node_x, node_y, tol, verbose)
        try:
            np.savez(cache, triangles=tri, N=info["N"], nelem=info["nelem"], key=key)
        except OSError as e:
            print("basal_mesh: could not write cache %s (%s)" % (cache, e))
    return mtri.Triangulation(node_x, node_y, tri)


def validate(elem_prefix, node_x, node_y, tol=1e-6):
    """The checks of the 2026-09-08 validation: every element node matched, the
    triangle count, and no triangle edge longer than its element's diagonal."""
    tri, info = build_triangles(elem_prefix, node_x, node_y, tol, verbose=True)
    N, nelem = info["N"], info["nelem"]
    _, coords, _ = read_elements(elem_prefix)
    xy = coords.reshape(nelem, -1, 2)
    if np.abs(xy[..., 0]).max() > 1.0e5 and np.abs(node_x).max() <= 1.0e5:
        xy = xy / 1.0e3
    diag = np.hypot(np.ptp(xy[..., 0], axis=1), np.ptp(xy[..., 1], axis=1))   # per element
    x, y = node_x[tri], node_y[tri]
    edge = np.max([np.hypot(x[:, i] - x[:, j], y[:, i] - y[:, j])
                   for i, j in ((0, 1), (1, 2), (2, 0))], axis=0)
    ok = info["ntri"] == info["ntri_expected"]
    elem_of_tri = np.repeat(np.arange(nelem), 2 * N * N) if ok else None
    info["max_tri_edge"] = float(edge.max())
    info["max_elem_diag"] = float(diag.max())
    info["median_elem_diag"] = float(np.median(diag))
    info["n_edge_gt_elem"] = int((edge > diag[elem_of_tri] * (1 + 1e-9)).sum()) if ok else -1
    print("basal_mesh validate: count %s (%d == %d x %d^2 x 2), longest triangle edge %.3f, "
          "element diagonals median %.3f max %.3f, triangles with an edge longer than their "
          "element's diagonal: %d" % ("OK" if ok else "MISMATCH", info["ntri"], nelem, N,
                                       info["max_tri_edge"], info["median_elem_diag"],
                                       info["max_elem_diag"], info["n_edge_gt_elem"]))
    return tri, info


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--elem", required=True, help="--dump-basal-mesh prefix")
    ap.add_argument("--dump", required=True, help="--field-dump prefix (basal files)")
    ap.add_argument("--out", default=None, help="figure: the field on the exact mesh vs the Delaunay")
    ap.add_argument("--max-edge", type=float, default=25.0, help="Delaunay mask [km] for the comparison")
    ap.add_argument("--law", choices=["exp", "atan"], required=True,
                    help="the friction law of the dumped beta (atan: the isaac2015 bounds)")
    ap.add_argument("--region", type=float, nargs=4, default=None, help="x0 x1 y0 y1 [km] zoom")
    ap.add_argument("--dpi", type=int, default=140)
    a = ap.parse_args()
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    from plot_beta_field import read_dump
    from plot_beta_iterates import stored_to_log10_si

    x, y, beta, _ = read_dump(a.dump)
    tri, info = validate(a.elem, x, y)
    load_mesh(a.elem, x, y, verbose=False)          # leave the cache for the plotting scripts
    if not a.out:
        return
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    import plot_beta_field
    plot_beta_field.set_basal_mesh(None)
    dl = plot_beta_field.triangulation(x, y, a.max_edge)
    exact = mtri.Triangulation(x, y, tri)
    val = stored_to_log10_si(beta, a.law, 3.15e-1, 3.15e14, 1.0)
    lo, hi = np.percentile(val, [0.5, 99.5])
    fig, axs = plt.subplots(1, 2, figsize=(17, 8.5))
    for ax, t, title in ((axs[0], exact, "exact basal mesh: %d elements, N=%d, %d triangles"
                          % (info["nelem"], info["N"], info["ntri"])),
                         (axs[1], dl, "Delaunay of the nodes, edges > %g km masked (%d triangles)"
                          % (a.max_edge, int((~dl.mask).sum())))):
        pc = ax.tripcolor(t, val, vmin=lo, vmax=hi, cmap="viridis", shading="gouraud", rasterized=True)
        ax.triplot(t, color="k", lw=0.08, alpha=0.5)
        ax.set_aspect("equal"); ax.set_title(title, fontsize=10)
        if a.region:
            ax.set_xlim(a.region[0], a.region[1]); ax.set_ylim(a.region[2], a.region[3])
        ax.set_xlabel("x [km]"); ax.set_ylabel("y [km]")
        fig.colorbar(pc, ax=ax, fraction=0.04, pad=0.02, label="log10 beta_SI [Pa s/m]")
    fig.suptitle("%s on %s" % (os.path.basename(a.dump), os.path.basename(a.elem)), fontsize=11)
    fig.tight_layout()
    fig.savefig(a.out, dpi=a.dpi)
    print("wrote", a.out)


if __name__ == "__main__":
    main()
