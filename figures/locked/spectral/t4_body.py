#!/usr/bin/env python
"""T4's Gauss-Newton table body for the collaborator document (2026-11-01): kappa_0 / kappa_1 per preconditioner and gamma
from fig_spectral's t4.csv, plus each LGPSF build's held-out qcE (the [PENCIL] iter line of the same Lanczos run).

  t4_body.py --csv build/h1exp/t4.csv [--adopted 1e-2] [--out t4_gn_body.tex]
"""
import argparse, csv, os, re

GAMMAS = ["1e0", "1e-1", "1e-2", "1e-3"]
PRECS = ["reg", "lg10", "lg25", "lg55", "lg100"]


def fmt(x):
    return "%.3g" % x


def build_qc(d, root):
    log = os.path.join(d if os.path.isabs(d) else os.path.join(root, d), "run.log")   # csv dirs are relative to R6_spectra
    if not os.path.exists(log):
        return None
    for l in open(log, errors="replace"):
        m = re.search(r"\[PENCIL\] iter \d+: rc=0 qcE=([\d.]+)", l)
        if m:
            return float(m.group(1))
    return None


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--root", default=os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "results_h1exp", "R6_spectra"),
                    help="the R6_spectra directory the csv's run dirs are relative to")
    ap.add_argument("--csv", required=True); ap.add_argument("--adopted", default="1e-2"); ap.add_argument("--out", default="t4_gn_body.tex")
    a = ap.parse_args()
    T = {}
    for r in csv.DictReader(open(a.csv)):
        if r["hessian"] == "gn":
            T[(r["prec"], r["gamma"])] = r
    # the adopted weight in bold (2026-11-02, Nick: the old ^circ read as a zero, "10^{-20}")
    head = " & ".join((r"$\boldsymbol{\gamma = 10^{%s}}$" if g == a.adopted else r"$\gamma = 10^{%s}$") % (g[2:] if g.startswith("1e") else g) for g in GAMMAS)
    # qc_E as a column (2026-11-02): the builds' held-out error does not depend on the weight (the same fit at every gamma;
    # equal to two digits across the columns), so one value per preconditioner, the adopted weight's; the table fits 390 pt
    def qc_of(p):
        v = [build_qc(T[(p, g)]["dir"], a.root) for g in GAMMAS if (p, g) in T]
        v = [x for x in v if x is not None]
        if v and max(v) - min(v) > 0.015:
            print("NOTE: %s's qcE varies across the weights: %s" % (p, v))
        q = build_qc(T[(p, a.adopted)]["dir"], a.root) if (p, a.adopted) in T else None
        return "---" if q is None else "%.2f" % q
    L = [r"\begin{tabular}{lc|rrrr}", r"preconditioner & qcE & " + head + r" \\ \hline"]
    for p in PRECS:
        cells = []
        for g in GAMMAS:
            r = T.get((p, g))
            if r is None:
                cells.append("n/a"); continue
            c = fmt(float(r["kappa0"]))   # kappa_0 only (2026-11-02); kappa_1 in R6_spectra/t4_kappa.csv
            if [f for f in r["flags"].split("; ") if f and "second mode" not in f and "constant mode" not in f]:   # kappa_1's flags
                c += r"$^\ast$"
            cells.append(c)
        name = r"REG ($\lambda_{\min} := 1$)" if p == "reg" else "LGPSF" + p[2:]
        L.append("%s & %s & %s \\\\" % (name, "---" if p == "reg" else qc_of(p), " & ".join(cells)))
    L += [r"\hline", r"\end{tabular}"]
    open(a.out, "w").write("\n".join(L) + "\n"); print("\n".join(L))


if __name__ == "__main__":
    main()
