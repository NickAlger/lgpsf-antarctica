#!/usr/bin/env python
"""Offline analysis of the spectral drivers' output (ymir --spectral, ant_spectral.c).

Rules: dev/SPECTRAL-PLAN.md (v3, 2026-09-25), sections 3.2 / 3.3 / 3.5 / 5.

  spectra.py kappa <dir> [<dir> ...] [--log LOG ...] [--csv t4.csv]
      The T4 entry of each run directory (NEW format only, state.txt `format` >= 2):
        REG     kappa_0 = RQ_max / 1, kappa_1 = RQ_2 / 1     "lower bound; lambda_min taken as 1"
        pencil  kappa_0 = RQ_max / RQ_min,
                kappa_1 = RQ_2nd max / RQ_2nd min            "lower bound"
      from the TIGHT Rayleigh quotients of [SPEC-CERT] (each with its true residual r:
      "some eigenvalue lies within r"), the top ~5 Ritz values with rho and cosine
      ([SPEC-RITZ]), RQ(1) ([SPEC-DC]), the stopping verdict ([SPEC-STOP]), the driver's own
      [SPEC-KAPPA] (cross-checked), and the incremental-solve failure totals ([SPEC-SOLVES],
      summed over the segments).  A pencil theta_min <= 0 (full Hessian) is FLAGGED, and no
      kappa is reported for that row.

  spectra.py ritz  <dir> [--k K] [--eps 0.1] [--top N] [--out ritz.csv] [--old]
      <dir>/T.txt -> the Ritz values theta_i of T_k with their residual bounds
      beta_k |S_{k-1,i}|, sorted by |theta - 1| descending (the F7 type-2 curve), and the
      count with |theta - 1| > eps among the Ritz values whose bound is below eps / 10.
      No kappa any more: the Ritz theta_min of REG does not converge (the 2026-09-25 bug), and
      T4's kappa comes from `kappa` (tight Rayleigh quotients).  --k truncates to K rows.
      Old-format directories (no `format` in state.txt) are refused unless --old, and are then
      printed under an OLD-FORMAT banner (pre-SPECTRAL-PLAN; not for the paper).

  spectra.py slq   ...     REFUSED: the SLQ counts are biased (colored probes, no
                           reorthogonalization; SPECTRAL-PLAN section 2).

  spectra.py pcg   <log> [--out pcg.csv]
      the [SPEC-PCG] lines of a run log -> iteration, relative recurrence residual, relative
      true residual where computed (R8; unchanged).

  spectra.py selftest      synthetic logs / state files through every rule above.

------------------------------------------------------------------------------------------
THE CONTRACT with ant_spectral.c (what this parser reads; the driver must match it)
------------------------------------------------------------------------------------------
Log lines: a tag, then whitespace-separated `key=value` tokens (`key = value` and quoted
values are tolerated; unknown keys are ignored; key case is ignored; numbers in any C
float format).  Only rank 0 prints.  Keys marked * are required.

  [SPEC-RITZ] k=<k> end=top|bottom i=<j> theta=<*> bound=<> rho=<> cos=<>
      one line per reported Ritz vector at a checkpoint / the end.  i = 0 is the extreme of
      that end (theta_max for top, theta_min for bottom), i = 1 the next, ...  rho =
      u^T A u / (delta u^T M_L u) (1 for the constant), cos = the M-weighted cosine with the
      constant.  The LAST block (largest k) is used.
  [SPEC-DC] rq1=<*>
      RQ(1) = 1 + 1^T Hd 1 / (gamma delta 1^T M_L 1).  (`rq=` accepted.)
  [SPEC-STOP] met|not-met|off k=<k> ...
      the stopping rule's verdict (first bare word after the tag).  `off`: the run had
      --spectral-stop-rule 0 and ran to its cap on purpose (the tight type-2 runs, R6a / R7);
      not flagged.
  [SPEC-CERT] end=top|bottom i=<j> rq=<*> res=<*> theta=<> rho=<> cos=<>
      the tight check of one Ritz vector: its Rayleigh quotient at the tight tolerance and
      the true residual ||H u - rq P u||_{P^-1} / ||u||_P.  end / i as in [SPEC-RITZ]; if end
      is missing, rq >= 1 counts as top and rq < 1 as bottom; rho / cos, if missing, are
      taken from the [SPEC-RITZ] line with the same (end, i).
  [SPEC-KAPPA] kappa0=<> kappa1=<> label0="..." label1="..."
      the driver's own values (`kappa_0=` / `kappa_1=` accepted); cross-checked, not used.
  [SPEC-SOLVES] failed=<*> total=<> max_its=<> max_relres=<>
      incremental-solve failures (hit the Krylov cap) of THIS process / segment; spectra.py
      sums `failed` and `total` over the segment logs (so the driver must NOT carry totals
      across a restart).
  [SPEC] done
      the success marker; a segment log without it did not finish.

state.txt: one `key value` per line (`key=value` / `key: value` tolerated; the value is the
rest of the line).  Existing keys: k target ckpt seed ranks full_hessian pencil_prec
pencil_k.  New (format 2): `format 2`, `gamma <g>`, `map_beta <path>`, `map_beta_sha256
<hex>`, and one `inc_rtol_seg<n> <rtol>` per segment n = 1, 2, ...  (any key containing
`rtol` is listed as a tolerance).  A directory whose state.txt has no `format`, or format < 2,
is refused by `kappa` (old numbers must not mix with new ones).

Segment logs: <dir>/run.log.<jobid> (results_h1exp/R6_spectra/run.sh writes one per segment
and appends it to <dir>/run.log).  Without them, <dir>/run.log is read as one segment.
--log overrides both.  The final values come from the LAST segment log with `[SPEC] done`.
"""
import argparse, glob, os, re, shlex, sys
import numpy as np

