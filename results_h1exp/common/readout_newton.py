#!/usr/bin/env python
"""Read-out of h1exp Newton runs (wave B and after): one line per run, one line per pencil build, and
the anomalies, from run.log (+ manifest.md, job.slurm, mem_node0.txt when present).

  readout_newton.py B1_sweep/g*/ B3_coords/albmap*/ B2_memcheck_albmap40/g*/      # tables to stdout
  readout_newton.py --md readout_B.md B1_sweep/g*/                                 # also written as markdown

Per run: gamma, mesh, nodes x ranks, tag, status (converged / ITERATION CAP / STOPPED / WALLTIME / RUNNING / FAILED), Newton its,
CG its, Stokes Krylov total, builds, GN -> full switch iteration, final cost / misfit / reg / rel_g,
wall (h), CG breakdowns (DIVERGED_*), backtracked line searches, state solves that hit the nonlinear
iteration cap (and how many of those the line search accepted), peak node memory.
Per build: iteration, stage, rungs and final k (= hd - 5), qcE, fit / fallback / failed rows, nnz,
window nodes per row, fit wall max/mean, probe wall, a-priori flagged rows and sigbar, GLR final ell /
kept / status / steps / flips, F and dense times.
Log fields (docs/pencil/*.tex): hd = Hessian applications = probes + 5 held-out; t=a/b/c = probes/fit/rest.
"""
import argparse, glob, os, re, sys


def grab(pat, text, conv=str, default=None, flags=0):
    m = re.search(pat, text, flags)
    return conv(m.group(1)) if m else default


