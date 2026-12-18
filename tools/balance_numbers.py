#!/usr/bin/env python3
"""Numbers for the row-balancing paragraph of the paper: how unevenly the row fits are spread over the
ranks before the redistribution, what the redistribution predicts after it, and how many rows it moves.

  balance_numbers.py --log <run.log> [--log ...] [--dump <fitdump prefix> [--k K]] --out balance_numbers.txt

From each run.log, every preconditioner build's own lines ([PENCIL-FIT], [PENCIL-BALANCE], [PENCIL],
[PENCIL-LADDER]).  "Before" is what a rank's OWN rows would cost it: the work instrument (fit points x LM
basis evaluations x modes) and the window nodes, both summed per owner rank, max over the mean.  "After" is
the predicted max/mean of the plan the rule acted on (the tolerance is 0.1, so 1.10 means the rule met it;
the measured per-rank fit wall does not show the residual, since every rank waits in the fit's closing
collective).  The rows moved are summed over the build's ladder rungs (or a sweep's counts); a build at a
fixed probe count (--strategy 0 --pencil-k N) gives the per-fit number.

From a fit dump (LGH_FIT_DUMP; the rank files are the OWNER ranks), the distribution behind "before": per
owner rank, the sum of the rows' measured seconds and work; the busiest rank against the mean and median;
how few rows carry half the seconds; and the share of a row's seconds that the rule can move at all (the
LM search; the window gather, the coarsening and the full-window re-score stay with the owner)."""
import argparse, glob, os, re, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)


def builds_from_log(path):
    txt = open(path, errors="replace").read()
    inv = re.search(r"\[INVOCATION\] mpirun -n (\d+) \S+ (.*)", txt)
    P = int(inv.group(1)) if inv else None
    flags = inv.group(2) if inv else ""
    def flag(name, default=None):
        m = re.findall(r"--%s (\S+)" % re.escape(name), flags)
        return m[-1] if m else default
    fixed_k = flag("pencil-k") if flag("strategy", "1") == "0" else None
    sweep = [int(k) for k in re.findall(r"\[PENCIL-SWEEP\] k=(\d+) \(", txt)]
    out = []
    for m in re.finditer(r"\[PENCIL-FIT\] iter (\d+): fit wall per rank max=([0-9.]+) mean=([0-9.]+) min=([0-9.]+) s \(max/mean ([0-9.]+)\)", txt):
        it = int(m.group(1)); b = dict(iter=it, wall_max=float(m.group(2)), wall_mean=float(m.group(3)), wall_min=float(m.group(4)))
        seg = txt[m.start():m.start() + 4000]
        w = re.search(r"window nodes per rank max=([0-9.e+]+) mean=([0-9.e+]+) \(max/mean ([0-9.]+)\), total ([0-9.e+]+), ([0-9.]+) per row", seg)
        if w: b.update(win_max=float(w.group(1)), win_mean=float(w.group(2)), win_ratio=float(w.group(3)), win_total=float(w.group(4)), win_per_row=float(w.group(5)))
        k = re.search(r"LM evaluations total ([0-9.e+]+); work \(points x evals x modes\) total ([0-9.e+]+), busiest rank ([0-9.e+]+) \(max/mean ([0-9.]+)\), largest row ([0-9.e+]+); row seconds busiest rank ([0-9.]+) s", seg)
        if k: b.update(evals=float(k.group(1)), work_total=float(k.group(2)), work_max=float(k.group(3)), work_ratio=float(k.group(4)), work_row_max=float(k.group(5)), rowsec_max=float(k.group(6)))
        bl = re.search(r"\[PENCIL-BALANCE\] iter %d: tolerance ([0-9.e-]+): ([0-9]+) rows fitted elsewhere over the ladder \(([0-9]+) reverted by the byte cap\), ([0-9.]+) MB on the wire, predicted imbalance ([0-9.]+) on the last rung" % it, txt)
        if bl: b.update(tol=float(bl.group(1)), moved=int(bl.group(2)), reverted=int(bl.group(3)), mb=float(bl.group(4)), after=float(bl.group(5)))
        pm = re.search(r"\[PENCIL\] iter %d: rc=\S+ qcE=(\S+) .*? fit=(\d+) fallback=(\d+)" % it, txt)
        if pm: b.update(qcE=float(pm.group(1)), rows_fit=int(pm.group(2)), rows_fb=int(pm.group(3)))
        lm = re.search(r"\[PENCIL-LADDER\] iter %d: final k=(\d+) rungs=(\d+)" % it, txt)
        if sweep: b.update(k=max(sweep), fits=len(sweep), kind="fit sweep over %s probes (one fit per count)" % ", ".join(str(v) for v in sweep))
        elif lm and int(lm.group(2)) > 1: b.update(k=int(lm.group(1)), fits=int(lm.group(2)), kind="probe ladder of %s rungs ending at %s probes" % (lm.group(2), lm.group(1)))
        elif fixed_k: b.update(k=int(fixed_k), fits=1, kind="one fit at %s probes" % fixed_k)
        else: b.update(k=None, fits=1, kind="one fit")
        b["P"] = P
        out.append(b)
    return out


