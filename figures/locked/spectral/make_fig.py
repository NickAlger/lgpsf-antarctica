#!/usr/bin/env python
"""Generator of the spectral study, F7 + T4 (dev/PLAN.md; rules dev/SPECTRAL-PLAN.md v3, 2026-09-25),
from the results_h1exp/R6_spectra/ tree that run.sh writes:

  <root>/g<gamma>/<h>_<p>_lanczos         R6b: the loose kappa run of (H, preconditioner, gamma)
  <root>/g<gamma>/<h>_<p>_lanczos_tight   R6a (pencil) / R7 (REG): the tight type-2 run
  <root>/g<gamma>/<h>_<p>_pcg_random      R8: plain PCG, random b
  <root>/g<gamma>/<h>_<p>_pcg_gradient    R8: the physical right-hand side (optional)
  h = gn | full, p = reg | lg10 | lg25 | lg55 | lg100

  make_fig.py --root <R6_spectra> --adopted <gamma> --gammas <g1,g2,...> [--out spectral.pdf]
              [--table kappa_body.tex] [--top-table top_body.tex] [--csv t4.csv]

F7 (2 x 2 at the adopted gamma; rows GN | full, columns type 1 | type 2):
  type 1  the PCG recurrence residual as a line, ENDED at the floor (the first true-residual check
          where the true residual exceeds twice the recurrence one; beyond it the recurrence says
          nothing about b - Hx), and the true residual as markers at every check, so the floor
          shows.  A physical-RHS run, where present, is dashed.
  type 2  the SETTLED Ritz values mu_k of each tight run (400 Lanczos steps, D7 revised 2026-10-28): from each end of the
          spectrum, the unbroken run of ranks whose i-th value moved by less than 1e-3 |mu_k - 1| over the last 50 steps;
          plotted against the rank from that end (filled: largest, open: smallest), every preconditioner in the middle
          column, LGPSF only in the right column.  The counts are printed.
T4 (every column from the loose kappa runs, spectra.analyse): each cell kappa_0 / kappa_1;
  REG "lower bound; lambda_min taken as 1", LGPSF "lower bound"; dagger = theta_min <= 0
  (flagged, no kappa); [n] = n incremental solves hit the Krylov cap; * = another FLAG (stopping
  rule not met, tight residual above the rule, ...: printed on stdout and in the CSV).  Extra rows
  per block: the REG count |theta - 1| > eps from the adopted gamma's tight REG run, and the
  pencil builds' qcE (N = 10/25/50/100) from the kappa runs' logs.
Companion table (--top-table): the adopted gamma's top ~5 Ritz values with rho and cosine.
Sanity check (dev/PLAN.md, 2026-09-26): at the adopted gamma the tight runs' kappa_0 (where the tight
run has its own certified values) is printed next to the loose one, with a WARNING beyond 10%.
Missing directories give "---" cells and empty curves, so a partial tree (a pilot) still builds.
"""
import argparse, csv, glob, os, re, sys
import numpy as np
import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.lines import Line2D
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import stamp; stamp.install()   # LGA_STAMP banner (Makefile), no-op when unset
import spectra

PRECS = [("reg", "REG"), ("lg10", "LGPSF10"), ("lg25", "LGPSF25"), ("lg55", "LGPSF55"), ("lg100", "LGPSF100")]
ROWS = [("gn", "Gauss-Newton Hessian"), ("full", "full Hessian")]
COLORS = {"REG": ("k", ":"), "LGPSF10": ("#1f77b4", "-"), "LGPSF25": ("#2ca02c", "-"),
          "LGPSF55": ("#d62728", "-"), "LGPSF100": ("#9467bd", "-")}
FLOOR_RATIO = 2.0


def gtex(g):
    """'1e-2' -> 10^{-2} (LaTeX, no $), '3.16e-2' -> 3.16 \\cdot 10^{-2}"""
    x = float(g)
    e = int(np.floor(np.log10(x) + 1e-12)); m = x / 10.0 ** e
    return "10^{%d}" % e if abs(m - 1) < 1e-9 else r"%g \cdot 10^{%d}" % (m, e)


def pdir(root, gamma, h, p, suffix):
    d = os.path.join(root, "g%s" % gamma, "%s_%s_%s" % (h, p, suffix))
    return d if os.path.isdir(d) else None


def pcg_curve(log):
    it, rr, tr = [], [], []
    for line in open(log, errors="replace"):
        m = re.search(r"\[SPEC-PCG\] it=(\d+) rel_res=([\d.e+-]+)(?: true_rel_res=([\d.e+-]+))?", line)
        if m:
            it.append(int(m.group(1))); rr.append(float(m.group(2))); tr.append(float(m.group(3)) if m.group(3) else np.nan)
    return np.array(it), np.array(rr), np.array(tr)