FORMAT_MIN = 2
LABEL_REG = "lower bound; lambda_min taken as 1"
LABEL_PENCIL = "lower bound"


# ---------------------------------------------------------------- T.txt (API unchanged)

def read_T(d, K=None):
    a, b = [], []
    for line in open(os.path.join(d, "T.txt")):
        if line.startswith("#"):
            continue
        j, aj, bj = line.split()
        a.append(float(aj)); b.append(float(bj))
    a, b = np.array(a), np.array(b)
    if K is not None:
        if K > len(a):
            sys.exit("T.txt has %d steps, --k %d asked" % (len(a), K))
        a, b = a[:K], b[:K]
    return a, b            # alpha_0..alpha_{k-1}, beta_1..beta_k  (b[-1] = beta_k, the last)


def ritz(a, b):
    """Ritz values and residual bounds of T_k (k = len(a)): theta_i, beta_k |S_{k-1,i}|."""
    from scipy.linalg import eigh_tridiagonal
    theta, S = eigh_tridiagonal(a, b[:-1])
    bound = b[-1] * np.abs(S[-1, :])
    w0 = S[0, :] ** 2                  # Gauss-quadrature weights (squared first components)
    return theta, bound, w0


# ---------------------------------------------------------------- state.txt

def read_state(d):
    """state.txt -> dict of strings (None if the file is missing)."""
    fn = os.path.join(d, "state.txt")
    if not os.path.isfile(fn):
        return None
    st = {}
    for line in open(fn, errors="replace"):
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        m = re.match(r"([A-Za-z_][\w.-]*)\s*(?:[=:]\s*|\s+)(.*)$", line)
        if m:
            st[m.group(1).lower()] = m.group(2).strip()
    return st


def state_format(st):
    try:
        return int(float(st.get("format", "")))
    except ValueError:
        return None


def state_int(st, key, default=None):
    try:
        return int(float(st[key]))
    except (KeyError, ValueError):
        return default


class FormatError(Exception):
    pass


def require_new_format(d):
    st = read_state(d)
    if st is None:
        raise FormatError("%s: no state.txt -- not a spectral run directory (or the run never "
                          "reached its first checkpoint)" % d)
    f = state_format(st)
    if f is None or f < FORMAT_MIN:
        raise FormatError(
            "%s: state.txt has %s -- an OLD-FORMAT spectral directory (before dev/SPECTRAL-PLAN.md, "
            "2026-09-25: REG kappa from an unconverged Ritz theta_min, inexact P^-1, no tight "
            "check).  Its numbers must not be mixed with the new ones, so `kappa` refuses it "
            "(`ritz --old` still lists its Ritz values, marked as old)."
            % (d, "no `format` key" if f is None else "format %d < %d" % (f, FORMAT_MIN)))
    return st


# ---------------------------------------------------------------- log parsing

TAG_RE = re.compile(r"\[(SPEC(?:-[A-Z0-9]+)?)\]\s*(.*)$")


