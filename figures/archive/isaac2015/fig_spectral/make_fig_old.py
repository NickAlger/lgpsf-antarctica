#!/usr/bin/env python
"""FROZEN (2026-09-26): the OLD-configuration generator of the spectral study (old kappa rule; make_fig.py is the current one): F7 (2 x 2: PCG convergence | preconditioned
spectrum, rows GN | full Hessian) and T4 (the kappa table), from the ymir --spectral drivers'
outputs (results/R6_spectra/, tools/spectra.py).

  make_fig.py --curve gn:REG:<lanczos dir>[:<pcg log>] --curve gn:LGPSF50:<dir>[:<log>] ...
              [--curve full:...] [--eps 0.1] [--top 500] [--out spectral.pdf]
              [--kappa gn:REG:10:<dir at K=200> ...] [--k 200] [--table kappa_body.tex]

Type 1 (left column): the [SPEC-PCG] lines of the pcg log -- the relative recurrence residual
every iteration, the true residual where computed (markers).  Type 2 (right column): the Ritz
values of the Lanczos tridiagonal (T.txt), |theta - 1| sorted descending on a log axis, filled
markers for theta > 1, open for theta < 1, faded where the residual bound exceeds a tenth of
|theta - 1| (not converged).  T4: kappa = theta_max / theta_min from the SAME K for every
entry of a row (--k truncates every tridiagonal to K rows), shown as a lower bound with the
two bounds; a dagger where the bottom Ritz value was not positive (kappa on |theta|).  Extra
rows: the number of REG Ritz values with |theta - 1| > eps (converged ones), and the build's
qcE from the run log ([PENCIL] iter 0 line) where a pencil was built.
"""
import argparse, glob, os, re, sys
import numpy as np
import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.lines import Line2D
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import stamp; stamp.install()   # LGA_STAMP banner (Makefile), no-op when unset
import spectra

COLORS = {"REG": ("k", ":"), "LGPSF10": ("#1f77b4", "-"), "LGPSF25": ("#2ca02c", "-"),
          "LGPSF50": ("#d62728", "-"), "LGPSF100": ("#9467bd", "-")}
ROWS = [("gn", "Gauss-Newton Hessian"), ("full", "full Hessian")]


def style(label):
    return COLORS.get(label, ("#7f7f7f", "-"))


def pcg_curve(log):
    it, rr, tr = [], [], []
    for line in open(log, errors="replace"):
        m = re.search(r"\[SPEC-PCG\] it=(\d+) rel_res=([\d.e+-]+)(?: true_rel_res=([\d.e+-]+))?", line)
        if m:
            it.append(int(m.group(1))); rr.append(float(m.group(2))); tr.append(float(m.group(3)) if m.group(3) else np.nan)
    return np.array(it), np.array(rr), np.array(tr)


