#!/usr/bin/env python
"""qcE of the rows whose deployed support |D| < N/2 against the other rows, per T5 mesh and probe count (2026-11-01; README.md
here).  Needs support_table.py's counts (counts/) and the per-row QC sidecars of the same fits.

  python split_qc.py > split_qc.txt
"""
import os, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from support_table import RUNS, counts, fitdump

q = lambda n, d: np.sqrt(n.sum() / d.sum())
for lab, d in RUNS:
    for k in (25, 55, 100):
        W, Dn, has = counts(lab, d, k); small = (Dn < k / 2) & has
        _, g, num, den, _ = fitdump.load_qc(d + "/fitdump/fit", k=k)
        assert np.array_equal(g, np.arange(g.size))        # the counts are in ascending gid order too
        print("%-5s N=%3d  qcE all %.3f | |D|<N/2: %4.1f%% of rows, %4.1f%% of the energy, qcE %.3f | the rest qcE %.3f, %4.1f%% of the error energy"
              % (lab, k, q(num, den), 100 * small.mean(), 100 * den[small].sum() / den.sum(), q(num[small], den[small]),
                 q(num[~small], den[~small]), 100 * num[~small].sum() / num.sum()), flush=True)