def parse_kv(rest):
    """`a=1 b = 2 c="x y" word` -> ({'a': '1', 'b': '2', 'c': 'x y'}, ['word'])."""
    rest = re.sub(r"\s*=\s*", "=", rest)
    try:
        toks = shlex.split(rest)
    except ValueError:
        toks = rest.split()
    kv, words = {}, []
    for t in toks:
        if "=" in t:
            k, v = t.split("=", 1)
            kv[k.strip().lower()] = v.strip().rstrip(",;")
        else:
            words.append(t.rstrip(",;:"))
    return kv, words


def num(kv, *keys):
    for k in keys:
        if k in kv:
            try:
                return float(kv[k])
            except ValueError:
                return None
    return None


def parse_log(path):
    """One segment log -> dict of its tagged records."""
    rec = dict(ritz=[], dc=None, stop=None, cert=[], kappa=None, solves=[], done=False, path=path)
    for line in open(path, errors="replace"):
        m = TAG_RE.search(line)
        if not m:
            continue
        tag, rest = m.group(1), m.group(2)
        kv, words = parse_kv(rest)
        if tag == "SPEC":
            if words and words[0].lower() == "done":
                rec["done"] = True
        elif tag == "SPEC-RITZ":
            th = num(kv, "theta")
            if th is None:
                continue
            rec["ritz"].append(dict(k=num(kv, "k"), end=kv.get("end"), i=num(kv, "i"), theta=th,
                                    bound=num(kv, "bound"), rho=num(kv, "rho"),
                                    cos=num(kv, "cos", "cosine")))
        elif tag == "SPEC-DC":
            v = num(kv, "rq1", "rq", "rq(1)")
            if v is not None:
                rec["dc"] = v
        elif tag == "SPEC-STOP":
            w = [x.lower() for x in words]
            first = w[0].replace("not_met", "not-met") if w else ""
            if first in ("met", "not-met", "off"):   # the contract: the first bare word
                verdict = first
            else:
                verdict = "not-met" if ("not-met" in w or "not_met" in w) else "met" if "met" in w else "?"
            rec["stop"] = dict(verdict=verdict, k=num(kv, "k"), text=rest.strip())
        elif tag == "SPEC-CERT":
            rq = num(kv, "rq")
            if rq is None:
                continue
            rec["cert"].append(dict(end=kv.get("end"), i=num(kv, "i"), rq=rq, res=num(kv, "res", "residual"),
                                    theta=num(kv, "theta"), rho=num(kv, "rho"),
                                    cos=num(kv, "cos", "cosine")))
        elif tag == "SPEC-KAPPA":
            rec["kappa"] = dict(k0=num(kv, "kappa0", "kappa_0"), k1=num(kv, "kappa1", "kappa_1"), kv=kv)
        elif tag == "SPEC-SOLVES":
            f = num(kv, "failed", "failures", "fail")
            if f is not None:
                rec["solves"].append(dict(failed=f, total=num(kv, "total", "solves"),
                                          max_its=num(kv, "max_its"), max_relres=num(kv, "max_relres")))
    return rec


def segment_logs(d, logs=None):
    if logs:
        return list(logs)
    segs = [p for p in glob.glob(os.path.join(d, "run.log.*")) if re.search(r"\.\d+$", p)]
    if segs:
        return sorted(segs, key=lambda p: int(p.rsplit(".", 1)[1]))
    if os.path.isfile(os.path.join(d, "run.log")):
        return [os.path.join(d, "run.log")]
    return []


# ---------------------------------------------------------------- the kappa rules

def last_ritz_block(ritz_rows):
    if not ritz_rows:
        return []
    ks = [r["k"] for r in ritz_rows if r["k"] is not None]
    if ks:                                     # the largest k; the driver prints that block
        kmax = max(ks)                         # both at its last checkpoint and at the end
        ritz_rows = [r for r in ritz_rows if r["k"] == kmax]
    seen = {}                                  # the last line per (end, i)
    for r in ritz_rows:
        seen[(r["end"], r["i"])] = r
    return list(seen.values())


def split_ends(certs):
    """certified vectors -> (top, sorted descending by rq; bottom, sorted ascending)."""
    top, bot = [], []
    for c in certs:
        e = (c["end"] or "").lower()
        if e.startswith("top") or e == "max":
            top.append(c)
        elif e.startswith("bot") or e == "min":
            bot.append(c)
        elif c["rq"] >= 1.0:
            top.append(c)
        else:
            bot.append(c)
    top.sort(key=lambda c: -c["rq"]); bot.sort(key=lambda c: c["rq"])
    return top, bot


