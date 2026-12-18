#!/usr/bin/env python
"""Reader and evaluator for lgpsf-hessian's LGH_FIT_DUMP (v2..v5): the fitted LG-PSF
operator row by row, and the analytic reconstruction of a row's kernel at any point --
the fitted impulse response, the object M3 / M4 draw beside the truth and the core of the
click-anywhere app.

  fitdump.py check <prefix> [--k K] [--call C]      evaluate every fitted row's kernel at its
                                                    own centre and compare with the dump's k0
  fitdump.py row <prefix> <gid> [--grid 200 --half 40] [--k K]   the kernel of one row on a
                                                    grid around its centre (prints a summary)

Contract (lgpsf-hessian fit_impl.hpp): u = L^-1 (x - mu), r^2 = |u|^2, alpha = ell + N/2 - 1,
psi_{p,ell,m}(u) = sqrt(2 p! / Gamma(p + alpha + 1)) Y_{ell,m}(u) L_p^alpha(r^2) exp(-r^2/2),
Y the real harmonics orthonormal on S^(N-1) (N = 2: Y_00 = 1/sqrt(2 pi), Y_{ell,0} =
r^ell cos(ell theta)/sqrt(pi), Y_{ell,1} = r^ell sin(ell theta)/sqrt(pi) -- checked against
lgpsf's generated table 2026-09-22); kernel(x) = sum_i c_i psi_i(u) on the deployed support,
the window (x - wc)^T W^-1 (x - wc) <= 1 intersected with the fitted tau-ellipsoid |u| <= tau_assemble
(the dump header's; 6 in production), 0 outside -- the rule lgpsf's assemble_sparse applies.  The operator's row i is H_ij ~ kernel_i(x_j) m_j
(j != i) in the dump's wording; measured against the true responses the row model is
H_ij ~ m_i kernel_i(x_j) m_j plus the spike m_i s on the diagonal, so the fitted impulse
response (M^-1 H M^-1 e_i)(x) is kernel_i(x) itself, with s / m_i added at the node.
"""
import argparse, glob, math, os, re, sys
import numpy as np

MAGIC = 20260906.0


def read_rank_file(f):
    raw = np.fromfile(f, dtype="<f8")
    if raw.size >= 8 and raw[0] == MAGIC:
        hdr = dict(version=int(raw[1]), dim=int(raw[2]), P=int(raw[3]), nrows=int(raw[4]),
                   m_max=int(raw[5]), tau_assemble=raw[6], spike=int(raw[7]))
        hdr["c0"] = 34 if hdr["version"] >= 5 else 31 if hdr["version"] >= 4 else 27 if hdr["version"] >= 3 else 25
        return hdr, raw[8:].reshape(-1, hdr["P"])
    sys.exit("%s: not a v2+ fit dump" % f)


def read_modes(path):
    sets = {}
    for line in open(path):
        if line.startswith("#"):
            continue
        parts = line.split()
        sid, n = int(parts[0]), int(parts[1])
        sets[sid] = [tuple(int(v) for v in t.split(",")) for t in parts[2:2 + n]]
    return sets


def load_qc(prefix, k=None, call=None):
    """The per-row QC sidecar <prefix>_c<call>_k<K>.qc.rank<r> (lgpsf-hessian fit_impl.hpp, v1): per row the
    numerator and denominator of the held-out energy ratio, sum over the held-out probes q of
    (B_sym z_q - y_q)_i^2 / m_i and (y_q)_i^2 / m_i.  qcE over any row set S is sqrt(sum_S num / sum_S den);
    over all rows it is the fit's reported qc_energy.  Returns (tag, gid sorted, num, den, n_qc)."""
    files = glob.glob(prefix + "_c*_k*.qc.rank*")
    tags = {}
    for f in files:
        m = re.search(r"_c(\d+)_k(\d+)\.qc\.rank(\d+)$", f)
        if m:
            tags.setdefault((int(m.group(1)), int(m.group(2))), []).append(f)
    cands = [t for t in tags if (k is None or t[1] == k) and (call is None or t[0] == call)]
    if not cands:
        sys.exit("no qc sidecar at %s (k=%s, call=%s)" % (prefix, k, call))
    c, kk = max(cands, key=lambda t: (t[1] if k is None else 0, t[0]))
    gid, num, den, nq = [], [], [], None
    for f in tags[(c, kk)]:
        a = np.fromfile(f, dtype="<f8")
        if a.size < 4 or a[0] != 20260913.0 or a[1] != 1.0:
            sys.exit("not a v1 qc sidecar: " + f)
        n = int(a[2]); nq = int(a[3]); r = a[4:4 + 3 * n].reshape(n, 3)
        gid.append(r[:, 0]); num.append(r[:, 1]); den.append(r[:, 2])
    gid = np.concatenate(gid).astype(np.int64); num = np.concatenate(num); den = np.concatenate(den)
    o = np.argsort(gid)
    return "c%d_k%d" % (c, kk), gid[o], num[o], den[o], nq


