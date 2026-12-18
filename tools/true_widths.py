#!/usr/bin/env python
"""The widths of true impulse responses (an input of figures/locked/surrogate_widths): the response vectors of a run of
results_h1exp/I7_impulse (one per point, 5 GB for 500) reduced to one line per RANDOM node,
    node, true_km, energy
  node     the basal node i (the --save-beta DOF order)
  true_km  (det C)^(1/4), the geometric mean of the two standard deviations, C the covariance of the positive part of
           phi_i = M^-1 H_d M^-1 e_i over the whole sheet, as a density at the mesh nodes (lumped mass)
  energy   m_i sum_j m_j phi_i(x_j)^2, the row's share of the squared norm of M^-1/2 H_d M^-1/2
A node without a response (a fixed node) has true_km = nan, energy 0.  The first --skip points are the chosen ones and are left out.

  true_widths.py --impulse results_h1exp/I7_impulse/albmap40_map --apriori <a-priori dump prefix, for x, y, mass> --skip 31 --out true_widths.csv
"""
import argparse, os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import petsc_vec


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--impulse", required=True); ap.add_argument("--apriori", required=True)
    ap.add_argument("--skip", type=int, default=31); ap.add_argument("--out", required=True)
    a = ap.parse_args()
    x, y, m = (petsc_vec.read_vec(a.apriori + n + ".petsc") for n in ("x", "y", "mass"))
    rows = []
    for t in np.loadtxt(os.path.join(a.impulse, "impulse.txt"))[a.skip:]:
        k, i = int(t[0]), int(t[1]); phi = petsc_vec.read_vec(os.path.join(a.impulse, "phi_%02d.petsc" % k))
        assert np.hypot(x[i] - t[2], y[i] - t[3]) < 1e-3, "node %d: the run and the a-priori dump disagree" % i
        w = np.clip(phi, 0, None) * m; V = w.sum(); width = np.nan
        if V > 0:
            dx, dy = x - w @ x / V, y - w @ y / V
            width = (w @ dx**2 * (w @ dy**2) - (w @ (dx * dy))**2)**.25 / V**.5
        rows.append((i, width, m[i] * (m @ phi**2)))
    np.savetxt(a.out, rows, delimiter=",", fmt=["%d", "%.6g", "%.6g"], header="node,true_km,energy   (tools/true_widths.py, from %s)" % os.path.basename(os.path.normpath(a.impulse)))
    print("wrote %s: %d nodes, %d without a response" % (a.out, len(rows), sum(r[2] == 0 for r in rows)))


if __name__ == "__main__":
    main()
