"""Verify that two ymir runs produced the SAME basal DOF ordering.

The beta vector carries no coordinates: it is node values in the basal DOF order.
Pairing it with the wrong ordering is the one failure in this pipeline that cannot
announce itself -- the vector lengths still match, PETSc loads it happily, and every
result downstream is built on beta values sitting on the wrong nodes.

Run this whenever a run consumes an interpolated beta: have it emit its own
--write-beta-x/y (they run BEFORE the beta load, so they cost nothing extra) and
compare against the coordinates the interpolation targeted.

    python verify_order.py --a-x used_x.petsc --a-y used_y.petsc \
                           --b-x run_x.petsc  --b-y run_y.petsc

MEASURED (2026-09-12, r300 mesh, n = 1/2/3/4): the ordering is bitwise identical at
every rank count.  That is what the code implies -- ant_mesh.c:957 partitions with
p8est_partition, which cuts the Morton-ordered element list into contiguous ranges
without reordering it, and ymir_face_mesh.c:696 makes the global offset a plain prefix
sum of owned counts -- so concatenating ranks re-assembles the same curve order for any
rank count.  It is NOT verified at 192 on the continental mesh, which is exactly where
rank-boundary ownership is exercised hardest.  Hence: check, do not assume.

(The older claim in 26/37/39_*.slurm that ymir "reproduces the ordering only at the same
rank count" is unverified and looks wrong.)
"""
import argparse
import sys

import numpy as np

from petsc_vec import read_vec


def main():
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    for f in ('a-x', 'a-y', 'b-x', 'b-y'):
        ap.add_argument('--' + f, required=True)
    ap.add_argument('--tol', type=float, default=0.0,
                    help='km; default 0 demands bitwise equality')
    a = ap.parse_args()

    A = np.c_[read_vec(a.a_x), read_vec(a.a_y)]
    B = np.c_[read_vec(a.b_x), read_vec(a.b_y)]

    if A.shape != B.shape:
        sys.exit(f'FAIL: different lengths, {len(A)} vs {len(B)} -- different meshes, '
                 f'not just a different ordering')

    d = np.hypot(*(A - B).T)
    bad = d > a.tol
    if not bad.any():
        print(f'PASS: identical ordering, {len(A)} nodes, max displacement {d.max():.3e} km')
        return

    # is it a permutation of the same node set, or genuinely different nodes?
    sa, sb = np.lexsort((A[:, 1], A[:, 0])), np.lexsort((B[:, 1], B[:, 0]))
    permuted = np.allclose(A[sa], B[sb])
    print(f'FAIL: {bad.sum()} of {len(A)} slots differ, max displacement {d.max():.1f} km')
    print(f'      same node set, permuted: {permuted}')
    if permuted:
        print('      -> the two runs ordered the SAME mesh differently.  A beta paired '
              'across this would be silently scrambled; re-dump the coordinates at the '
              'rank count the consuming run uses.')
    else:
        print('      -> these are different meshes, not a reordering.')
    sys.exit(1)


if __name__ == '__main__':
    main()