def dump_numbers(prefix, k):
    import fitdump
    files = sorted(glob.glob(prefix + "_c*_k%d.rank*" % k) if k else glob.glob(prefix + "_c*_k*.rank*"))
    files = [f for f in files if re.search(r"_c\d+_k\d+\.rank\d+$", f)]      # not the .modes.rank<r> sidecars
    if not files:
        return None
    ks = sorted({int(re.search(r"_k(\d+)\.rank", f).group(1)) for f in files}); kk = k or ks[-1]
    files = [f for f in files if re.search(r"_k%d\.rank" % kk, f)]
    calls = sorted({int(re.search(r"_c(\d+)_k", f).group(1)) for f in files}); cc = calls[-1]
    files = sorted([f for f in files if re.search(r"_c%d_k" % cc, f)], key=lambda f: int(re.search(r"rank(\d+)$", f).group(1)))
    sec, work, pts, srch, nrows, nfit = [], [], [], [], 0, 0
    allsec, allsrch = [], []
    for f in files:
        hdr, r = fitdump.read_rank_file(f)
        if hdr["version"] < 5 or r.shape[1] <= 32:
            return dict(error="dump version %d has no per-row seconds / search split (v5 needed)" % hdr["version"])
        fit = r[:, 25] == 0                        # the searched fit shipped: the rows the rule can move
        s = np.nan_to_num(r[:, 30]); w = np.nan_to_num(r[:, 29]); p = np.nan_to_num(r[:, 27]); q = np.nan_to_num(r[:, 32])
        sec.append(s.sum()); work.append(w.sum()); pts.append(p.sum()); srch.append(q[fit].sum())
        allsec.extend(s.tolist()); allsrch.extend(q[fit].tolist()); nrows += len(r); nfit += int(fit.sum())
    sec, work, pts, srch = (np.array(v) for v in (sec, work, pts, srch))
    allsec = np.sort(np.array(allsec))[::-1]; cum = np.cumsum(allsec) / allsec.sum()
    half = int(np.searchsorted(cum, 0.5)) + 1
    return dict(k=kk, call=cc, P=len(files), rows=nrows, rows_fit=nfit,
                sec_total=sec.sum(), sec_max=sec.max(), sec_mean=sec.mean(), sec_median=float(np.median(sec)),
                sec_ratio=sec.max() / sec.mean(), sec_top_share=sec.max() / sec.sum(),
                work_ratio=work.max() / work.mean(), pts_ratio=pts.max() / pts.mean(),
                rows_half=half, rows_half_pct=100.0 * half / nrows,
                movable=srch.sum() / sec.sum(), movable_busiest=srch[np.argmax(sec)] / sec.max())


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--log", action="append", default=[], help="a run.log (every build in it is reported)")
    ap.add_argument("--dump", action="append", default=[], help="a fit-dump prefix, e.g. <dir>/fitdump/fit")
    ap.add_argument("--k", type=int, default=None, help="the dump's probe count to use (default: the largest)")
    ap.add_argument("--out", default="balance_numbers.txt")
    a = ap.parse_args()
    L = ["Row balancing of the preconditioner's fits: numbers for the paper's introduction of it",
         "(tools/balance_numbers.py; definitions in its header).", ""]
    for log in a.log:
        if not os.path.exists(log):
            L.append("LOG %s: not here (not synced, or the run has not happened)" % log); L.append(""); continue
        bs = builds_from_log(log)
        L.append("LOG %s  (%s ranks): %d build%s" % (log, bs[0]["P"] if bs else "?", len(bs), "" if len(bs) == 1 else "s"))
        for b in bs:
            rows = b.get("rows_fit", 0) + b.get("rows_fb", 0)
            L.append("  build at Newton iteration %d: %s; %s rows (%s fitted, %s baseline)%s" % (
                b["iter"], b.get("kind"), rows or "?", b.get("rows_fit", "?"), b.get("rows_fb", "?"),
                "; qcE %.3f" % b["qcE"] if "qcE" in b else ""))
            if "work_ratio" in b:
                L.append("    before: the busiest rank's own rows hold %.1fx the mean work (fit points x evaluations x modes)," % b["work_ratio"])
                L.append("            and %.1fx the mean window nodes;" % b.get("win_ratio", float("nan")))
                L.append("            the busiest rank's rows took %.0f s of fitting in all (wherever they ran)" % b["rowsec_max"])
            if "moved" in b:
                fits = b.get("fits", 1) or 1
                L.append("    moved:  %d row fits sent to another rank over %d fit%s (%.1f%% of the %d rows per fit on average), %.0f MB on the wire, %d reverted by the byte cap"
                         % (b["moved"], fits, "" if fits == 1 else "s", 100.0 * b["moved"] / (rows * fits) if rows else float("nan"), rows, b["mb"], b["reverted"]))
                L.append("    after:  predicted max/mean %.2f on the last fit's plan (tolerance %g)" % (b["after"], b["tol"]))
            L.append("    measured fit wall per rank: max %.0f, mean %.0f, min %.0f s (every rank waits at the end, so this is not the residual imbalance)"
                     % (b["wall_max"], b["wall_mean"], b["wall_min"]))
        L.append("")
    for d in a.dump:
        r = dump_numbers(d, a.k)
        if r is None:
            L.append("DUMP %s: no files (not synced, or the run has not happened)" % d); L.append(""); continue
        if "error" in r:
            L.append("DUMP %s: %s" % (d, r["error"])); L.append(""); continue
        L += ["DUMP %s (k=%d, call %d, %d owner ranks, %d rows, %d with a searched fit): the distribution before balancing" % (d, r["k"], r["call"], r["P"], r["rows"], r["rows_fit"]),
              "    seconds of fitting per owner rank: busiest %.0f s, mean %.0f s, median %.0f s: max/mean %.1f, the busiest rank holds %.1f%% of all %.0f s"
              % (r["sec_max"], r["sec_mean"], r["sec_median"], r["sec_ratio"], 100 * r["sec_top_share"], r["sec_total"]),
              "    the same by the work instrument: max/mean %.1f; by fit points: %.1f" % (r["work_ratio"], r["pts_ratio"]),
              "    %d rows (%.1f%% of all) carry half of the fitting seconds" % (r["rows_half"], r["rows_half_pct"]),
              "    movable share (the LM search of the searched rows; the rest stays with the owner): %.0f%% of all seconds, %.0f%% on the busiest rank"
              % (100 * r["movable"], 100 * r["movable_busiest"]), ""]
    open(a.out, "w").write("\n".join(L) + "\n")
    print("\n".join(L))


if __name__ == "__main__":
    main()