def run_dir_info(d):
    nd = os.path.normpath(d)
    info = {"dir": nd, "name": "/".join(nd.split(os.sep)[-2:])}
    log = os.path.join(d, "run.log")
    if not os.path.exists(log):
        info["status"] = "NO LOG"; return info
    L = open(log, errors="replace").read()
    lines = L.splitlines()
    info["gamma"] = grab(r"reg-alpha=([0-9.e+-]+)", L, float)
    info["mesh"] = grab(r"--connfile \S*?ymir_(albmap_\d+[^ .]*)", L) or grab(r"--connfile \S*/([^/ ]+)\.p8c", L) or "albmap_75 (ini)"
    js = os.path.join(d, "job.slurm")
    if os.path.exists(js):
        J = open(js).read()
        info["nodes"] = grab(r"SBATCH -N (\d+)", J, int); info["ranks"] = grab(r"SBATCH -n (\d+)", J, int)
    else:
        info["ranks"] = grab(r"mpirun -n (\d+)", L, int)
    mf = os.path.join(d, "manifest.md")
    if os.path.exists(mf):
        M = open(mf).read()
        info["tag"] = grab(r"\| ymir-uqice \| (\S+)[^|]*\| (\S+) \|", M) and re.search(r"\| ymir-uqice \| (\S+)[^|]*\| (\S+) \|", M).group(2)
        # the checkouts the binary is built from; not lgpsf-antarctica, whose clone always holds run outputs
        info["dirty"] = [r for r in ("ymir-uqice", "lgpsf", "lgpsf-hessian", "ellipsoid_tree")
                         if re.search(r"\| %s \| \S+ \+DIRTY" % re.escape(r), M)]
    sl = sorted(glob.glob(os.path.join(d, "slurm_*.out")))
    info["job"] = re.search(r"slurm_(\d+)\.out", sl[-1]).group(1) if sl else None
    # a-priori + per-build records
    builds = {}
    cur_iter = None
    strat_switch = None
    breakdowns = []
    for l in lines:
        m = re.search(r"Optimization iter (\d+),", l)
        if m: cur_iter = int(m.group(1)); continue
        m = re.search(r"\[PHASE\] iter (\d+): strategy stage-(\d) ladder build", l)
        if m: builds.setdefault(int(m.group(1)), {})["stage"] = int(m.group(2)); continue
        m = re.search(r"\[APRIORI-SURR\] kernel=1 .* flagged=(\d+)", l)
        if m: builds.setdefault(cur_iter if cur_iter is not None else 0, {})["flagged"] = int(m.group(1)); continue
        m = re.search(r"\[APRIORI-SURR\] sigma: .* sigbar median ([0-9.]+) km", l)
        if m: builds.setdefault(cur_iter if cur_iter is not None else 0, {})["sigbar"] = float(m.group(1)); continue
        m = re.search(r"\[PENCIL-FIT\] iter (\d+): fit wall per rank max=([0-9.]+) mean=([0-9.]+)", l)
        if m: builds.setdefault(int(m.group(1)), {}).update(fit_max=float(m.group(2)), fit_mean=float(m.group(3))); continue
        m = re.search(r"\[PENCIL-FIT\] iter (\d+): window nodes per rank .* (\d+) per row", l)
        if m: builds.setdefault(int(m.group(1)), {})["win"] = int(m.group(2)); continue
        m = re.search(r"\[PENCIL-FIT\] iter (\d+): fit points per rank .*\((\d+)% of the window nodes\)", l)
        if m: builds.setdefault(int(m.group(1)), {})["fitpts_pct"] = int(m.group(2)); continue
        m = re.search(r"\[LGH-LADDER\] rung (\d+): k=(\d+) qcE=([0-9.]+)", l)
        if m:
            b = builds.setdefault(cur_iter if cur_iter is not None else 0, {})
            b.setdefault("rungs", []).append((int(m.group(2)), float(m.group(3)))); continue
        m = re.search(r"\[PENCIL-GLRD-ADAPT\] iter (\d+): final ell (\d+) kept (\d+) status (\S+) steps (\d+) .* t_F ([0-9.]+)s t_dense ([0-9.]+)s", l)
        if m: builds.setdefault(int(m.group(1)), {}).update(ell=int(m.group(2)), kept=int(m.group(3)), glr=m.group(4), steps=int(m.group(5)), tF=float(m.group(6)), tdense=float(m.group(7))); continue
        m = re.search(r"\[PENCIL\] iter (\d+): rc=(\d+) qcE=([0-9.]+) .* nnz=(\d+) fit=(\d+) fallback=(\d+) flips=(\d+) .* hd=(\d+) .* t=([0-9.]+)/([0-9.]+)/([0-9.]+)s", l)
        if m:
            b = builds.setdefault(int(m.group(1)), {})
            b.update(rc=int(m.group(2)), qcE=float(m.group(3)), nnz=int(m.group(4)), fit=int(m.group(5)), fb=int(m.group(6)),
                     flips=int(m.group(7)), hd=int(m.group(8)), t_probes=float(m.group(9)), t_fit=float(m.group(10))); continue
        m = re.search(r"\[STRAT\] iter (\d+): .*-> stage 3", l)
        if m and strat_switch is None: strat_switch = int(m.group(1)); continue
        m = re.search(r"\[KSP\] opt solve: reason (DIVERGED\S*) .* its (\d+)", l)
        if m: breakdowns.append((cur_iter, m.group(1), int(m.group(2)))); continue
    info["builds"] = builds; info["switch"] = strat_switch; info["breakdowns"] = breakdowns
    # the nonlinear Stokes state solves: which hit the iteration cap, and which of those the line search
    # ACCEPTED (the cost and the gradient of that iterate then come from an unconverged state)
    st, cur = [], None
    for l in lines:
        if "Into ismip_solve_state" in l:
            cur = dict(res=None, res0=None, cap=False, acc=None); st.append(cur); continue
        if cur is None: continue
        m = re.search(r"\] iter \d+, res = ([0-9.e+-]+), res0 = ([0-9.e+-]+)", l)
        if m: cur["res"] = float(m.group(1)); cur["res0"] = float(m.group(2)); continue
        if "Nonlinear maximum iterations reached" in l: cur["cap"] = True; continue
        m = re.search(r"line search: alpha [0-9.e+-]+ old cost ([0-9.e+-]+) new cost ([0-9.e+-]+)", l)
        if m and cur["acc"] is None: cur["acc"] = float(m.group(2)) < float(m.group(1))
    acc = [x for x in st if x["acc"]]
    info["state"] = dict(n=len(st), cap=sum(x["cap"] for x in st), cap_acc=sum(x["cap"] for x in acc),
                         worst=max([x["res"] / x["res0"] for x in acc if x["cap"] and x["res0"]] or [None], key=lambda v: v or 0),
                         last_cap=bool(acc and acc[-1]["cap"]))
    # the Newton table
    rows = []
    for l in lines:
        m = re.match(r"\[ymir\]\s+(\d+) \|\s+([0-9.E+-]+)\s+(\d+)\s+[0-9.E+-]+\s+(\d+) \|\s+(\d+)\s+[0-9.E+-]+\s+(\d+)\s+(\d+) \|\s+[0-9.E+-]+\s+(\d+) \|\s+([0-9.E+-]+)\s+([0-9.E+-]+)\s+([0-9.E+-]+)\s+([0-9.E+-]+) \|", l)
        if m:
            rows.append(dict(it=int(m.group(1)), cg=int(m.group(3)), ls=int(m.group(5)), cost=float(m.group(9)), misfit=float(m.group(10)),
                             reg=float(m.group(11)), relg=float(m.group(12))))
    info["rows"] = rows
    tot = None
    for l in lines:
        m = re.match(r"\[ymir\]\s+\|\s+(\d+)\s+(\d+)\s+(\d+)\s*$", l)
        if m: tot = (int(m.group(1)), int(m.group(2)), int(m.group(3)))
    info["totals"] = tot      # the table's totals row: (#pc = state-solve iterations, #kry, #cg)
    done = "Done optimizing" in L
    # converged = the solver's own test, |g| <= optim-rtol * |g_0|.  ("Nonlinear problem converged" is the
    # STATE solve's line, and a run that stops at the Newton iteration cap also prints "Done optimizing":
    # until 2026-10-05 this read-out called such a run converged.)
    gn = [float(x) for x in re.findall(r"Gradient norm: ([\d.e+-]+)", L)]
    rt = re.findall(r"--optim-rtol (\S+)", L)
    g0 = re.findall(r"--forcing-g0 (\S+)", L)       # a continuation segment: the cold start's reference
    ref = float(g0[-1]) if g0 and float(g0[-1]) > 0 else (gn[0] if gn else 0.0)
    info["rel_g"] = gn[-1] / ref if len(gn) > 1 and ref > 0 else None
    conv = info["rel_g"] is not None and info["rel_g"] < float(rt[-1] if rt else 1e-5)
    # a run killed at the walltime leaves no trace in run.log: SLURM says so in its own files
    walltime = any("DUE TO TIME LIMIT" in open(f, errors="replace").read() for f in glob.glob(os.path.join(d, "slurm_*")))
    mx = re.findall(r"--optim-maxiter (\d+)", L)
    capped = bool(mx) and len(gn) - 1 >= int(mx[-1])
    info["status"] = "converged" if (done and conv) else (("ITERATION CAP" if capped else "STOPPED") if done else ("WALLTIME" if walltime else ("FAILED" if re.search(r"Abort|Terminated|BAD TERMINATION|CANCELLED|DUE TO TIME LIMIT", L) else "RUNNING")))
    info["wall_s"] = grab(r"\[TIME\] optimization done: t=([0-9.]+) s", L, float) or grab(r"\[TIME\] .*: t=([0-9.]+) s(?!.*\[TIME\])", L, float)
    tl = re.findall(r"\[TIME\] .*: t=([0-9.]+) s", L)
    if tl: info["wall_s"] = float(tl[-1])
    mem = os.path.join(d, "mem_node0.txt")
    if os.path.exists(mem):
        # lines are "<unix time> <used MB>" on the HEAD node (newton_run.sh / oneshot.sh); until 2026-10-05
        # this looked for "used <n>", matched nothing, and would have printed MB as GB
        vals = [float(l.split()[1]) for l in open(mem) if len(l.split()) == 2]
        info["mem_gb"] = max(vals) / 1024.0 if vals else None
    pm = re.findall(r"Maximum \(over computational time\) process memory:\s+total ([0-9.e+]+)", L)
    if pm: info["petsc_mem_gb"] = float(pm[-1]) / 1e9 / (info.get("nodes") or 1)   # per node
    return info