def load(prefix, k=None, call=None, resolve=True):
    """<prefix>_c<call>_k<K>.rank<r> (+ .modes): the highest call (latest fit) of the chosen K
    (the largest K if none).  Returns (tag, dict of arrays over all owned rows, mode sets)."""
    files = glob.glob(prefix + "_c*_k*.rank*")
    tags = {}
    for f in files:
        m = re.search(r"_c(\d+)_k(\d+)\.rank(\d+)$", f)
        if m:
            tags.setdefault((int(m.group(1)), int(m.group(2))), []).append(f)
    if not tags:
        sys.exit("no dump files at " + prefix)
    cands = [t for t in tags if (k is None or t[1] == k) and (call is None or t[0] == call)]
    if not cands:
        sys.exit("no dump with k=%s call=%s; have %s" % (k, call, sorted(tags)))
    kk = max(t[1] for t in cands) if k is None else k
    cc = max(t[0] for t in cands if t[1] == kk)
    tag = "c%d_k%d" % (cc, kk)
    recs, hdr, per_rank = [], None, []
    for f in sorted(tags[(cc, kk)], key=lambda p: int(re.search(r"rank(\d+)$", p).group(1))):
        h, r = read_rank_file(f); hdr = h; recs.append(r)
        # v6: each rank's own mode table (the ids in [17] are rank-local); older dumps: rank 0's
        rk = re.search(r"rank(\d+)$", f).group(1)
        mf = prefix + "_%s.modes.rank%s" % (tag, rk)
        per_rank.append(read_modes(mf) if os.path.exists(mf) else None)
    modes0 = read_modes(prefix + "_%s.modes" % tag)
    if all(m is not None for m in per_rank):
        # remap every rank's ids onto one global table keyed by the mode list itself, BEFORE
        # the per-rank arrays are stacked (vstack copies)
        table, index = [], {}
        for m in per_rank:
            for sid, ms in m.items():
                if tuple(ms) not in index:
                    index[tuple(ms)] = len(table); table.append(ms)
        modes = dict(enumerate(table))
        for r, m in zip(recs, per_rank):
            old = r[:, 17].copy()
            for sid, ms in m.items():
                r[old == sid, 17] = index[tuple(ms)]
        per_rank_tables = True
    else:
        modes = modes0; per_rank_tables = False
    # v6 (2026-10-10, the 768-rank albmap_40 dump): each rank's record width is c0 + ITS largest mode set, so the
    # ranks differ; pad the coefficient columns with zeros to the widest and report that width as m_max
    pmax = max(r.shape[1] for r in recs)
    recs = [np.hstack([r, np.zeros((r.shape[0], pmax - r.shape[1]))]) if r.shape[1] < pmax else r for r in recs]
    hdr = dict(hdr, P=pmax, m_max=pmax - hdr["c0"])
    rec = np.vstack(recs)
    d = dict(hdr=hdr, gid=rec[:, 0].astype(int), x=rec[:, 1], y=rec[:, 2],
             Sp=rec[:, 3:6], mu=rec[:, 6:8], L=rec[:, 8:12].reshape(-1, 2, 2), Sf=rec[:, 12:15],
             s=rec[:, 15], m1=rec[:, 16], mode_set=rec[:, 17].astype(int), wc=rec[:, 18:20],
             W=rec[:, 20:24].reshape(-1, 2, 2), k0=rec[:, 24], c=rec[:, hdr["c0"]:])
    d["status"] = rec[:, 25] if hdr["version"] >= 3 else np.zeros(len(rec))
    d["has_model"] = (d["mode_set"] >= 0) & np.isfinite(d["mu"][:, 0])
    d["mode_set_recorded"] = d["mode_set"].copy()
    d["per_rank_tables"] = per_rank_tables
    if per_rank_tables or not resolve:
        d["set_resolved"] = np.zeros(len(d["gid"]), dtype=int)   # v6 tables are exact (or the caller needs no kernels)
    else:
        d["mode_set"], d["set_resolved"] = resolve_sets(d, modes)   # pre-v6: rank 0's table only
    return tag, d, modes


