"""The compact plotting mesh: results/common/mesh/<mesh>_basal.npz holds the basal node
coordinates in --save-beta order and the exact spectral-element triangulation, so any basal
field (a beta bank entry, a dump, a fit-dump quantity) can be drawn on the mesh the solver
used, without the 400 MB per-rank element dumps it was built from."""
import os
import numpy as np
import matplotlib.tri as mtri

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
DEFAULT = os.path.join(ROOT, "results", "common", "mesh", "albmap75_basal.npz")


def load(path=DEFAULT):
    """Return (x, y, Triangulation, note); x, y in km."""
    z = np.load(path)
    x, y = z["x"], z["y"]
    tri = mtri.Triangulation(x, y, z["triangles"])
    return x, y, tri, str(z["note"]) if "note" in z.files else ""


def boundary_edges(tri):
    """Edges that belong to exactly one triangle (the ice margin), as an (m, 2) index array."""
    t = tri.triangles
    e = np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]])
    e.sort(axis=1)
    e, cnt = np.unique(e, axis=0, return_counts=True)
    return e[cnt == 1]
