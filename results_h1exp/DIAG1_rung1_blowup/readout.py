#!/usr/bin/env python
"""DIAG1 read-out: which rows carry a rung's held-out QC error, and what was fitted there.

  readout.py <run dir | dump prefix> [--k 10] [--call C] [--next-k 15] [--top 15]

Reads lgpsf-hessian's LGH_FIT_DUMP record of one fit (<prefix>_c<call>_k<k>.rank*, through
tools/fitdump.py) and its per-row QC sidecar (.qc.rank*: gid, qc_num2, qc_den2; the energy ratio
over any set of rows is sqrt(sum num2 / sum den2), and over all rows it is the log's qcE).  Rows are
ranked by qc_num2; a row's own error ratio sqrt(num2 / den2) is the scale-free sign of a wild row
(order 1 is ordinary, 1e3 and up is wild).  For the leading rows it prints the a-priori and fitted ellipsoids, the status, the
mode set, the spike and the kernel's value at the row's own node as matrix entries, and the same rows
at the next rung (--next-k), where the ladder's QC was normal.

Entries (tools/fitdump.py): H_ij ~ m_i kernel_i(x_j) m_j, plus the spike m_i s on the diagonal; so
the diagonal is  m_i^2 k0 + m_i s  with k0 the kernel at the row's own node.
"""
import argparse, glob, os, re, sys
import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "tools"))
import fitdump  # noqa: E402

STATUS = {0: "searched", 1: "gated out", 2: "baseline", 3: "failed"}
QC_MAGIC = 20260913.0


def read_qc(prefix, tag):
    gid, num, den, nqc = [], [], [], None
    files = glob.glob("%s_%s.qc.rank*" % (prefix, tag))
    if not files:
        sys.exit("no QC sidecar %s_%s.qc.rank* (was n_qc 0, or the dump from another run?)" % (prefix, tag))
    for f in files:
        raw = np.fromfile(f, dtype="<f8")
        if raw.size < 4 or raw[0] != QC_MAGIC:
            sys.exit("%s: not a QC sidecar" % f)
        nqc = int(raw[3]); r = raw[4:].reshape(-1, 3)
        gid.append(r[:, 0].astype(int)); num.append(r[:, 1]); den.append(r[:, 2])
    return np.concatenate(gid), np.concatenate(num), np.concatenate(den), nqc


def sig(S):
    """(sigma_max, sigma_min) of rows of [S00, S01, S11]; NaN where not finite or not SPD."""
    a, b, c = S[:, 0], S[:, 1], S[:, 2]
    tr, det = a + c, a * c - b * b
    disc = np.sqrt(np.maximum(tr * tr / 4 - det, 0.0))
    with np.errstate(invalid="ignore"):
        return np.sqrt(tr / 2 + disc), np.sqrt(np.maximum(tr / 2 - disc, 0.0))


def load(prefix, k, call):
    tag, d, modes = fitdump.load(prefix, k=k, call=call)
    gid, num, den, nqc = read_qc(prefix, tag)
    order = np.argsort(d["gid"]); o2 = np.argsort(gid)
    if len(gid) != len(d["gid"]) or not np.array_equal(d["gid"][order], gid[o2]):
        sys.exit("%s: the dump and its QC sidecar do not list the same rows" % tag)
    d = {key: (v[order] if isinstance(v, np.ndarray) and len(v) == len(order) else v) for key, v in d.items()}
    d["num"], d["den"], d["nqc"] = num[o2], den[o2], nqc
    return tag, d, modes