def resolve_sets(d, modes):
    """The dump's mode_set_id is RANK-LOCAL (lgpsf's LGOperator numbers the distinct mode lists
    in the order it meets them while assembling, per rank; the .modes sidecar is rank 0's
    table), so on a multi-rank dump a row's id may point at the wrong set (found 2026-09-22:
    39% of the continental rows, 0% on rank 0 and on a one-rank PIG dump).  The coefficients
    themselves are correct and zero-padded, and the sets have distinct sizes, so the true set
    is the one whose size equals the number of nonzero coefficients, confirmed by the dump's
    k0 (the kernel at the centre depends only on the ell = 0 coefficients).  Returns the
    resolved ids and a flag per row (1 resolved by size + k0, 0 kept as recorded)."""
    Y00 = 1.0 / math.sqrt(2 * math.pi)
    by_size = {}
    for sid, ms in modes.items():
        by_size.setdefault(len(ms), []).append(sid)
    out = d["mode_set"].copy(); flag = np.zeros(len(out), dtype=int)
    for i in np.where(d["has_model"])[0]:
        c = d["c"][i]; nz = int(np.max(np.nonzero(c)[0]) + 1) if np.any(c != 0) else 0
        cands = by_size.get(nz, [])
        good = []
        for sid in cands:
            k0 = sum(c[j] * math.sqrt(2) * Y00 for j, (p, ell, m) in enumerate(modes[sid]) if ell == 0)
            if abs(k0 - d["k0"][i]) <= 1e-8 * max(abs(d["k0"][i]), 1e-300):
                good.append(sid)
        if len(good) == 1:
            out[i] = good[0]; flag[i] = 1
    return out, flag


def harmonic_2d(ell, m, ux, uy):
    if ell == 0:
        return np.full_like(ux, 1.0 / math.sqrt(2 * math.pi))
    r = np.hypot(ux, uy); th = np.arctan2(uy, ux)
    return r ** ell * (np.cos(ell * th) if m == 0 else np.sin(ell * th)) / math.sqrt(math.pi)


def genlaguerre(p, alpha, x):
    if p == 0:
        return np.ones_like(x)
    L0, L1 = np.ones_like(x), 1.0 + alpha - x
    for n in range(1, p):
        L0, L1 = L1, ((2 * n + 1 + alpha - x) * L1 - (n + alpha) * L0) / (n + 1)
    return L1


def kernel(d, modes, i, X, Y, tau=None):
    """The fitted kernel of row i (an index into the dump arrays) at points (X, Y) in km, on the DEPLOYED
    support (lgpsf lg_operator.hpp, the rule assemble_sparse applies): the row's window intersected with the
    fitted tau-ellipsoid ||u|| <= tau, zero outside.  tau defaults to the dump header's tau_assemble (6 in
    production); tau=np.inf keeps the window only (the reader's behaviour before 2026-10-06)."""
    if not d["has_model"][i]:
        return np.full(np.shape(X), np.nan)
    if tau is None:
        tau = d["hdr"]["tau_assemble"]
    L = d["L"][i]; mu = d["mu"][i]
    dx, dy = np.asarray(X) - mu[0], np.asarray(Y) - mu[1]
    Li = np.linalg.inv(L)
    ux, uy = Li[0, 0] * dx + Li[0, 1] * dy, Li[1, 0] * dx + Li[1, 1] * dy
    r2 = ux * ux + uy * uy
    out = np.zeros_like(r2)
    for ci, (p, ell, m) in enumerate(modes[d["mode_set"][i]]):
        alpha = ell + d["hdr"]["dim"] / 2.0 - 1.0
        norm = math.sqrt(2 * math.factorial(p) / math.gamma(p + alpha + 1))
        out += d["c"][i, ci] * norm * harmonic_2d(ell, m, ux, uy) * genlaguerre(p, alpha, r2)
    out *= np.exp(-0.5 * r2)
    # the deployed support: the window (an ellipsoid region) and the fitted tau-ellipsoid
    W = d["W"][i]; wc = d["wc"][i]
    ex, ey = np.asarray(X) - wc[0], np.asarray(Y) - wc[1]
    Wi = np.linalg.inv(W)
    q = Wi[0, 0] * ex * ex + 2 * Wi[0, 1] * ex * ey + Wi[1, 1] * ey * ey
    return np.where((q <= 1.0) & (r2 <= tau * tau), out, 0.0)


