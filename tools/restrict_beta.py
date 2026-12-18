"""Restrict a continental MAP beta onto a sub-region mesh -- step 3 of slice 1.

    python restrict_beta.py --beta cont_beta.petsc \
        --from-x coords/albmap75_n192_x.petsc --from-y coords/albmap75_n192_y.petsc \
        --to-x   coords/r500_n12_x.petsc      --to-y   coords/r500_n12_y.petsc \
        --out    beta_r500_n12.petsc

Wraps `ymir_ant_beta_interp` (P1 over a Delaunay triangulation of the source basal
node cloud) and reports the QC that the tool itself does not do.

Preconditions, none of which the tool checks:
  * --beta and the two --from vectors must have the SAME length and come from the
    same run, so that position i means the same node in all three;
  * the --to vectors must describe the mesh that will later --load-beta the output.
    The ordering is measured to be rank-count-independent (verify_order.py), but
    that is checked, not assumed: have the consuming run emit its own
    --write-beta-x/y and compare;
  * both runs must use the same --beta-type / --low-bound / --up-bound /
    --scale-bound: the vector is the sliding-law PARAMETER, not the drag, and no
    law mapping happens anywhere in this path.

The first is checked here; the second is checked by verify_order.py after the
consuming run; the third lives in the job scripts (40_dump_beta_coords_region.slurm).
"""
import argparse

import numpy as np
from scipy.spatial import Delaunay, cKDTree

from check_interp import interp
from petsc_vec import read_vec, write_vec


def main():
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    for f in ('beta', 'from-x', 'from-y', 'to-x', 'to-y', 'out'):
        ap.add_argument('--' + f, required=True)
    ap.add_argument('--outside', choices=('sentinel', 'nearest'), default='sentinel',
                    help="target nodes outside the source cloud's convex hull: 'sentinel' keeps ymir_ant_beta_interp's blend "
                         "against its bounding-box corners (the source minimum); 'nearest' gives them their nearest source "
                         "value (2026-10-30: same-outline meshes put a few boundary nodes <= 1.3 km outside; the blend gave "
                         "them errors up to 12 in beta's units)")
    a = ap.parse_args()

    b = read_vec(a.beta)
    xs, ys = read_vec(a.from_x), read_vec(a.from_y)
    xt, yt = read_vec(a.to_x), read_vec(a.to_y)
    if not (b.size == xs.size == ys.size):
        raise SystemExit(f'source length mismatch: beta {b.size}, x {xs.size}, y {ys.size} '
                         f'-- these must come from the same run at the same rank count')
    if xt.size != yt.size:
        raise SystemExit(f'target length mismatch: x {xt.size}, y {yt.size}')

    S, T = np.c_[xs, ys], np.c_[xt, yt]
    print(f'source {b.size} nodes, x[{xs.min():.0f},{xs.max():.0f}] y[{ys.min():.0f},{ys.max():.0f}] km')
    print(f'target {xt.size} nodes, x[{xt.min():.0f},{xt.max():.0f}] y[{yt.min():.0f},{yt.max():.0f}] km')

    out = interp(a.beta, a.from_x, a.from_y, a.to_x, a.to_y, a.out)

    # does the target lie inside the source at all?
    tri = Delaunay(S)
    simp = tri.find_simplex(T)
    outside = int((simp < 0).sum())

    # bridging: containing triangle much larger than the LOCAL source spacing
    d, _ = cKDTree(S).query(S, k=2)
    h = d[:, 1]
    v = tri.simplices[simp]
    P = np.stack([S[v[:, k]] for k in range(3)], 1)
    longest = np.stack([np.hypot(*(P[:, (k + 1) % 3] - P[:, k]).T)
                        for k in range(3)], 1).max(1)
    ratio = longest / h[v].max(1)
    sliver = ratio > 5

    # a value carried across a hole disagrees with its nearest source node
    _, near = cKDTree(S).query(T, k=1)
    disagree = np.abs(out - b[near])
    scale = b.std() if b.std() > 0 else 1.0

    if a.outside == 'nearest' and outside:
        _, near_o = cKDTree(S).query(T[simp < 0], k=1)
        out = np.array(out, dtype=float)
        out[simp < 0] = b[near_o]
        write_vec(a.out, out)
        print(f'  --outside nearest: {outside} target nodes outside the source hull set to their nearest source value')

    print(f'\nwrote {a.out}')
    print(f'  beta parameter   source [{b.min():.4e}, {b.max():.4e}] mean {b.mean():.4e}')
    print(f'                   target [{out.min():.4e}, {out.max():.4e}] mean {out.mean():.4e}')
    if out.min() < b.min() - 1e-12 or out.max() > b.max() + 1e-12:
        print('  WARNING: the target range escapes the source range -- P1 interpolation '
              'cannot do that, so this means extrapolation outside the source hull')
    # ymir_ant_beta_interp appends 4 bounding-box corners carrying the source MINIMUM,
    # so a target node outside the source cloud's convex hull still interpolates -- but
    # partly against that sentinel.  Report what it actually got against its nearest real
    # source node, which is the number that says whether it mattered.
    print(f'  outside the source hull: {outside}')
    if outside and a.outside == 'sentinel':
        dist_o, near_o = cKDTree(S).query(T[simp < 0], k=1)
        got_o = out[simp < 0]
        ref_o = b[near_o]
        print(f'     those nodes blend against the bbox-corner sentinel (= source min '
              f'{b.min():.4f}).  |value - nearest real source value|: '
              f'max {np.abs(got_o - ref_o).max():.4f}, at {dist_o.max():.2f} km from it')
    print(f'  bridging (triangle > 5x local spacing): {sliver.sum()} of {xt.size} '
          f'({100 * sliver.mean():.2f}%)')
    if sliver.any():
        print(f'     those nodes sit at x[{xt[sliver].min():.0f},{xt[sliver].max():.0f}] '
              f'y[{yt[sliver].min():.0f},{yt[sliver].max():.0f}] km')
    print(f'  |interp - nearest source value| / std(beta): '
          f'median {np.median(disagree) / scale:.3e}  p99 {np.percentile(disagree, 99) / scale:.3e}  '
          f'max {disagree.max() / scale:.3e}')


if __name__ == '__main__':
    main()
