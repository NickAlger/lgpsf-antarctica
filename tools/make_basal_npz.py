#!/usr/bin/env python3
"""Build the compact plotting mesh results_h1exp/common/mesh/<mesh>_basal.npz (tools/basalmesh.py: x, y in km in the
--save-beta order, the exact spectral-element triangulation, a note) from an I7 impulse job's coordinate dumps and its
basal element dump (--dump-basal-mesh), e.g. for albmap_40 (2026-10-11, the tag H campaign; the albmap_75 file was made the
same way on 2026-09-17):

    python tools/make_basal_npz.py --imp results_h1exp/I7_impulse/albmap40_map --out results_h1exp/common/mesh/albmap40_basal.npz \\
        --note "albmap_40 (1,190,403 basal nodes), coordinates and element dump of I7_impulse/albmap40_map (job 3587035)"
"""
import argparse, os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import basal_mesh, petsc_vec


def triangles_from_ids(prefix, n):
    """(nelem * N^2 * 2, 3) triangles from <prefix>_elemid.rank* (one line per basal face element: its (N+1)^2 global node ids
    in the --save-beta order, the face's tensor order), split as basal_mesh.element_triangles does."""
    import glob, re
    fs = sorted(glob.glob(prefix + "_elemid.rank*"), key=lambda f: int(f.rsplit("rank", 1)[1])); B = []; N = None
    for f in fs:
        h = open(f).readline(); ne = int(re.search(r"nelem=(\d+)", h).group(1)); N = int(re.search(r"N=(\d+)", h).group(1))
        if ne:
            B.append(np.loadtxt(f, comments="#", ndmin=2, dtype=np.int64))
    I = np.vstack(B)
    assert I.min() == 0 and I.max() == n - 1 and np.unique(I).size == n, "element ids do not cover the %d nodes" % n
    return basal_mesh.element_triangles(I.reshape(-1, N + 1, N + 1))


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--imp", required=True, help="the I7 directory: coords_x.petsc, coords_y.petsc, mesh/basal_elem.rank*")
    ap.add_argument("--out", required=True); ap.add_argument("--note", default="")
    ap.add_argument("--ids", action="store_true", help="triangulate from the element dump's global node ids (<prefix>_elemid.rank*) "
                    "instead of matching coordinates; identical to the coordinate route on albmap_40 (2026-11-02), and the route "
                    "that works for R9's setup-only dumps, whose element coordinates do not match --write-beta-x's")
    a = ap.parse_args()
    x = petsc_vec.read_vec(os.path.join(a.imp, "coords_x.petsc")); y = petsc_vec.read_vec(os.path.join(a.imp, "coords_y.petsc"))
    if a.ids:
        T = triangles_from_ids(os.path.join(a.imp, "mesh", "basal"), x.size)
    else:
        T = basal_mesh.load_mesh(os.path.join(a.imp, "mesh", "basal"), x, y).triangles
    os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
    np.savez_compressed(a.out, x=x, y=y, triangles=T.astype(np.int32), note=a.note)
    tri = T
    print("wrote %s: %d nodes, %d triangles, %.1f MB" % (a.out, x.size, tri.shape[0], os.path.getsize(a.out) / 1e6))


if __name__ == "__main__":
    main()
