"""Per-row qcE at the candidate points (cands.npy from candidates.py) from the fit dump's .qc sidecars
(tools/fitdump.py load_qc), for every fit count of the R4c sweep, with the row's percentile among all fitted rows.
  python3 qc_rows.py <dir with cands.npy>      (from the repo root)"""
import sys, os, glob, re
import numpy as np
S = sys.argv[1]; P = "results_h1exp/R4_area/albmap75_qc1100/fitdump/fit"
cands = np.load(os.path.join(S, "cands.npy"), allow_pickle=True)
def load_qc_local(k):
    files = glob.glob(P + "_c*_k%d.qc.rank*" % k)
    gid, num, den = [], [], []
    nq = None
    for f in files:
        a = np.fromfile(f, dtype="<f8")
        assert a[0] == 20260913.0 and a[1] == 1.0
        n = int(a[2]); nq = int(a[3]); r = a[4:4 + 3 * n].reshape(n, 3)
        gid.append(r[:, 0]); num.append(r[:, 1]); den.append(r[:, 2])
    gid = np.concatenate(gid).astype(int); num = np.concatenate(num); den = np.concatenate(den)
    o = np.argsort(gid); return gid[o], num[o], den[o], nq
out = []
hdr = "%-26s %8s %8s %8s" % ("candidate", "x km", "y km", "obs m/a")
cols = {}
for k in (10, 25, 50, 100):
    gid, num, den, nq = load_qc_local(k)
    ok = den > 0
    q = np.full(gid.size, np.nan); q[ok] = np.sqrt(num[ok] / den[ok])
    glob_q = np.sqrt(num.sum() / den.sum())
    qs = np.sort(q[ok]); med = np.median(qs)
    cols[k] = (gid, q, qs, glob_q, med, nq, den)
    hdr += "   %5s(%%ile)" % ("k%d" % k)
print("per-row qcE = sqrt(num/den) over the held-out probes (n_qc = %d); global qcE and the median row:" % cols[100][5])
print("   " + "  ".join("k%d: global %.3f, median row %.3f" % (k, cols[k][3], cols[k][4]) for k in cols))
print(hdr)
for name, i, x, y, sp in cands:
    i = int(i); line = "%-26s %8.0f %8.0f %8.0f" % (name, x, y, sp)
    for k in (10, 25, 50, 100):
        gid, q, qs, gq, med, nq, den = cols[k]
        j = np.searchsorted(gid, i)
        if j >= gid.size or gid[j] != i: line += "   %12s" % "no row"; continue
        if not np.isfinite(q[j]): line += "   %12s" % "den=0"; continue
        pct = 100.0 * np.searchsorted(qs, q[j]) / qs.size
        line += "   %5.3f (%3.0f)" % (q[j], pct)
    print(line)
# the row's share of the held-out energy: how much a row matters to the global number
gid, q, qs, gq, med, nq, den = cols[100]
print("\nk100: the row's held-out response energy (den) relative to the median row's:")
for name, i, x, y, sp in cands:
    j = np.searchsorted(gid, int(i))
    if j < gid.size and gid[j] == int(i): print("   %-26s %9.1fx" % (name, den[j] / np.median(den[den > 0])))
