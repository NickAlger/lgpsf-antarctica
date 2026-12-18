#!/usr/bin/env python
"""The run-summary table (2026-11-19, Nick): one row per gamma = 1e-2 inversion -- the three LGPSF probe seeds and
REG -- with its wall time, Newton iterations, total CG iterations and the final relative gradient ||g||/||g_0||.

Usage: make_table.py --group LABEL=LOG [--group LABEL=LOG ...] [--out run_summary_body.tex]

Every number comes from the Newton table's parser (figures/locked/newton_table/make_table.py: load), so the two tables
agree by construction: wall = the run's last [TIME] stamp (setup included), Newton = completed iterations, CG = the sum of
the table's #CG column.  The final ||g|| is the gradient after the last step; for a run cut off by its job wall (REG),
the gradient at the start of the iteration that was cut (its counts cover the completed iterations,
as in the Newton table).
"""
import argparse, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "newton_table"))
import make_table as nt


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--group", action="append", required=True, help="LABEL=LOG")
    ap.add_argument("--out", default="run_summary_body.tex")
    a = ap.parse_args()
    out = [r"\begin{tabular}{@{}l r r r c@{}}", r"\hline",
           r" & wall [h] & Newton & CG & $\|\mathbf{g}\|/\|\mathbf{g}_0\|$ \\", r"\hline"]
    for g in a.group:
        label, path = g.split("=", 1)
        rows, final, tot = nt.load(path)
        if final is None:
            sys.exit("%s: no final gradient in %s" % (label, path))
        cut = final["cut"] or not tot["converged"]
        out.append(r"%s & %.1f & %d & %s & %s \\" % (label, tot["wall_h"], tot["n"], "{:,}".format(tot["ncg"]),
                                                     nt.sci(final["grad"] / rows[0]["grad"])))
        print("%-16s %6.2f h  %3d Newton  %5d CG  %.3e%s" % (label, tot["wall_h"], tot["n"], tot["ncg"],
                                                            final["grad"] / rows[0]["grad"], "  (cut)" if cut else ""))
    out += [r"\hline", r"\end{tabular}"]
    open(a.out, "w").write("\n".join(out) + "\n")


if __name__ == "__main__":
    main()