def res_rule(x):
    """SPECTRAL-PLAN 3.4: the accepted uncertainty of a reported value x."""
    return max(0.01 * abs(x - 1.0), 1e-3)


def analyse(d, logs=None):
    """A new-format run directory -> its T4 entry (dict).  Raises FormatError / RuntimeError."""
    st = require_new_format(d)
    pp = state_int(st, "pencil_prec")
    fh = state_int(st, "full_hessian")
    if pp is None or fh is None:
        raise RuntimeError("%s: state.txt lacks pencil_prec / full_hessian" % d)
    paths = segment_logs(d, logs)
    if not paths:
        raise RuntimeError("%s: no run.log.<jobid> / run.log (pass --log)" % d)
    recs = [parse_log(p) for p in paths]
    done = [r for r in recs if r["done"]]
    if not done:
        raise RuntimeError("%s: no segment log with `[SPEC] done` (%s): the run has not finished"
                           % (d, ", ".join(os.path.basename(p) for p in paths)))
    fin = done[-1]
    flags = []
    if recs[-1] is not fin:
        flags.append("a later segment (%s) has no `[SPEC] done`; values from %s"
                     % (os.path.basename(recs[-1]["path"]), os.path.basename(fin["path"])))
    if not fin["cert"]:
        raise RuntimeError("%s: %s has `[SPEC] done` but no [SPEC-CERT] lines" % (d, fin["path"]))

    ritzblk = last_ritz_block(fin["ritz"])
    rmap = {((r["end"] or "").lower(), r["i"]): r for r in ritzblk}
    for c in fin["cert"]:                         # rho / cos from the matching Ritz line
        r = rmap.get(((c["end"] or "").lower(), c["i"]))
        if r:
            for key in ("rho", "cos", "theta"):
                if c[key] is None:
                    c[key] = r[key]
    top, bot = split_ends(fin["cert"])
    out = dict(dir=d, hessian="full" if fh else "gn",
               prec=("lg%d" % state_int(st, "pencil_k", 0)) if pp else "reg",
               gamma=st.get("gamma"), k=state_int(st, "k"), format=state_format(st),
               map_beta=st.get("map_beta"), map_beta_sha256=st.get("map_beta_sha256"),
               tolerances={k: v for k, v in st.items() if "rtol" in k},
               top=top, bottom=bot, ritz=ritzblk, dc=fin["dc"], stop=fin["stop"],
               driver_kappa=fin["kappa"], kappa0=None, kappa1=None, label=None, flags=flags)
    if not top:
        raise RuntimeError("%s: no certified top vector" % d)
    for c in top + bot:
        if c["res"] is None:
            flags.append("certified rq %.6e has no residual" % c["rq"])
        elif c["res"] > res_rule(c["rq"]):
            flags.append("tight residual %.2e of rq %.6e above the rule max(1%%|rq-1|, 1e-3) = %.2e: "
                         "rerun tighter (SPECTRAL-PLAN 3.4)" % (c["res"], c["rq"], res_rule(c["rq"])))
    if pp == 0:                                   # REG: lambda_min taken as 1 (3.2)
        out["label"] = LABEL_REG
        out["kappa0"] = top[0]["rq"] / 1.0
        if len(top) > 1:
            out["kappa1"] = top[1]["rq"] / 1.0    # the constant / top outlier removed (3.5)
        else:
            flags.append("only one certified top vector: kappa_1 not available")
        rho = top[0]["rho"]
        if rho is None:
            flags.append("top mode's rho not logged: constant mode not identified")
        elif not (0.5 < rho < 2.0):
            flags.append("top mode is NOT the constant mode (rho %.3g); kappa_1 still removes the "
                         "top mode by rule" % rho)
        if len(top) > 1 and top[1]["rho"] is not None and top[1]["rho"] < 2.0:
            flags.append("second mode has rho %.3g (expected >> 1)" % top[1]["rho"])
        if fin["dc"] is not None and fin["dc"] > top[0]["rq"] * (1 + 1e-6):
            flags.append("RQ(1) = %.6e exceeds RQ_max = %.6e: the top was not found" % (fin["dc"], top[0]["rq"]))
    else:                                         # pencil: both ends (3.3)
        out["label"] = LABEL_PENCIL
        if not bot:
            raise RuntimeError("%s: pencil run without a certified bottom vector" % d)
        if bot[0]["rq"] <= 0 or (ritzblk and min(r["theta"] for r in ritzblk) <= 0):
            flags.append("theta_min <= 0 (rq_min %.6e): FLAGGED, kappa not reported" % bot[0]["rq"])
            out["label"] = "not reported: theta_min <= 0"
        else:
            out["kappa0"] = top[0]["rq"] / bot[0]["rq"]
            if len(top) > 1 and len(bot) > 1 and bot[1]["rq"] > 0:
                out["kappa1"] = top[1]["rq"] / bot[1]["rq"]
            else:
                flags.append("fewer than two certified vectors at an end: kappa_1 not available")
    if fin["stop"] is None:
        flags.append("no [SPEC-STOP] line")
    elif fin["stop"]["verdict"] not in ("met", "off"):
        flags.append("stopping rule %s at k=%s: extend in place" % (fin["stop"]["verdict"], fmt(fin["stop"]["k"], "%d")))
    dk = fin["kappa"]
    if dk and dk["k0"] is not None and out["kappa0"] is not None:
        if abs(dk["k0"] - out["kappa0"]) > 1e-6 * abs(out["kappa0"]):
            flags.append("driver's kappa_0 %.6e differs from ours %.6e" % (dk["k0"], out["kappa0"]))
    sol = [s for r in recs for s in r["solves"]]  # summed over EVERY segment log (section 5)
    out["solves_failed"] = int(sum(s["failed"] for s in sol)) if sol else None
    tot = [s["total"] for s in sol if s["total"] is not None]
    out["solves_total"] = int(sum(tot)) if tot else None
    if not sol:
        flags.append("no [SPEC-SOLVES] line: solver failures unknown")
    elif out["solves_failed"]:
        flags.append("%d incremental solves hit the Krylov cap" % out["solves_failed"])
    out["segments"] = len(recs)
    return out