def floor_cut(it, rr, tr):
    """Index after which the recurrence line is not drawn: the first true-residual check where
    the true residual exceeds FLOOR_RATIO x the recurrence one (None: never)."""
    for i in np.where(np.isfinite(tr))[0]:
        if tr[i] > FLOOR_RATIO * rr[i]:
            return i
    return None


def run_log(d):
    p = os.path.join(d, "run.log")
    return p if os.path.exists(p) else (sorted(glob.glob(os.path.join(d, "run.log.*"))) or [None])[-1]


def qce_of(d):
    lg = run_log(d) if d else None
    if lg:
        for line in open(lg, errors="replace"):
            m = re.search(r"\[PENCIL\] iter 0: .*qcE=([\d.]+)", line)
            if m:
                return float(m.group(1))
    return None


SETTLE_TOL, SETTLE_DK = 1e-3, 50


def settled(d):
    """D7 (revised 2026-10-28): the SETTLED Ritz values of a tight run -- from each end of the spectrum, the unbroken run
    of ranks whose i-th value moved by less than SETTLE_TOL * |mu - 1| between step K - SETTLE_DK and the final step K.
    (A residual bound only says that SOME eigenvalue is near a Ritz value; where the spectrum is dense the i-th Ritz value
    is not yet the i-th eigenvalue, which bends the sorted curve down.)  Returns (K, top descending, bottom ascending)."""
    al, be = spectra.read_T(d); K = al.size
    b = np.sort(spectra.ritz(al, be)[0]); a_ = np.sort(spectra.ritz(*spectra.read_T(d, K=K - SETTLE_DK))[0])

    def prefix(x, y):
        n = min(len(x), len(y)); ok = np.abs(x[:n] - y[:n]) <= SETTLE_TOL * np.abs(y[:n] - 1)
        return n if ok.all() else int(np.argmin(ok))
    top = min(prefix(a_[::-1], b[::-1]), int((b > 1).sum())); bot = min(prefix(a_, b), int((b < 1).sum()))
    return K, b[::-1][:top], b[:bot]


def figure(a):
    """F7 (2026-10-28): rows GN | full Hessian; columns PCG | settled eigenvalues of every preconditioner | the same, LGPSF only."""
    fig, axs = plt.subplots(2, 3, figsize=(16, 7.6))
    for r, (h, rowlab) in enumerate(ROWS):
        ax, bx, cx = axs[r]
        for p, label in PRECS:
            c, ls = COLORS[label]
            for suffix, dashed in (("pcg_random", False), ("pcg_gradient", True)):
                d = pdir(a.root, a.adopted, h, p, suffix)
                lg = run_log(d) if d else None
                if not lg:
                    continue
                it, rr, tr = pcg_curve(lg)
                if it.size == 0:
                    continue
                cut = floor_cut(it, rr, tr)
                n = it.size if cut is None else cut + 1
                ax.semilogy(it[:n], rr[:n], color=c, ls="--" if dashed else ls, lw=1.2 if dashed else 1.5,
                            label=None if dashed else label)
                ok = np.isfinite(tr)
                ax.semilogy(it[ok], tr[ok], ls="", marker="x", ms=4, color=c)
            d = pdir(a.root, a.adopted, h, p, "lanczos_tight")
            if d and os.path.exists(os.path.join(d, "T.txt")):
                K, top, bot = settled(d)
                print("F7 %s %s: %d Lanczos steps, settled %d from the top (to %.4g), %d from the bottom%s"
                      % (h, label, K, top.size, top[-1] if top.size else np.nan, bot.size, (" (to %.3g)" % bot[-1]) if bot.size else ""))
                for z in ((bx, cx) if p != "reg" else (bx,)):
                    if top.size:
                        z.plot(np.arange(1, top.size + 1), top, ls="", marker="o", ms=2.5, color=c, label=label)
                    if bot.size:
                        z.plot(np.arange(1, bot.size + 1), bot, ls="", marker="o", ms=3.5, mfc="none", mec=c, mew=0.8,
                               label=None if top.size else label)
        gt = r", $\gamma = %s$" % gtex(a.adopted)
        ax.set_title("(%s) PCG convergence, %s%s" % ("ad"[r], rowlab, gt), fontsize=10); ax.grid(True, which="both", alpha=0.25)
        ax.set_xlabel("PCG iteration", fontsize=9); ax.set_ylabel(r"$\|b - Hx_j\| / \|b\|$", fontsize=9); ax.set_xlim(0, 300)
        for z, letter, what in ((bx, "be"[r], "settled eigenvalues"), (cx, "cf"[r], "settled eigenvalues, LGPSF only")):
            z.set_yscale("log"); z.axhline(1, color="gray", lw=0.8)
            z.set_title("(%s) %s, %s" % (letter, what, rowlab), fontsize=10); z.grid(True, which="both", alpha=0.25)
            z.set_xlabel("rank from each end of the spectrum", fontsize=9)
            z.set_ylabel(r"$\mu_k$ of $\widetilde{\mathbf{H}}^{-1}\mathbf{H}$", fontsize=9)
    if axs[0, 0].get_legend_handles_labels()[0]:
        axs[0, 0].legend(fontsize=7.5, loc="lower left")
    h = [Line2D([], [], color="gray", lw=1.5, label="recurrence residual (to the floor)"),
         Line2D([], [], marker="x", ls="", color="gray", ms=4, label="true residual"),
         Line2D([], [], color="gray", ls="--", label="physical right-hand side")]
    axs[1, 0].legend(handles=h, fontsize=7.5, loc="lower left")
    hd, _ = axs[0, 1].get_legend_handles_labels()
    if hd:
        axs[0, 1].legend(handles=hd, fontsize=7, loc="lower right")
    mk = [Line2D([], [], marker="o", ls="", color="gray", ms=3, label=r"largest ($\mu_k > 1$)"),
          Line2D([], [], marker="o", ls="", mfc="none", mec="gray", ms=4, label=r"smallest ($\mu_k < 1$)")]
    axs[0, 2].legend(handles=mk, fontsize=7.5, loc="center right")
    fig.tight_layout()
    fig.savefig(a.out, dpi=150); fig.savefig(os.path.splitext(a.out)[0] + ".png", dpi=110)
    print("wrote", a.out)


