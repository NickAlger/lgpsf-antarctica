"""Gates for the cross-mesh beta transfer (slice 1).

`ymir_ant_beta_interp` moves a field between two ymir meshes by building a Delaunay
triangulation of the SOURCE basal node cloud and interpolating P1 (barycentric) at
each TARGET node.  Nothing about the meshes is checked -- it sees two point clouds --
so these gates are what stands between us and a silently wrong linearisation point.

    python check_interp.py --from-x A_x.petsc --from-y A_y.petsc \
                           --to-x B_x.petsc --to-y B_y.petsc

Three gates:

  1. P1 exactness.  Interpolating f(x,y) = x must reproduce the target's own x
     coordinates to round-off.  This is unforgiving: it fails if the point location,
     the barycentric weights, or the DOF ordering of ANY vector is wrong.

  2. Resolution.  Interpolating sin(2*pi*x/L)sin(2*pi*y/L) for several L shows where
     P1 on this source cloud stops resolving.  The ymir meshes are strongly GRADED --
     node spacing runs from ~1 km at the margin to ~35 km in thick interior ice -- so
     a single "error" number is meaningless; what matters is that beta's own structure
     is coarser than the LOCAL spacing, and the source and target meshes are built by
     the same graded rule, so their spacings agree pointwise.

  3. Bridging.  Delaunay spans holes: a target node sitting over a bay or an ice-free
     gap in the source cloud gets values carried across it.  The detector is the
     longest side of the containing triangle divided by the LOCAL source spacing --
     NOT a global median, which on a graded mesh flags the coarse interior and misses
     actual slivers.
"""
import argparse
import os
import subprocess
import sys

import numpy as np
from scipy.spatial import Delaunay, cKDTree

from petsc_vec import read_vec, write_vec

YMIR_REPO = os.environ.get('YMIR_REPO', os.path.expanduser('~/repos/ymir-uqice'))
PETSC_DIR = os.environ.get('PETSC_DIR', os.path.expanduser('~/repos/petsc'))
YMIR = os.path.join(YMIR_REPO, 'arch-opt/example/antarctica')
INTERP = os.path.join(YMIR, '.libs/ymir_ant_beta_interp')
MPIEXEC = os.path.join(PETSC_DIR, 'arch-linux-c-debug/bin/mpiexec')
LIBS = ':'.join([
    os.path.join(PETSC_DIR, 'arch-linux-c-opt/lib'),
    os.path.join(YMIR_REPO, 'arch-opt/src/.libs'),
    os.path.join(YMIR_REPO, 'arch-opt/mangll/src/.libs'),
    os.path.join(YMIR_REPO, 'arch-opt/p4est/src/.libs'),
    os.path.join(YMIR_REPO, 'arch-opt/sc/src/.libs'),
    os.path.join(PETSC_DIR, 'arch-linux-c-debug/lib'),
])


def interp(field, fx, fy, tx, ty, out):
    env = dict(os.environ, LD_LIBRARY_PATH=LIBS)
    cmd = [MPIEXEC, '-n', '1', INTERP,
           '-from_field_file', field,
           '-from_x_coordinate_file', fx, '-from_y_coordinate_file', fy,
           '-to_x_coordinate_file', tx, '-to_y_coordinate_file', ty,
           '-to_field_file', out]
    r = subprocess.run(cmd, env=env, capture_output=True, text=True)
    if r.returncode != 0:
        sys.exit(f'ymir_ant_beta_interp failed ({r.returncode}):\n{r.stdout[-2000:]}')
    return read_vec(out)


def main():
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--from-x', required=True)
    ap.add_argument('--from-y', required=True)
    ap.add_argument('--to-x', required=True)
    ap.add_argument('--to-y', required=True)
    ap.add_argument('--work', default='/tmp', help='scratch for the test fields')
    ap.add_argument('--wavelengths', type=float, nargs='*', default=[100., 300., 1000.],
                    help='km')
    a = ap.parse_args()

    xs, ys = read_vec(a.from_x), read_vec(a.from_y)
    xt, yt = read_vec(a.to_x), read_vec(a.to_y)
    S, T = np.c_[xs, ys], np.c_[xt, yt]
    w = lambda n: os.path.join(a.work, n)
    print(f'source {xs.size} nodes   target {xt.size} nodes   (coordinates in km)')

    # --- gate 1: P1 exactness on a linear field -------------------------------
    got = interp(a.from_x, a.from_x, a.from_y, a.to_x, a.to_y, w('_gate_lin.petsc'))
    err = np.abs(got - xt)
    ok = err.max() < 1e-6
    print(f'\n[1] P1 EXACTNESS   f(x,y) = x')
    print(f'    max |err| {err.max():.3e} km   nodes over 1e-9: {(err > 1e-9).sum()} of {err.size}')
    print(f'    {"PASS" if ok else "FAIL"}')

    # --- local source spacing, needed by both remaining gates ------------------
    d, _ = cKDTree(S).query(S, k=2)
    h = d[:, 1]
    print(f'\n    source spacing is GRADED: p10 {np.percentile(h, 10):.2f}  '
          f'median {np.median(h):.2f}  p90 {np.percentile(h, 90):.2f}  max {h.max():.2f} km')

    # --- gate 2: what this source cloud can still resolve ----------------------
    print(f'\n[2] RESOLUTION   f = sin(2pi x/L) sin(2pi y/L), amplitude 1')
    print(f'    {"L [km]":>8s} {"max err":>10s} {"rms err":>10s}')
    for L in a.wavelengths:
        f = lambda x, y: np.sin(2 * np.pi * x / L) * np.sin(2 * np.pi * y / L)
        write_vec(w('_gate_src.petsc'), f(xs, ys))
        g = interp(w('_gate_src.petsc'), a.from_x, a.from_y, a.to_x, a.to_y,
                   w('_gate_out.petsc'))
        e = np.abs(g - f(xt, yt))
        print(f'    {L:8.0f} {e.max():10.3e} {np.sqrt((e ** 2).mean()):10.3e}')
    print(f'    A wavelength near the local spacing cannot be represented on the SOURCE')
    print(f'    mesh at all, so large errors there are the mesh, not the interpolator.')

    # --- gate 3: bridging ------------------------------------------------------
    tri = Delaunay(S)
    simp = tri.find_simplex(T)
    v = tri.simplices[simp]
    P = np.stack([S[v[:, k]] for k in range(3)], 1)
    longest = np.stack([np.hypot(*(P[:, (k + 1) % 3] - P[:, k]).T)
                        for k in range(3)], 1).max(1)
    ratio = longest / h[v].max(1)
    outside = int((simp < 0).sum())
    print(f'\n[3] BRIDGING   longest triangle side / local source spacing')
    print(f'    median {np.median(ratio):.2f}  p99 {np.percentile(ratio, 99):.2f}  '
          f'max {ratio.max():.2f}')
    print(f'    target nodes over 5x (sliver spanning a hole): {(ratio > 5).sum()} '
          f'of {len(T)} ({100 * (ratio > 5).mean():.2f}%)')
    print(f'    target nodes outside the source hull: {outside}'
          f'{"  <-- EXTRAPOLATED, values are the source minimum" if outside else ""}')


if __name__ == '__main__':
    main()