def impulse(d, modes, i, X, Y, tau=None):
    """The fitted impulse response of row i as a function: the kernel ITSELF.  Checked on PIG
    (2026-09-22) against the true M^-1 H_d M^-1 e_i at three nodes: kernel(x_i) + s_i / m_i
    reproduces the truth's own value to ~10% (1.15e-5 vs 1.12e-5, 6.2e-6 vs 6.9e-6, 4.8e-7 vs
    4.7e-7), i.e. the row model is H_ij ~ m_i kernel_i(x_j) m_j, the FE discretization of an
    integral kernel, with the spike m_i s_i on the diagonal.  The spike is not a function and
    is left out; d['s'][i] / d['m1'][i] is its value at the node.  Evaluated at the mesh nodes this is
    the assembled row before symmetrization (H_ij / (m_i m_j)); see kernel() for the support."""
    return kernel(d, modes, i, X, Y, tau)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    p = sub.add_parser("check"); p.add_argument("prefix"); p.add_argument("--k", type=int); p.add_argument("--call", type=int)
    p = sub.add_parser("row"); p.add_argument("prefix"); p.add_argument("gid", type=int); p.add_argument("--k", type=int)
    p.add_argument("--grid", type=int, default=200); p.add_argument("--half", type=float, default=40.0)
    a = ap.parse_args()
    tag, d, modes = load(a.prefix, k=getattr(a, "k", None), call=getattr(a, "call", None))
    print("dump %s (%s): %d rows, version %d, m_max %d, %d mode sets%s; %d with a model, %d fallback/failed; "
          "mode set resolved by size + k0 on %d rows, differing from the recorded (rank-local) id on %d" %
          (a.prefix, tag, len(d["gid"]), d["hdr"]["version"], d["hdr"]["m_max"], len(modes),
           " (per-rank tables merged)" if d["per_rank_tables"] else " (rank 0's table)",
           int(d["has_model"].sum()), int((~d["has_model"]).sum()), int(d["set_resolved"].sum()),
           int((d["set_resolved"] == 1).sum() and ((d["mode_set"] != d["mode_set_recorded"]) & (d["set_resolved"] == 1)).sum())))
    if a.cmd == "check":
        idx = np.where(d["has_model"])[0]
        k0 = np.array([kernel(d, modes, i, d["x"][i], d["y"][i]) for i in idx])
        ref = d["k0"][idx]
        rel = np.abs(k0 - ref) / np.maximum(np.abs(ref), 1e-300)
        ok = np.isfinite(ref) & (np.abs(ref) > 0)
        print("kernel at the row centre vs the dump's k0 over %d fitted rows: max rel diff %.2e, median %.2e; "
              "rows above 1e-8: %d" % (ok.sum(), rel[ok].max(), np.median(rel[ok]), int((rel[ok] > 1e-8).sum())))
        if rel[ok].max() > 1e-8:
            bad = idx[ok][np.argmax(rel[ok])]
            print("  worst row gid %d: mine %.6e, k0 %.6e, mode set %d, status %g" % (d["gid"][bad], k0[ok][np.argmax(rel[ok])], d["k0"][bad], d["mode_set"][bad], d["status"][bad]))
    else:
        i = int(np.where(d["gid"] == a.gid)[0][0])
        g = np.linspace(-a.half, a.half, a.grid)
        X, Y = np.meshgrid(d["x"][i] + g, d["y"][i] + g)
        phi = impulse(d, modes, i, X, Y)
        print("row gid %d at (%.1f, %.1f): mode set %d (%d modes), mass %.3e, spike %.3e (spike/m %.3e), fitted sigma "
              "(sqrt eig Sigma_fit) %s km; kernel: max %.4e min %.4e; k0 %.4e" %
              (a.gid, d["x"][i], d["y"][i], d["mode_set"][i], len(modes[d["mode_set"][i]]), d["m1"][i], d["s"][i],
               d["s"][i] / d["m1"][i], np.round(np.sqrt(np.linalg.eigvalsh(d["Sf"][i][[0, 1, 1, 2]].reshape(2, 2))), 2),
               np.nanmax(phi), np.nanmin(phi), d["k0"][i]))


if __name__ == "__main__":
    main()
