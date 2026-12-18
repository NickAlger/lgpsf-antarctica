#!/usr/bin/env python
"""The paper's probe-count table (2026-11-02, Nick): how a build's quality varies with the probes drawn and from run to run at
the same probes.  Rows: the probe count N.  Column groups: qc_E, then nnz; inside each group the runs side by side in a fixed
order -- A1, A2 (the same probe seed, two runs: the nondeterminism) and B (another seed) -- so a comparison reads along one
line.  All three are scored on the same 50 held-out probes.  Extra digits so A1 vs A2 shows.  The held-out SCORING check (one
fit, two disjoint held-out sets of 100) goes to the caption: printed here as the largest |difference| in qc_E.

  make_paper_table.py --a1 FR_A --a2 FR_B --b FR_C --held R4C --held2 R4C_REP [--out probe_sweep_paper_body.tex]
"""
import argparse, os, re


def sweep(d):
    rows = {}
    for l in open(os.path.join(d, "run.log"), errors="replace"):
        m = re.search(r"\[PENCIL-SWEEP\] k=(\d+) \(\+(\d+) held out\): qcE=([0-9.]+) qcM=[0-9.]+ nnz=(\d+) fit=(\d+) fallback=(\d+)", l)
        if m:
            rows[int(m.group(1))] = dict(ho=int(m.group(2)), qcE=float(m.group(3)), nnz=int(m.group(4)))
    return rows


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    for k in ("a1", "a2", "b", "held", "held2"):
        ap.add_argument("--" + k, required=True)
    ap.add_argument("--out", default="probe_sweep_paper_body.tex")
    a = ap.parse_args()
    R = [sweep(a.a1), sweep(a.a2), sweep(a.b)]
    ks = sorted(set(R[0]) & set(R[1]) & set(R[2]))
    ho = {r[k]["ho"] for r in R for k in ks}
    assert len(ho) == 1, "the three runs must share the held-out set size: %s" % ho
    L = [r"\begin{tabular}{r|lll|rrr}",
         r" & \multicolumn{3}{c|}{qcE} & \multicolumn{3}{c}{nnz [$10^6$]} \\",
         r"$\nprobe$ & A$_1$ & A$_2$ & B & A$_1$ & A$_2$ & B \\ \hline"]
    for k in ks:
        L.append("%d & %s & %s \\\\" % (k, " & ".join("%.6f" % r[k]["qcE"] for r in R), " & ".join("%.3f" % (r[k]["nnz"] / 1e6) for r in R)))
    L.append(r"\end{tabular}")
    open(a.out, "w").write("\n".join(L) + "\n")
    print("\n".join(L))
    h1, h2 = sweep(a.held), sweep(a.held2)
    dq = {k: abs(h1[k]["qcE"] - h2[k]["qcE"]) for k in sorted(set(h1) & set(h2))}
    print("held-out scoring check (one fit, two disjoint sets of %d): |d qcE| " % h1[min(h1)]["ho"]
          + ", ".join("N=%d %.4f" % (k, v) for k, v in dq.items()) + "; max %.4f" % max(dq.values()))
    print("A1 vs A2: |d qcE| max %.1e; |d nnz| / nnz max %.1e" % (max(abs(R[0][k]["qcE"] - R[1][k]["qcE"]) for k in ks),
                                                               max(abs(R[0][k]["nnz"] - R[1][k]["nnz"]) / R[0][k]["nnz"] for k in ks)))
    print("wrote", a.out)


if __name__ == "__main__":
    main()