def fmt(x, f="%.4e"):
    return "---" if x is None else f % x


def print_entry(e):
    print("%s: %s / %s, gamma %s, k = %s, %d segment(s)" % (e["dir"], e["hessian"], e["prec"],
          e["gamma"], e["k"], e["segments"]))
    if e["tolerances"]:
        print("  tolerances: " + ", ".join("%s %s" % kv for kv in sorted(e["tolerances"].items())))
    print("  MAP: %s  sha256 %s" % (e["map_beta"], e["map_beta_sha256"]))
    print("  kappa_0 = %s   kappa_1 = %s   (%s)" % (fmt(e["kappa0"]), fmt(e["kappa1"]), e["label"]))
    for name, rows in (("top", e["top"]), ("bottom", e["bottom"])):
        for j, c in enumerate(rows):
            print("  cert %-6s %d: rq %.6e +- %s   rho %s  cos %s" % (name, j, c["rq"], fmt(c["res"], "%.2e"),
                  fmt(c["rho"], "%.3g"), fmt(c["cos"], "%.3f")))
    if e["ritz"]:
        tops = sorted([r for r in e["ritz"] if not (r["end"] or "").lower().startswith("bot")],
                      key=lambda r: -r["theta"])[:5]
        print("  top %d Ritz values (last [SPEC-RITZ] block):" % len(tops))
        for r in tops:
            print("    theta %.6e  bound %s  rho %s  cos %s" % (r["theta"], fmt(r["bound"], "%.2e"),
                  fmt(r["rho"], "%.3g"), fmt(r["cos"], "%.3f")))
    if e["dc"] is not None:
        print("  RQ(1) = %.6e (a lower bound on lambda_max)" % e["dc"])
    print("  stop: %s" % (e["stop"]["text"] if e["stop"] else "---"))
    print("  incremental solves failed: %s of %s" % (fmt(e["solves_failed"], "%d"), fmt(e["solves_total"], "%d")))
    for f in e["flags"]:
        print("  FLAG: " + f)