def fmt(v, f="%s"):
    return "" if v is None else (f % v)


def tables(infos):
    out = []
    out.append("| run | gamma | mesh | N x ranks | tag | status | Newton | CG | Krylov | builds | GN->full | final misfit | reg | rel g | wall h | breakdowns | backtracks | state cap (accepted) | peak GB/node |")
    out.append("|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|")
    for i in infos:
        rows = i.get("rows", []); last = rows[-1] if rows else None
        sv = i.get("state") or {}
        bt = sum(1 for r in rows if r["ls"] > 1)
        out.append("| %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s |" % (
            i["name"], fmt(i.get("gamma"), "%.3g"), i.get("mesh") or "", "%sx%s" % (i.get("nodes", "?"), i.get("ranks", "?")),
            (i.get("tag") or "") + ("+DIRTY" if i.get("dirty") else ""), i.get("status"),
            last["it"] if last else "", i["totals"][2] if i.get("totals") else (sum(r["cg"] for r in rows) if rows else ""),
            i["totals"][1] if i.get("totals") else "", len(i.get("builds", {})), fmt(i.get("switch")),
            fmt(last["misfit"] if last else None, "%.6e"), fmt(last["reg"] if last else None, "%.4e"), fmt(i.get("rel_g"), "%.1e"),
            fmt(i.get("wall_s") / 3600 if i.get("wall_s") else None, "%.1f"), len(i.get("breakdowns", [])), bt,
            ("%d of %d (%d)" % (sv["cap"], sv["n"], sv["cap_acc"])) if sv.get("n") else "",
            " / ".join(v for v in (fmt(i.get("mem_gb"), "%.0f head"), fmt(i.get("petsc_mem_gb"), "%.0f PETSc mean")) if v)))
    out.append("")
    out.append("| run | build it | stage | rungs (k: qcE) | final k | hd | qcE | fit / fallback rows | fallback % | nnz | win/row | fit s max/mean | probes s | flagged | sigbar km | GLR ell / kept / status / steps | flips | t_F / t_dense s |")
    out.append("|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|")
    for i in infos:
        for it, b in sorted(i.get("builds", {}).items()):
            rungs = " ".join("%d:%.3f" % r for r in b.get("rungs", []))
            n = (b.get("fit", 0) + b.get("fb", 0)) or None
            out.append("| %s | %d | %s | %s | %s | %s | %s | %s / %s | %s | %s | %s | %s / %s | %s | %s | %s | %s / %s / %s / %s | %s | %s / %s |" % (
                i["name"], it, fmt(b.get("stage")), rungs, fmt(b["hd"] - 5 if "hd" in b else None), fmt(b.get("hd")), fmt(b.get("qcE"), "%.4f"),
                fmt(b.get("fit")), fmt(b.get("fb")), fmt(100.0 * b["fb"] / n if n and "fb" in b else None, "%.1f"), fmt(b.get("nnz")), fmt(b.get("win")),
                fmt(b.get("fit_max"), "%.0f"), fmt(b.get("fit_mean"), "%.0f"), fmt(b.get("t_probes"), "%.0f"), fmt(b.get("flagged")), fmt(b.get("sigbar"), "%.2f"),
                fmt(b.get("ell")), fmt(b.get("kept")), fmt(b.get("glr")), fmt(b.get("steps")), fmt(b.get("flips")), fmt(b.get("tF"), "%.0f"), fmt(b.get("tdense"), "%.0f")))
    out.append("")
    anomalies = []
    for i in infos:
        if i.get("status") not in ("converged",):
            anomalies.append("%s: status %s" % (i["name"], i.get("status")))
        sv = i.get("state") or {}
        if sv.get("cap_acc"):
            anomalies.append("%s: %d accepted iterates rest on a state solve that hit the nonlinear iteration cap (worst relative residual %.1e, want 1e-10)%s"
                             % (i["name"], sv["cap_acc"], sv["worst"] or float("nan"), "; THE LAST ACCEPTED ITERATE IS ONE OF THEM" if sv["last_cap"] else ""))
        for it, why, its in i.get("breakdowns", []):
            anomalies.append("%s: CG %s at Newton iteration %s after %d its" % (i["name"], why, it, its))
        for it, b in sorted(i.get("builds", {}).items()):
            if b.get("glr") and b["glr"] != "TOLERANCE":
                anomalies.append("%s: build %d GLR %s (ell %s, kept %s)" % (i["name"], it, b["glr"], b.get("ell"), b.get("kept")))
            if b.get("qcE") is not None and b["qcE"] > 0.25:
                anomalies.append("%s: build %d ended above the qcE target (%.3f at k=%s)" % (i["name"], it, b["qcE"], b.get("hd", 0) - 5))
            if b.get("flips"):
                anomalies.append("%s: build %d flipped %d negative eigenvalues" % (i["name"], it, b["flips"]))
        if i.get("dirty"):
            anomalies.append("%s: the manifest marks %s +DIRTY (manifests before 2026-10-05 do not say whether a tracked file changed or the checkout only holds untracked files)"
                             % (i["name"], ", ".join(i["dirty"])))
    out.append("Anomalies:" + ("" if anomalies else " none"))
    out.extend("- " + a for a in anomalies)
    return "\n".join(out)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("dirs", nargs="+"); ap.add_argument("--md", default=None)
    a = ap.parse_args()
    infos = [run_dir_info(d) for d in a.dirs]
    infos.sort(key=lambda i: (i["name"].split("/")[0], i.get("mesh") or "", -(i.get("gamma") or 0)))
    text = tables(infos)
    print(text)
    if a.md:
        open(a.md, "w").write("# read-out\n\n" + text + "\n")


if __name__ == "__main__":
    main()
