#!/usr/bin/env python
"""Prototype of the Newton convergence table from ant_map_solve logs, one column group per
method (LGPSF-GN-FN, REG-GN-FN; two groups since 2026-09-20, when SFN left the paper).

Usage: make_table.py --group LABEL=LOG [--group LABEL=LOG ...] [--out newton_table_body.tex]

Row convention (as in the earlier paper): row k gives the state at the start of Newton
iteration k -- ||g_k|| and J_k -- and the work spent in iteration k: wall [s] the wall time of
the iteration, written a (b) like #Stokes (2026-11-19, Nick): b = its preconditioner build
([TIME] ... pencil build dt), a = the rest; a + b runs from the iteration's [TIME] start stamp
to the end stamp of its line search + gradient (= the next iteration's start); row 0 starts at
"optimization start", so it carries the initial state and adjoint solves, as #Stokes does; the
setup before it (mesh, fields: ~1 min) is in no row; #CG the CG
iterations of the Newton solve (markers: * inner cap hit, dagger = negative-curvature exit, ddagger = solve
stopped by the CG-budget trigger, section sign = the line search stalled at the objective's
accuracy floor: the printed cost did not change and ||g|| fell by less than 10%),
#Stokes linearized Stokes solves written as a (b) with a = solves in the
ordinary course of the iteration -- the incremental state and adjoint solves of the CG's
Hessian applies, every Newton step of the line-search forward solves (each step is one
linearized Stokes solve), the gradient's adjoint -- and (b) = the solves of a preconditioner
build in that iteration: two per probe apply, the incremental state and adjoint (until
2026-11-02 the table showed one per apply and booked the adjoint half under a).  Row 0's
solves include the initial state and adjoint solves that produce g_0.  The final row is
the converged state with no work; for a run cut off by its wall, the state at the start of the
iteration that was cut, its work marked (cut).  A dashed rule across a group's columns marks its switch to the full
Hessian, above its first full-Hessian row (the wrapper needs \\usepackage{arydshln}; bold until 2026-11-02).

The model-error instrument's 4 solves per iteration are EXCLUDED (the production runs will
not carry it).  Krylov totals come from tools/diag_tables.py's per-category accounting
(applies, probes, gradient adjoints, nonlinear forward solves), instrument excluded.
"""
import argparse, os, re, sys
import os, sys
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools")); sys.path.insert(0, ROOT)
import diag_tables as dt


def load(path):
    d = dt.parse_any(path, exclude_instrument=True)   # a single log, or 'seg1.log+seg2.log+...' (R3)
    conf, it_rows, b_rows, totals = dt.build_tables(d, "")
    starts = d["lin_at_iter"]
    rows = []
    for r in it_rows:
        i = r["it"]
        nxt = starts.get(i + 1, d["lin_total"])
        probes = d["probe_solves"].get(i, 0)      # both linearized solves of every probe apply (2026-11-02)
        a = nxt - starts[i] - probes
        if i == 0:
            a += starts[0]          # the initial state + adjoint solves that produce g_0
        c = d["costs"][i]
        # wall time of the iteration (segment-shifted stamps from diag_tables), split as #Stokes: wb = the build, wa = the rest
        tm = d["time"].get(i, {})
        t0 = d.get("t_optstart") if i == 0 and d.get("t_optstart") is not None else tm.get("start", (None, None))[1]
        t1 = tm.get("line search + gradient", (None, None))[1]
        wb = tm.get("pencil build", (None, None))[0] or 0.0
        wa = (t1 - t0 - wb) if (t0 is not None and t1 is not None) else None
        rows.append(dict(it=i, stage="FN" if r["stage"] == 3 else "GN", ncg=r["ncg"],
                         capped=(r["reason"] == "DIVERGED_ITS"), indef=(r["reason"] == "DIVERGED_INDEFINITE_MAT"),
                         budget=(r["reason"] == "CONVERGED_ITS"), stall=False, a=a, b=probes, wa=wa, wb=wb,
                         grad=d["grads"][i], cost=c[0] if c else None))
    n = len(rows)
    # stall marker: the step of iteration k changed neither the printed cost nor (by more
    # than 10%) the gradient -- the line search is deciding at the objective's accuracy floor
    for k in range(n):
        c0, c1 = d["costs"][k], (d["costs"][k + 1] if k + 1 < len(d["costs"]) else None)
        g0, g1 = d["grads"][k], (d["grads"][k + 1] if k + 1 < len(d["grads"]) else None)
        if c0 and c1 and g0 and g1 and ("%.7g" % c0[0]) == ("%.7g" % c1[0]) and g1 >= 0.9 * g0:
            rows[k]["stall"] = True
    # the final state, if the run finished (the last gradient/cost printed follow the last step)
    final = None
    if len(d["grads"]) > n and d["foot"] is not None:
        final = dict(grad=d["grads"][n], cost=d["costs"][n][0], cut=False)
    elif len(d["grads"]) > n and n < len(d["costs"]) and d["costs"][n]:
        # an unfinished run (2026-10-29: R3 hit its 48 h wall inside iteration 35): the state at the start of the
        # iteration that was cut off is known, its work is not -- show the state, mark the work as cut
        final = dict(grad=d["grads"][n], cost=d["costs"][n][0], cut=True)
    # Krylov iterations from the per-solve lines, every category except the model-error
    # instrument (the production runs do not carry it): tools/diag_tables.py (I1)
    kry = sum(v for k, v in d["krylov"].items() if k != "instrument")
    wall = d["done"] if d["done"] else d["t_last"]
    # the job's requested wall (job.slurm beside a single log), for an unfinished run's label
    budget_h = None
    js = os.path.join(os.path.dirname(path), "job.slurm") if "+" not in path else None
    if js and os.path.exists(js):
        m = re.search(r"#SBATCH -t (\d+):(\d+):(\d+)", open(js).read())
        if m: budget_h = int(m.group(1)) + int(m.group(2)) / 60.0
    tot = dict(ncg=sum(r["ncg"] for r in rows), stokes=sum(r["a"] + r["b"] for r in rows),
               probes=sum(r["b"] for r in rows), kry=kry, wall_h=wall / 3600.0,
               n=n, converged=dt.met_rtol(d), budget_h=budget_h)
    return rows, final, tot