def cmd_kappa(args):
    rows, bad = [], 0
    for d in args.dirs:
        try:
            e = analyse(d, args.log)
        except (FormatError, RuntimeError) as ex:
            print("REFUSED: %s" % ex, file=sys.stderr); bad += 1; continue
        print_entry(e); rows.append(e)
    if args.csv and rows:
        with open(args.csv, "w") as f:
            f.write("dir,hessian,prec,gamma,k,kappa0,kappa1,label,rq_max,res_max,rq_min,res_min,"
                    "rq1,stop,solves_failed,solves_total,flags\n")
            for e in rows:
                b = e["bottom"][0] if e["bottom"] else None
                f.write(",".join(str(x) for x in [
                    e["dir"], e["hessian"], e["prec"], e["gamma"], e["k"], fmt(e["kappa0"], "%.6e"),
                    fmt(e["kappa1"], "%.6e"), '"%s"' % e["label"], "%.10e" % e["top"][0]["rq"],
                    fmt(e["top"][0]["res"], "%.3e"), fmt(b["rq"] if b else None, "%.10e"),
                    fmt(b["res"] if b else None, "%.3e"), fmt(e["dc"], "%.10e"),
                    e["stop"]["verdict"] if e["stop"] else "", fmt(e["solves_failed"], "%d"),
                    fmt(e["solves_total"], "%d"), '"%s"' % "; ".join(e["flags"]).replace('"', "'")]) + "\n")
        print("wrote", args.csv)
    if bad:
        sys.exit(1)


# ---------------------------------------------------------------- ritz / slq / pcg

def cmd_ritz(args):
    st = read_state(args.dir)
    old = st is None or (state_format(st) or 0) < FORMAT_MIN
    if old and not args.old:
        sys.exit("REFUSED: %s is an old-format spectral directory (no state.txt `format` >= %d); "
                 "pass --old to list its Ritz values anyway (not for the paper)" % (args.dir, FORMAT_MIN))
    a, b = read_T(args.dir, args.k)
    k = len(a)
    theta, bound, _ = ritz(a, b)
    order = np.argsort(-np.abs(theta - 1.0))
    imin, imax = np.argmin(theta), np.argmax(theta)
    conv = bound < args.eps / 10.0
    n_above = int(np.sum((theta > 1 + args.eps) & conv))
    n_below = int(np.sum((theta < 1 - args.eps) & conv))
    if old:
        print("=" * 78 + "\nOLD FORMAT (pre-SPECTRAL-PLAN 2026-09-25): not for the paper\n" + "=" * 78)
    print("dir %s: k = %d Lanczos steps" % (args.dir, k))
    print("theta_max %.6e (bound %.2e)   theta_min %.6e (bound %.2e)   [loose Ritz values; T4's "
          "kappa: `spectra.py kappa`]" % (theta[imax], bound[imax], theta[imin], bound[imin]))
    print("Ritz values with bound < eps/10 = %.1e: %d of %d; among them |theta-1| > %.2g: "
          "%d above, %d below" % (args.eps / 10, int(conv.sum()), k, args.eps, n_above, n_below))
    print("\ntop %d by |theta - 1|:" % args.top)
    print("  rank        theta     |theta-1|        bound  conv")
    for r, i in enumerate(order[:args.top]):
        print("  %4d %12.6e %12.4e %12.2e  %s" % (r + 1, theta[i], abs(theta[i] - 1), bound[i],
                                                  "*" if conv[i] else ""))
    if args.out:
        with open(args.out, "w") as f:
            f.write("# rank,theta,abs_theta_minus_1,bound,converged   (k=%d, eps=%g%s)\n"
                    % (k, args.eps, ", OLD FORMAT" if old else ""))
            for r, i in enumerate(order):
                f.write("%d,%.10e,%.6e,%.3e,%d\n" % (r + 1, theta[i], abs(theta[i] - 1), bound[i], int(conv[i])))
        print("wrote", args.out)


def cmd_slq(args):
    sys.exit("REFUSED: `slq` is disabled.  The SLQ counts from --spectral slq are biased (colored "
             "probes v0 = P^-1 b, no reorthogonalization; dev/SPECTRAL-PLAN.md section 2), and the "
             "driver now aborts that mode.  R7's independent check is deferred (section 10).")


def cmd_pcg(args):
    rec = []
    for line in open(args.log, errors="replace"):
        m = re.search(r"\[SPEC-PCG\] it=(\d+) rel_res=([\d.e+-]+)(?: true_rel_res=([\d.e+-]+))?", line)
        if m:
            rec.append((int(m.group(1)), float(m.group(2)), float(m.group(3)) if m.group(3) else None))
    if not rec:
        sys.exit("no [SPEC-PCG] lines in " + args.log)
    print("%d iterations; final rel_res %.3e; true residual at: %s" %
          (rec[-1][0], rec[-1][1], ", ".join("%d: %.3e" % (i, t) for i, _, t in rec if t is not None)))
    if args.out:
        with open(args.out, "w") as f:
            f.write("# it,rel_res,true_rel_res\n")
            for i, r, t in rec:
                f.write("%d,%.6e,%s\n" % (i, r, "" if t is None else "%.6e" % t))
        print("wrote", args.out)