def entry(d):
    if not d:
        return None
    try:
        return spectra.analyse(d)
    except (spectra.FormatError, RuntimeError) as ex:
        print("REFUSED %s: %s" % (d, ex))
        return dict(refused=str(ex), dir=d)


def cell(e):
    if e is None:
        return "---"
    if "refused" in e:
        return r"n/a$^\ast$"
    if e["kappa0"] is None:
        return r"flag$^\dagger$"
    s = "%.3g" % e["kappa0"]          # kappa_0 only (2026-11-02, Nick); kappa_1 is kept in the csv (R6_spectra/t4_kappa.csv)
    if e["solves_failed"]:
        s += " [%d]" % e["solves_failed"]
    # kappa_0 only: the flags about the constant mode and the second mode concern kappa_1 (which removes the top mode)
    other = [f for f in e["flags"] if "Krylov cap" not in f and "second mode" not in f and "constant mode" not in f]
    if other:
        s += r"$^\ast$"
    return s


def tables(a):
    gammas = a.gammas.split(",")
    E = {(h, p, g): entry(pdir(a.root, g, h, p, "lanczos")) for h, _ in ROWS for p, _ in PRECS for g in gammas}
    out = [r"\begin{tabular}{ll|" + "c" * len(gammas) + "}",
           r"Hessian & preconditioner & " + " & ".join((r"$\boldsymbol{\gamma = %s}$" if g == a.adopted else r"$\gamma = %s$") % gtex(g)
                                                      for g in gammas) + r" \\ \hline"]
    for h, rowlab in ROWS:
        for j, (p, label) in enumerate(PRECS):
            out.append("%s & %s & %s \\\\" % (rowlab if j == 0 else "", label + (r" ($\lambda_{\min} := 1$)" if p == "reg" else ""),
                                             " & ".join(cell(E[(h, p, g)]) for g in gammas)))
        d = pdir(a.root, a.adopted, h, "reg", "lanczos_tight")
        cnt = []
        for g in gammas:
            if g == a.adopted and d and os.path.exists(os.path.join(d, "T.txt")):
                al, be = spectra.read_T(d)
                th, bd, _ = spectra.ritz(al, be)
                cnt.append("%d" % int(np.sum((np.abs(th - 1) > a.eps) & (bd < a.eps / 10))))
            else:
                cnt.append("---")
        out.append(r"& REG: \#$|\mu - 1| > %g$ & %s \\" % (a.eps, " & ".join(cnt)))
        q = []
        for g in gammas:
            v = [qce_of(pdir(a.root, g, h, p, "lanczos")) for p, _ in PRECS[1:]]
            q.append("---" if all(x is None for x in v) else "/".join("---" if x is None else "%.2f" % x for x in v))
        out.append(r"& builds' qc$_E$ ($N$ = 10/25/55/100) & %s \\" % " & ".join(q))
        out.append(r"\hline")
    out.append(r"\end{tabular}")
    open(a.table, "w").write("\n".join(out) + "\n"); print("wrote", a.table)

    for (h, p, g), e in sorted(E.items()):
        if e and "refused" not in e:
            print("%-4s %-5s gamma %-6s kappa_0 %s kappa_1 %s  solves failed %s%s" % (
                h, p, g, spectra.fmt(e["kappa0"], "%.4g"), spectra.fmt(e["kappa1"], "%.4g"),
                spectra.fmt(e["solves_failed"], "%d"), "".join("\n     FLAG: " + f for f in e["flags"])))

    # sanity check at the adopted gamma: the tight runs against the loose kappa runs
    for h, _ in ROWS:
        for p, _ in PRECS:
            lo = E[(h, p, a.adopted)]
            ti = entry(pdir(a.root, a.adopted, h, p, "lanczos_tight"))
            if lo and ti and "refused" not in lo and "refused" not in ti and lo["kappa0"] and ti["kappa0"]:
                rel = abs(ti["kappa0"] - lo["kappa0"]) / lo["kappa0"]
                print("sanity %-4s %-5s kappa_0 loose %.4g tight %.4g (%.1f%%)%s" % (
                    h, p, lo["kappa0"], ti["kappa0"], 100 * rel, "  WARNING: > 10%, investigate" if rel > 0.1 else ""))

    if a.top_table:
        out = [r"\begin{tabular}{ll|" + "r" * a.ntop + "}",
               r"Hessian & preconditioner & " + " & ".join(r"$\theta_%d$ ($\rho$, cos)" % (i + 1) for i in range(a.ntop)) + r" \\ \hline"]
        for h, rowlab in ROWS:
            for j, (p, label) in enumerate(PRECS):
                e = E[(h, p, a.adopted)]
                cells = []
                if e and "refused" not in e and e["ritz"]:
                    tops = sorted([r for r in e["ritz"] if not (r["end"] or "").lower().startswith("bot")], key=lambda r: -r["theta"])
                    for r in tops[:a.ntop]:
                        cells.append("%.4g (%s, %s)" % (r["theta"], spectra.fmt(r["rho"], "%.3g"), spectra.fmt(r["cos"], "%.2f")))
                cells += ["---"] * (a.ntop - len(cells))
                out.append("%s & %s & %s \\\\" % (rowlab if j == 0 else "", label, " & ".join(cells)))
            out.append(r"\hline")
        out.append(r"\end{tabular}")
        open(a.top_table, "w").write("\n".join(out) + "\n"); print("wrote", a.top_table)

    if a.csv:
        with open(a.csv, "w", newline="") as f:
            w = csv.writer(f)
            w.writerow(["hessian", "prec", "gamma", "kappa0", "kappa1", "label", "solves_failed", "solves_total", "flags", "dir"])
            for (h, p, g), e in sorted(E.items()):
                if e is None:
                    continue
                if "refused" in e:
                    w.writerow([h, p, g, "", "", "REFUSED", "", "", e["refused"], os.path.relpath(e["dir"], a.root)]); continue
                w.writerow([h, p, g, spectra.fmt(e["kappa0"], "%.6e"), spectra.fmt(e["kappa1"], "%.6e"), e["label"],
                            spectra.fmt(e["solves_failed"], "%d"), spectra.fmt(e["solves_total"], "%d"), "; ".join(e["flags"]), os.path.relpath(e["dir"], a.root)])   # relative to R6_spectra (the csv is tracked there)
        print("wrote", a.csv)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--root", required=True, help="the R6_spectra directory")
    ap.add_argument("--adopted", required=True, help="the adopted gamma, as spelled in g<gamma>")
    ap.add_argument("--gammas", required=True, help="T4 columns, comma-separated, as spelled in g<gamma>")
    ap.add_argument("--eps", type=float, default=0.1)
    ap.add_argument("--ntop", type=int, default=5)
    ap.add_argument("--out", default="spectral.pdf"); ap.add_argument("--table", default="kappa_body.tex")
    ap.add_argument("--tikz-prefix", default=None, help="also write <prefix>_eigs.tikz and <prefix>_pcg.tikz (pgfplots; spectral_tikz.py)")
    ap.add_argument("--top-table", default="top_body.tex"); ap.add_argument("--csv", default="t4.csv")
    a = ap.parse_args()
    if a.tikz_prefix:
        sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import spectral_tikz
        spectral_tikz.write(a.tikz_prefix, a, sys.modules[__name__], PRECS, ROWS, COLORS)
        print("wrote", a.tikz_prefix + "_eigs.tikz and _pcg.tikz")
    figure(a)
    tables(a)


if __name__ == "__main__":
    main()