def sci(x):
    if x is None: return "---"
    m, e = ("%.1e" % x).split("e")
    return "%s\\text{e}%s%d" % (m, "+" if int(e) >= 0 else "$-$", abs(int(e)))

def cost(x):
    return "---" if x is None else "%.2f" % x if x < 1e4 else "%.0f" % x

NCOL = 5   # columns per group: wall [s], #CG, #Stokes, ||g||, J

def secs(x):
    return "---" if x is None else "{:,.0f}".format(x)

def cell(r, bold):
    if r is None:
        return "--- & --- & --- & --- & ---"
    mark = "$^*$" if r["capped"] else "$^\\dagger$" if r["indef"] else "$^\\ddagger$" if r["budget"] else ""
    if r["stall"]:
        mark += "$^\\S$"
    ncg = "%d%s" % (r["ncg"], mark)
    st = "%d (%d)" % (r["a"], r["b"]) if r["b"] else "%d" % r["a"]
    wl = "%s (%s)" % (secs(r["wa"]), secs(r["wb"])) if r["wb"] else secs(r["wa"])
    s = "%s & %s & %s & %s & %s" % (wl, ncg, st, sci(r["grad"]), cost(r["cost"]))
    return " & ".join(r"\textbf{%s}" % x for x in s.split(" & ")) if bold else s

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--group", action="append", required=True, help="LABEL=LOG")
    ap.add_argument("--out", default="newton_table_body.tex")
    a = ap.parse_args()
    groups = []
    for g in a.group:
        label, path = g.split("=", 1)
        rows, final, tot = load(path)
        groups.append((label, rows, final, tot))
    n = max(len(r) + 1 for _, r, _, _ in groups)
    out = []
    out.append(r"\begin{tabular}{c|" + "|".join([" r r r c r "] * len(groups)) + "}")
    out.append(" & " + " & ".join(r"\multicolumn{%d}{c%s}{%s}" % (NCOL, "|" if i < len(groups) - 1 else "", lab)
                                  for i, (lab, _, _, _) in enumerate(groups)) + r" \\")
    out.append(r"\hline")
    out.append("Iter & " + " & ".join([r"wall [s] & \#CG & \#Stokes & $\|\mathbf{g}\|$ & $\Jitalic$"] * len(groups)) + r" \\")
    out.append(r"\hline")
    for k in range(n):
        cells = []
        for gi, (_, rows, final, _) in enumerate(groups):
            if k < len(rows):
                r = rows[k]
                if r["stage"] == "FN" and k > 0 and rows[k - 1]["stage"] != "FN":
                    # the GN -> full-Hessian switch (2026-11-02, Nick: a dashed rule, not bold): above the group's first
                    # full-Hessian row, across its columns (arydshln's \cdashline)
                    out.append(r"\cdashline{%d-%d}" % (2 + NCOL * gi, 1 + NCOL * (gi + 1)))
                cells.append(cell(r, False))
            elif k == len(rows) and final is not None:
                work = r"\multicolumn{3}{c}{(cut)}" if final["cut"] else " &  & "
                cells.append("%s & %s & %s" % (work, sci(final["grad"]), cost(final["cost"])))
            else:
                cells.append(cell(None, False))
        strut = r"\rule{0pt}{2.6ex}" if out[-1].startswith(r"\cdashline") else ""   # room under the dashed rule
        out.append("%s%d & %s \\\\" % (strut, k, " & ".join(cells)))
    out.append(r"\hline")
    # the wall column's total is the Wall row below (whole run, setup included), so it stays blank here
    out.append("Total & " + " & ".join((" & %d & %d (%d) & &" % (t["ncg"], t["stokes"], t["probes"]) if t["probes"] else " & %d & %d & &" % (t["ncg"], t["stokes"])) for _, _, _, t in groups) + r" \\")
    out.append("Krylov & " + " & ".join(r"\multicolumn{%d}{c%s}{%s}" % (NCOL, "|" if i < len(groups) - 1 else "", "{:,}".format(t["kry"]))
                                        for i, (_, _, _, t) in enumerate(groups)) + r" \\")
    def wall_label(t):
        if t["converged"]:
            return "%.1f h" % t["wall_h"]
        if t["budget_h"]:
            return r"\shortstack{%.0f h budget, unconverged\\(%.1f h to the last iterate)}" % (t["budget_h"], t["wall_h"])
        return "%.1f h (budget)" % t["wall_h"]
    out.append("Wall & " + " & ".join(r"\multicolumn{%d}{c%s}{%s}" % (NCOL,"|" if i < len(groups) - 1 else "", wall_label(t))
                                      for i, (_, _, _, t) in enumerate(groups)) + r" \\")
    out.append(r"\end{tabular}")
    open(a.out, "w").write("\n".join(out) + "\n")
    for lab, _, _, t in groups:
        print("%-14s %2d its, %4d CG, %5d Stokes (%d of them in builds), %9d Krylov, %6.2f h" % (lab, t["n"], t["ncg"], t["stokes"], t["probes"], t["kry"], t["wall_h"]))

if __name__ == "__main__":
    main()