def describe(d, modes, i):
    sp = sig(d["Sp"][i:i + 1]); sf = sig(d["Sf"][i:i + 1])
    iso = d["Sp"][i, 1] == 0.0 and d["Sp"][i, 0] == d["Sp"][i, 2]
    st = STATUS.get(int(d["status"][i]) if np.isfinite(d["status"][i]) else -1, "?")
    if d["mode_set_recorded"][i] == -2:
        st += " (fit FAILED, fallback shipped)"
    ms = modes.get(int(d["mode_set"][i]), None) if d["has_model"][i] else None
    m1, s, k0 = d["m1"][i], d["s"][i], d["k0"][i]
    c = d["c"][i]; cmax = np.nanmax(np.abs(c)) if np.any(np.isfinite(c)) else float("nan")
    off = np.hypot(d["mu"][i, 0] - d["x"][i], d["mu"][i, 1] - d["y"][i])
    return dict(status=st, iso=iso, sp=(sp[0][0], sp[1][0]), sf=(sf[0][0], sf[1][0]), nmodes=(len(ms) if ms else 0),
                modes=ms, spike=m1 * s, kdiag=m1 * m1 * k0, cmax=cmax, off=off)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("where", help="a run directory (holding fitdump/fit_*) or a dump prefix")
    ap.add_argument("--k", type=int, default=10, help="the rung to examine (fit probes; default 10)")
    ap.add_argument("--call", type=int, default=None, help="the fit call (default: the latest with this k)")
    ap.add_argument("--next-k", type=int, default=15, help="the rung to compare with (0: none; default 15)")
    ap.add_argument("--top", type=int, default=15)
    a = ap.parse_args()
    prefix = os.path.join(a.where, "fitdump", "fit") if os.path.isdir(a.where) else a.where

    tag, d, modes = load(prefix, a.k, a.call)
    n = len(d["gid"]); num, den = d["num"], d["den"]
    bad = ~np.isfinite(num)
    qce = np.sqrt(np.nansum(num) / np.sum(den))
    print("%s: %d rows, %d held-out probes, qcE = %.6g%s" % (tag, n, d["nqc"], qce,
          "   (%d rows with a NON-FINITE numerator, left out)" % bad.sum() if bad.any() else ""))
    numf = np.where(bad, 0.0, num); order = np.argsort(-numf); cum = np.cumsum(numf[order]) / numf.sum()
    print("rows carrying 50 / 90 / 99 / 99.9 %% of the QC numerator: %s"
          % " / ".join(str(int(np.searchsorted(cum, q) + 1)) for q in (0.5, 0.9, 0.99, 0.999)))
    rest = np.ones(n, bool); rest[order[:a.top]] = False
    print("qcE without the leading %d rows: %.4f" % (a.top, np.sqrt(numf[rest].sum() / den[rest].sum())))

    has = d["has_model"]
    med = dict(spike=np.nanmedian(np.abs(d["m1"][has] * d["s"][has])),
               kdiag=np.nanmedian(np.abs(d["m1"][has] ** 2 * d["k0"][has])),
               cmax=np.nanmedian(np.nanmax(np.abs(d["c"][has]), axis=1)), num=np.median(numf))
    print("medians over the %d rows with a model: |spike entry| %.3e, |kernel diagonal| %.3e, max|c| %.3e; "
          "median row numerator %.3e" % (has.sum(), med["spike"], med["kdiag"], med["cmax"], med["num"]))
    nonfin = has & ~(np.isfinite(d["s"]) & np.all(np.isfinite(d["c"]), axis=1))
    if nonfin.any():
        print("NON-FINITE spike or coefficients in %d rows with a model: gids %s" % (nonfin.sum(), d["gid"][nonfin][:20]))

    nxt = None
    if a.next_k:
        try:
            ntag, nd, nmodes = load(prefix, a.next_k, None)
            nxt = (ntag, nd, nmodes, {g: j for j, g in enumerate(nd["gid"])})
            print("comparison rung %s: qcE = %.6g" % (ntag, np.sqrt(np.nansum(nd["num"]) / np.sum(nd["den"]))))
        except SystemExit as e:
            print("no comparison rung k=%d (%s)" % (a.next_k, e))

    print("\nThe leading rows (share = the row's part of the QC numerator; entries relative to the medians above):")
    for rk, i in enumerate(order[:a.top]):
        r = describe(d, modes, i)
        own = np.sqrt(numf[i] / den[i]) if den[i] > 0 else float("inf")
        print("\n#%d gid %d at (%.1f, %.1f) km: share %.3g, cumulative %.6f, the row's own error ratio %.3g"
              % (rk + 1, d["gid"][i], d["x"][i], d["y"][i], numf[i] / numf.sum(), cum[rk], own))
        print("   a-priori sigma %.2f x %.2f km%s | status: %s | %d modes %s"
              % (r["sp"][0], r["sp"][1], " (ISOTROPIC: the fallback)" if r["iso"] else "", r["status"], r["nmodes"], r["modes"] if r["modes"] else ""))
        print("   fitted sigma %.3g x %.3g km, centre offset %.3g km | spike entry %.3e (x%.3g) | kernel diagonal %.3e (x%.3g) | max|c| %.3e (x%.3g)"
              % (r["sf"][0], r["sf"][1], r["off"], r["spike"], abs(r["spike"]) / med["spike"], r["kdiag"], abs(r["kdiag"]) / med["kdiag"], r["cmax"], r["cmax"] / med["cmax"]))
        print("   spike + kernel diagonal = %.3e" % (r["spike"] + r["kdiag"]))
        if nxt is not None and d["gid"][i] in nxt[3]:
            ntag, nd, nmodes, idx = nxt; j = idx[d["gid"][i]]; q = describe(nd, nmodes, j)
            print("   at %s: status %s, %d modes, fitted sigma %.3g x %.3g km, spike entry %.3e, kernel diagonal %.3e, max|c| %.3e, share %.3g"
                  % (ntag, q["status"], q["nmodes"], q["sf"][0], q["sf"][1], q["spike"], q["kdiag"], q["cmax"], nd["num"][j] / np.nansum(nd["num"])))

    lead = order[:int(np.searchsorted(cum, 0.999) + 1)]
    if len(lead) <= 2000:
        st = d["status"][lead]; iso = (d["Sp"][lead, 1] == 0.0) & (d["Sp"][lead, 0] == d["Sp"][lead, 2])
        print("\nThe %d rows carrying 99.9%% of the numerator: by status %s; isotropic a-priori (fallback) %d of %d (all rows: %d of %d)"
              % (len(lead), {STATUS.get(int(v), "?"): int((st == v).sum()) for v in np.unique(st[np.isfinite(st)])}, iso.sum(), len(lead),
                 ((d["Sp"][:, 1] == 0.0) & (d["Sp"][:, 0] == d["Sp"][:, 2])).sum(), n))


if __name__ == "__main__":
    main()
