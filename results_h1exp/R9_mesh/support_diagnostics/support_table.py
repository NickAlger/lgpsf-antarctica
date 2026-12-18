#!/usr/bin/env python
"""Per-row window |W| and deployed support |D| of the T5 fits, and the share of rows with fewer than N/2 nodes (2026-11-01;
README.md here).  W and D exactly as production defines them (docs/pencil/operator_fit.tex: the window ball W_rho, the
deployed support D_rho = W_rho intersect {|L_rho^-1 (x - mu_rho)| <= tau_a}), counted by count_support (ellipsoid_tree's exact
point-in-ellipsoid test, one row at a time) from each run's fit dump.

  g++ -O2 -std=c++17 -fopenmp -I <ellipsoid_tree>/include -I <eigen3> count_support.cpp -o count_support
  python support_table.py > support_table.txt          (KS="55 100" to pick probe counts; counts cached in counts/)

Inputs: the full fit dumps R9_mesh/albmap{150,75,50}_sweep/fitdump/ and R4_area/albmap40/fitdump/ (synced separately).
Check: sum |W| equals the build log's "[PENCIL-FIT] ... window nodes ... total" on every mesh.  Peak memory ~1.6 GB; A40
takes ~20 min at 4 threads.
"""
import os, subprocess, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); RES = os.path.normpath(os.path.join(HERE, "..", ".."))
sys.path.insert(0, os.path.join(RES, "..", "tools"))
import fitdump

RUNS = [("C150", RES + "/R9_mesh/albmap150_sweep"), ("B75", RES + "/R9_mesh/albmap75_sweep"),
        ("B50", RES + "/R9_mesh/albmap50_sweep"), ("A40", RES + "/R4_area/albmap40")]


def counts(lab, d, k):
    """(|W|, |D|, has_model) per row, in the dump's row order (ascending gid), cached in counts/."""
    os.makedirs(os.path.join(HERE, "counts"), exist_ok=True)
    cache = os.path.join(HERE, "counts", f"{lab}_k{k}.npz")
    if not os.path.exists(cache):
        tag, D, modes = fitdump.load(d + "/fitdump/fit", k=k, resolve=False)
        n = len(D["gid"]); assert np.all(np.diff(D["gid"]) > 0) and D["gid"][0] == 0
        S = np.einsum("nij,nkj->nik", D["L"], D["L"])        # the fitted ellipsoid's covariance L L^T
        hm = D["has_model"] & np.all(np.isfinite(S.reshape(n, 4)), 1) & np.all(np.isfinite(D["mu"]), 1)
        A = np.zeros((n, 15)); A[:, 0], A[:, 1] = D["x"], D["y"]; A[:, 2:4] = D["wc"]; A[:, 4:8] = D["W"].reshape(n, 4)
        A[:, 8] = hm; A[hm, 9:11] = D["mu"][hm]; A[hm, 11:15] = S[hm].reshape(-1, 4)
        fin, fout = os.path.join(HERE, "counts", "cs_in.bin"), os.path.join(HERE, "counts", "cs_out.bin")
        with open(fin, "wb") as f:
            np.array([n], "<f8").tofile(f); A.astype("<f8").tofile(f); np.array([D["hdr"]["tau_assemble"]], "<f8").tofile(f)
        del A, S, D
        subprocess.run([os.path.join(HERE, "count_support"), fin, fout], check=True)
        c = np.fromfile(fout, "<i4"); os.remove(fin); os.remove(fout)
        np.savez(cache, W=c[:n], D=c[n:], has=hm)
    z = np.load(cache)
    return z["W"], z["D"], z["has"]


def main():
    for lab, d in RUNS:
        for k in [int(v) for v in os.environ.get("KS", "10 25 55 100").split()]:
            W, Dn, has = counts(lab, d, k)
            print("%-5s N=%3d rows %8d  sum|W| %.3e sum|D| %.3e  median |W| %6.0f |D| %6.0f   |W|<N/2 %5.1f%%  |D|<N/2 %5.1f%%  no model %.2f%%"
                  % (lab, k, W.size, W.sum(), Dn.sum(), np.median(W), np.median(Dn[has]), 100 * np.mean(W < k / 2),
                     100 * np.mean(Dn[has] < k / 2), 100 * (~has).mean()), flush=True)


if __name__ == "__main__":
    main()