def qce_of(d):
    logs = glob.glob(os.path.join(d, "run.log*"))
    for lg in logs:
        for line in open(lg, errors="replace"):
            m = re.search(r"\[PENCIL\] iter 0: .*qcE=([\d.]+)", line)
            if m:
                return float(m.group(1))
    return None


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--curve", action="append", default=[], help="row:LABEL:lanczos_dir[:pcg_log]")
    ap.add_argument("--kappa", action="append", default=[], help="row:LABEL:alpha:lanczos_dir")
    ap.add_argument("--eps", type=float, default=0.1); ap.add_argument("--top", type=int, default=500)
    ap.add_argument("--k", type=int, default=None, help="T4 only: truncate every tridiagonal to K steps (the same-K rule); the figure uses each run's full K")
    ap.add_argument("--out", default="spectral.pdf"); ap.add_argument("--table", default=None)
    ap.add_argument("--note", default="", help="text placed above the figure (e.g. DEV DATA)")
    ap.add_argument("--no-true-res", action="store_true",
                    help="omit the true-residual markers: ymir before the 2026-09-26 fix logged PETSc CG's "
                         "KSPBuildResidual, which for KSPCG is the recurrence residual, not b - Hx")
    a = ap.parse_args()
    if a.curve:
        fig, axs = plt.subplots(2, 2, figsize=(11, 7.6))
        seen_rows = set()
        for spec in a.curve:
            parts = spec.split(":")
            row, label, ldir = parts[0], parts[1], parts[2]
            plog = parts[3] if len(parts) > 3 and parts[3] else None
            r = [i for i, (key, _) in enumerate(ROWS) if key == row][0]
            seen_rows.add(r)
            c, ls = style(label)
            ax, bx = axs[r]
            if plog:
                it, rr, tr = pcg_curve(plog)
                ax.semilogy(it, rr, color=c, ls=ls, lw=1.5, label=label)
                ok = np.isfinite(tr) & (not a.no_true_res)
                ax.semilogy(it[ok], tr[ok], ls="", marker="x", ms=4, color=c)
            if os.path.exists(os.path.join(ldir, "T.txt")):
                al, be = spectra.read_T(ldir)          # the run's full K for the figure
                theta, bound, _ = spectra.ritz(al, be)
                d = theta - 1.0
                order = np.argsort(-np.abs(d))[:a.top]
                d, bnd = d[order], bound[order]
                conv = bnd < np.abs(d) / 10.0
                k = np.arange(1, d.size + 1)
                for sel, filled in [((d > 0), True), ((d < 0), False)]:
                    for cv, alpha in [(conv, 1.0), (~conv, 0.3)]:
                        m = sel & cv
                        if m.any():
                            bx.semilogy(k[m], np.abs(d[m]), ls="", marker="o", ms=2.5 if filled else 3.5,
                                        color=c if filled else "none", mec=c, mew=0.8, alpha=alpha,
                                        label=label if (filled and alpha == 1.0) else None)
        for r, (key, rowlab) in enumerate(ROWS):
            ax, bx = axs[r]
            ax.set_title("(%s) PCG convergence, %s" % ("ac"[r], rowlab), fontsize=10); ax.grid(True, which="both", alpha=0.25)
            ax.set_xlabel("PCG iteration", fontsize=9); ax.set_ylabel(r"$\|b - Hx_j\| / \|b\|$", fontsize=9); ax.set_xlim(0, 300)
            bx.set_title("(%s) preconditioned spectrum, %s" % ("bd"[r], rowlab), fontsize=10); bx.grid(True, which="both", alpha=0.25)
            bx.set_xlabel(r"index (sorted by $|\mu_k - 1|$)", fontsize=9); bx.set_ylabel(r"$|\mu_k - 1|$", fontsize=9)
        axs[0, 0].legend(fontsize=7.5, loc="lower left")
        h = [Line2D([], [], marker="o", ls="", color="gray", ms=3, label=r"$\mu_k > 1$"),
             Line2D([], [], marker="o", ls="", mfc="none", mec="gray", ms=4, label=r"$\mu_k < 1$"),
             Line2D([], [], marker="o", ls="", color="gray", ms=3, alpha=0.3, label="bound > |mu-1|/10"),
             Line2D([], [], marker="x", ls="", color="gray", ms=4, label="true residual")][:3 if a.no_true_res else 4]
        axs[0, 1].legend(handles=h, fontsize=7.5, loc="upper right")
        if a.note:
            fig.suptitle(a.note, color="red", fontsize=10)
        fig.tight_layout()
        fig.savefig(a.out, dpi=150); fig.savefig(os.path.splitext(a.out)[0] + ".png", dpi=110)
        print("wrote", a.out)
    if a.kappa:
        alphas, rows = [], {}
        for spec in a.kappa:
            row, label, alpha, ldir = spec.split(":")
            alphas.append(float(alpha))
            al, be = spectra.read_T(ldir, a.k)
            theta, bound, _ = spectra.ritz(al, be)
            imin, imax = np.argmin(theta), np.argmax(theta)
            neg = theta[imin] <= 0
            kap = (np.max(np.abs(theta)) / np.min(np.abs(theta))) if neg else theta[imax] / theta[imin]
            conv = bound < a.eps / 10
            n_dev = int(np.sum((np.abs(theta - 1) > a.eps) & conv))
            rows.setdefault((row, label), {})[float(alpha)] = dict(kappa=kap, neg=neg, bmax=bound[imax], bmin=bound[imin],
                                                                    n_dev=n_dev, qce=qce_of(ldir), k=len(al))
        alphas = sorted(set(alphas))
        out = [r"\begin{tabular}{ll|" + "c" * len(alphas) + "}"]
        out.append(r"Hessian & preconditioner & " + " & ".join(r"$\alpha = %g$" % x for x in alphas) + r" \\ \hline")
        for (rkey, rlab) in ROWS:
            for (row, label), cells in rows.items():
                if row != rkey: continue
                vals = []
                for x in alphas:
                    cll = cells.get(x)
                    vals.append("---" if cll is None else ("%.3g%s" % (cll["kappa"], r"$^\dagger$" if cll["neg"] else "")))
                out.append("%s & %s & %s \\\\" % (rlab if label == list(dict.fromkeys(l for (rr, l) in rows if rr == rkey))[0] else "", label, " & ".join(vals)))
            regs = [(row, label) for (row, label) in rows if row == rkey and label == "REG"]
            if regs:
                cells = rows[regs[0]]
                out.append(r"& REG: \#$|\mu - 1| > %g$ & %s \\" % (a.eps, " & ".join("---" if cells.get(x) is None else "%d" % cells[x]["n_dev"] for x in alphas)))
            qrow = []
            for x in alphas:
                q = [cells[x]["qce"] for (row, label), cells in rows.items() if row == rkey and x in cells and cells[x]["qce"] is not None]
                qrow.append("---" if not q else "/".join("%.2f" % v for v in q))
            out.append(r"& builds' qcE & %s \\" % " & ".join(qrow))
            out.append(r"\hline")
        out.append(r"\end{tabular}")
        if a.table:
            open(a.table, "w").write("\n".join(out) + "\n"); print("wrote", a.table)
        else:
            print("\n".join(out))


if __name__ == "__main__":
    main()
