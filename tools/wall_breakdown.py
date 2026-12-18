#!/usr/bin/env python3
"""Where the wall time of a Newton run goes, by component, from run.log (2026-10-09, for the albmap_40 MAP run
against the albmap_75 anchor): setup; CG Hessian solves (the applies); objective / gradient / line search;
and, per pencil build, the probes, the row fits, the sparse symmetrization, and the GLR conversion with its
components (from the [PENCIL-GLRD-TIME] rows, the per-step 'max' over ranks, summed over the adaptive steps).

    python wall_breakdown.py <run.log> [<run.log> ...] [--builds]     (--builds: one line per build too)"""
import re, sys
import numpy as np

GROUPS = [("Z-solves (prior) in the sketch", ["zt_solve", "z_solve", "zs_exch", "zs_copy", "zs_local"]),
          ("B matvecs", ["matvec"]), ("orthogonalisation", ["orth_local", "orth_red"]),
          ("T formation", ["t_gemm", "t_red", "t_scatter"]), ("eigensolve", ["eig", "eig_work", "select"]),
          ("balance, omega, scaling, other", ["setup", "omega", "f_scale", "copy", "bal_setup", "bal_exch", "check"])]


def parse(path):
    t = {"setup": 0.0, "iter0_grad": 0.0, "hess": 0.0, "cg_its": 0, "ls": 0.0, "total": 0.0, "n_iter": 0}
    builds = []; cur = None
    glrd = {}            # (iter, step) -> {comp: max}
    pencil = {}          # iter -> the [PENCIL] summary
    adapt = {}           # (iter, step) -> (ell, kept)
    for line in open(path, errors="replace"):
        m = re.search(r"\[TIME\] optimization start: t=([\d.]+)", line)
        if m: t["setup"] = float(m.group(1)); continue
        m = re.search(r"\[TIME\] iter 0 start: t=([\d.]+)", line)
        if m: t["iter0_grad"] = float(m.group(1)) - t["setup"]; continue
        m = re.search(r"\[TIME\] iter (\d+) start", line)
        if m: t["n_iter"] = int(m.group(1)) + 1; continue
        m = re.search(r"\[TIME\] iter (\d+) pencil build: dt=([\d.]+)", line)
        if m: cur = dict(iter=int(m.group(1)), dt=float(m.group(2))); builds.append(cur); continue
        m = re.search(r"\[TIME\] iter \d+ Hessian solve: dt=([\d.]+) s \((\d+) outer", line)
        if m: t["hess"] += float(m.group(1)); t["cg_its"] += int(m.group(2)); continue
        m = re.search(r"\[TIME\] iter \d+ line search \+ gradient: dt=([\d.]+)", line)
        if m: t["ls"] += float(m.group(1)); continue
        m = re.search(r"\[TIME\] optimization done: t=([\d.]+)", line)
        if m: t["total"] = float(m.group(1)); continue
        m = re.search(r"\[PENCIL\] iter (\d+): .*qcE=([\d.]+).*nnz=(\d+).*hd=(\d+).*t=([\d.]+)/([\d.]+)/([\d.]+)s sym=([\d.]+)s", line)
        if m:   # printed inside the build, before its [TIME] stamp: keep it by iteration and merge at the end
            pencil[int(m.group(1))] = dict(qcE=float(m.group(2)), nnz=int(m.group(3)), hd=int(m.group(4)), probes=float(m.group(5)), fit=float(m.group(6)), rest=float(m.group(7)), sym=float(m.group(8)))
            continue
        m = re.search(r"\[PENCIL-GLRD-ADAPT\] iter (\d+) step (\d+): ell (\d+) kept (\d+)", line)
        if m: adapt[(int(m.group(1)), int(m.group(2)))] = (int(m.group(3)), int(m.group(4))); continue
        m = re.search(r"\[PENCIL-GLRD-TIME\] iter (\d+) step (\d+) ell \d+: total max ([\d.]+)", line)
        if m: glrd.setdefault((int(m.group(1)), int(m.group(2))), {})["total"] = float(m.group(3)); continue
        m = re.search(r"\[PENCIL-GLRD-TIME\] iter (\d+) step (\d+) row (\w+) +max +([\d.]+)", line)
        if m: glrd.setdefault((int(m.group(1)), int(m.group(2))), {})[m.group(3)] = float(m.group(4)); continue
    for b in builds:
        b.update(pencil.get(b["iter"], {}))
        steps = sorted(k for k in glrd if k[0] == b["iter"])
        b["glr_total"] = sum(glrd[k].get("total", 0.0) for k in steps)
        b["steps"] = len(steps)
        b["ell"], b["kept"] = adapt.get(steps[-1], (0, 0)) if steps else (0, 0)
        for name, comps in GROUPS:
            b[name] = sum(glrd[k].get(c, 0.0) for k in steps for c in comps)
        b["glr_rest"] = b["dt"] - b.get("probes", 0) - b.get("fit", 0) - b.get("sym", 0) - b.get("rest", 0) - b["glr_total"]
    return t, builds


def report(path, show_builds):
    t, B = parse(path)
    tot = t["total"]
    S = lambda key: sum(b.get(key, 0.0) for b in B)
    rows = [("setup (mesh, fields, first state solve)", t["setup"]), ("first gradient (iteration 0 start)", t["iter0_grad"]),
            ("CG Hessian solves (%d CG iterations)" % t["cg_its"], t["hess"]), ("objective / gradient / line search", t["ls"]),
            ("probes (%d applies at 1e-4)" % sum(b.get("hd", 0) for b in B), S("probes")), ("row fits", S("fit")),
            ("symmetrization", S("sym")), ("GLR conversion, instrumented", S("glr_total"))]
    rows += [("    " + name, S(name)) for name, _ in GROUPS]
    rows += [("GLR / build: not in the instrumented steps", S("glr_rest"))]
    acc = t["setup"] + t["iter0_grad"] + t["hess"] + t["ls"] + sum(b["dt"] for b in B)
    rows += [("unaccounted (between the stamps)", tot - acc)]
    print("%s: %d iterations, %d builds, total %.0f s = %.2f h" % (path, t["n_iter"], len(B), tot, tot / 3600))
    print("%-48s %10s %7s" % ("component", "seconds", "share"))
    for name, v in rows:
        print("%-48s %10.0f %6.1f%%" % (name, v, 100 * v / tot))
    if show_builds:
        print("per build: iter | applies | qcE | nnz | probes | fit | sym | GLR (steps, final ell / kept): Z-solves, B matvecs, orth, T, eig, other | leftover")
        for b in B:
            print("  %3d | %3d | %.3f | %5.0fM | %6.0f | %6.0f | %4.1f | %6.0f (%d, %d / %d): %5.0f %5.0f %5.0f %5.0f %5.0f %5.0f | %5.0f"
                  % (b["iter"], b.get("hd", 0), b.get("qcE", 0), b.get("nnz", 0) / 1e6, b.get("probes", 0), b.get("fit", 0), b.get("sym", 0), b["glr_total"], b["steps"], b["ell"], b["kept"],
                     *[b[n] for n, _ in GROUPS], b["glr_rest"]))
    return t, B


if __name__ == "__main__":
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    for p in args:
        report(p, "--builds" in sys.argv); print()