# ---------------------------------------------------------------- self-test

def selftest(_args=None):
    import tempfile, io, contextlib
    tmp = tempfile.mkdtemp(prefix="spectra_selftest_")

    def mk(name, state, segs):
        d = os.path.join(tmp, name); os.makedirs(d)
        if state is not None:
            with open(os.path.join(d, "state.txt"), "w") as f:
                f.write(state)
        for jid, text in segs:
            with open(os.path.join(d, "run.log.%d" % jid), "w") as f:
                f.write(text)
        with open(os.path.join(d, "T.txt"), "w") as f:
            f.write("# j alpha beta\n")
            for j, (x, y) in enumerate([(2.0, 0.5), (1.5, 0.3), (1.0, 0.1)]):
                f.write("%d %.17e %.17e\n" % (j, x, y))
        return d

    base = "k 60\ntarget 200\nckpt 20\nseed 20260921\nranks 4\nfull_hessian %d\npencil_prec %d\npencil_k %d\n"
    new = "format 2\ngamma 1e-2\nmap_beta /x/beta.petsc\nmap_beta_sha256 abc123\ninc_rtol_seg1 1e-4\n"
    noise = "[PHASE] iter 0 something\nrandom line = 3\n"
    # REG on GN: two segments (the first ended by walltime), the constant mode on top
    reg1 = noise + ("[SPEC-RITZ] k=40 end=top i=0 theta=4.0e+07 bound=1e+05 rho=1.0 cos=0.999\n"
                    "[SPEC-SOLVES] failed=2 total=100 max_its=1000 max_relres=3e-4\n")
    reg2 = noise + ("[SPEC-RITZ] k=60 end=top i=0 theta=5.0e+07 bound=1e+02 rho=1.0000 cos=0.9999\n"
                    "[SPEC-RITZ] k=60 end=top i=1 theta=3.0e+05 bound=2e+01 rho=75.3 cos=0.01\n"
                    "[SPEC-RITZ] k=60 end=top i=2 theta=2.0e+05 bound=9e+01 rho=80 cos=0.0\n"
                    "[SPEC-DC] rq1 = 4.9999e+07\n"
                    "[SPEC-STOP] met k=60 rule=max(1%,1e-3)\n"
                    "[SPEC-CERT] end=top i=0 rq=5.000001e+07 res=1.0e+03\n"
                    "[SPEC-CERT] end=top i=1 rq=3.0e+05 res=5.0e+01\n"
                    "[SPEC-KAPPA] kappa0=5.000001e+07 kappa1=3.0e+05 label0=\"lower bound; lambda_min taken as 1\"\n"
                    "[SPEC-SOLVES] failed=1 total=50\n[SPEC] done\n")
    d = mk("reg", new + base % (0, 0, 0), [(101, reg1), (102, reg2)])
    e = analyse(d)
    assert e["label"] == LABEL_REG and abs(e["kappa0"] - 5.000001e7) < 1 and e["kappa1"] == 3.0e5, e
    assert e["top"][0]["rho"] == 1.0 and e["solves_failed"] == 3 and e["solves_total"] == 150, e
    assert e["dc"] == 4.9999e7 and e["stop"]["verdict"] == "met" and e["segments"] == 2
    assert any("Krylov cap" in f for f in e["flags"]) and not any("rerun" in f for f in e["flags"]), e["flags"]
    assert not any("constant" in f for f in e["flags"]), e["flags"]

    # pencil on the full Hessian: both ends, certs without `end=` (inferred from rq vs 1),
    # one residual above the rule, the stopping rule not met
    pen = ("[SPEC-RITZ] k=120 end=top i=0 theta=12.0 bound=1e-3\n[SPEC-RITZ] k=120 end=bottom i=0 theta=0.2 bound=1e-3\n"
           "[SPEC-STOP] not-met k=120\n"
           "[SPEC-CERT] i=0 rq=12.5 res=1e-3\n[SPEC-CERT] i=1 rq=6.0 res=1e-3\n"
           "[SPEC-CERT] i=0 rq=0.25 res=5e-2\n[SPEC-CERT] i=1 rq=0.5 res=1e-4\n"
           "[SPEC-SOLVES] failed=0 total=300\n[SPEC] done\n")
    e = analyse(mk("pen", new + base % (1, 1, 50), [(7, pen)]))
    assert e["prec"] == "lg50" and e["label"] == LABEL_PENCIL, e
    assert abs(e["kappa0"] - 50.0) < 1e-12 and abs(e["kappa1"] - 12.0) < 1e-12, e
    assert any("rerun tighter" in f for f in e["flags"]) and any("extend in place" in f for f in e["flags"])

    # pencil with theta_min <= 0: flagged, no kappa
    e = analyse(mk("neg", new + base % (1, 1, 10), [(8, pen.replace("rq=0.25", "rq=-0.01"))]))
    assert e["kappa0"] is None and "theta_min <= 0" in e["label"], e

    # old format (no `format` key), format 1, no state.txt: refused
    for name, st in (("old", base % (0, 0, 0)), ("fmt1", "format 1\n" + base % (0, 0, 0)), ("nostate", None)):
        try:
            analyse(mk(name, st, [(9, reg2)])); raise AssertionError("old/absent format accepted: " + name)
        except FormatError:
            pass
    # a run without `[SPEC] done`: refused
    try:
        analyse(mk("notdone", new + base % (0, 0, 0), [(10, reg1)])); raise AssertionError("unfinished accepted")
    except RuntimeError as ex:
        assert "[SPEC] done" in str(ex)
    # key=value / colon state formats
    assert analyse(mk("kv", "format=2\ngamma: 0.1\n" + base % (0, 0, 0), [(11, reg2)]))["gamma"] == "0.1"
    # ritz: refuses old unless --old (then banner, no kappa), lists new; slq refuses
    ns = argparse.Namespace(dir=os.path.join(tmp, "old"), k=None, eps=0.1, top=3, out=None, old=False)
    try:
        cmd_ritz(ns); raise AssertionError("ritz accepted an old dir")
    except SystemExit:
        pass
    ns.old = True
    with contextlib.redirect_stdout(io.StringIO()) as s:
        cmd_ritz(ns)
    assert "OLD FORMAT" in s.getvalue() and "kappa lower bound" not in s.getvalue()
    ns.dir, ns.old = os.path.join(tmp, "reg"), False
    with contextlib.redirect_stdout(io.StringIO()) as s:
        cmd_ritz(ns)
    assert "OLD FORMAT" not in s.getvalue()
    try:
        cmd_slq(None); raise AssertionError("slq not refused")
    except SystemExit as ex:
        assert "REFUSED" in str(ex)
    # the kappa subcommand end to end, with the CSV; an old dir in the list fails the command
    csv = os.path.join(tmp, "t4.csv")
    with contextlib.redirect_stdout(io.StringIO()):
        cmd_kappa(argparse.Namespace(dirs=[os.path.join(tmp, "reg"), os.path.join(tmp, "pen")], log=None, csv=csv))
    assert len(open(csv).read().splitlines()) == 3
    with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()) as err:
        try:
            cmd_kappa(argparse.Namespace(dirs=[os.path.join(tmp, "old")], log=None, csv=None))
            raise AssertionError("kappa accepted an old dir")
        except SystemExit:
            pass
    assert "OLD-FORMAT" in err.getvalue()
    import shutil
    shutil.rmtree(tmp)
    print("selftest OK")


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    p = sub.add_parser("kappa"); p.add_argument("dirs", nargs="+")
    p.add_argument("--log", action="append", help="segment log(s) instead of <dir>/run.log.<jobid> (one dir only)")
    p.add_argument("--csv"); p.set_defaults(fn=cmd_kappa)
    p = sub.add_parser("ritz"); p.add_argument("dir"); p.add_argument("--k", type=int); p.add_argument("--eps", type=float, default=0.1)
    p.add_argument("--top", type=int, default=20); p.add_argument("--out"); p.add_argument("--old", action="store_true")
    p.set_defaults(fn=cmd_ritz)
    p = sub.add_parser("slq"); p.add_argument("rest", nargs="*"); p.set_defaults(fn=cmd_slq)
    p = sub.add_parser("pcg"); p.add_argument("log"); p.add_argument("--out"); p.set_defaults(fn=cmd_pcg)
    p = sub.add_parser("selftest"); p.set_defaults(fn=selftest)
    a = ap.parse_args()
    if a.cmd == "kappa" and a.log and len(a.dirs) > 1:
        ap.error("--log applies to one directory")
    a.fn(a)


if __name__ == "__main__":
    main()
