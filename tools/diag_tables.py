#!/usr/bin/env python
"""Diagnostic tables from an ant_map_solve log (pencil / strategy runs).

Parses the per-iteration summary table ymir prints at the end, the [TIME]
stamps, the [KSP] outer-solve lines, the [STRAT] step/drift/transition lines,
and the pencil-build lines ([PHASE], [LGH-LADDER], lgh_prior bounds,
[PENCIL-GLRD], [PENCIL]).  Emits Markdown (default) or HTML tables:

  1. run configuration
  2. per Newton iteration: stage, forcing, CG its, kappa, step, cost/misfit/reg,
     gradient after the step, Stokes Krylov its, wall per phase
  3. per pencil build: ladder rungs, probes, fit/sym/engine timings, Chebyshev
     count, GLR rank diagnostics
  4. totals

Usage: diag_tables.py LOG [--html OUT.html] [--md OUT.md] [--title "..."]

Row convention: ymir's summary row r holds Newton iteration r-1's Hessian solve
and the cost / gradient AFTER that iteration's step; row 0 is the initial
state solve.  Tables below are indexed by Newton iteration.
"""
import argparse
import re
import sys

R = {
    "time": re.compile(r"\[TIME\] iter (\d+) (start|Hessian solve|line search \+ gradient|pencil build):(?: dt=([\d.]+) s)?.*t=([\d.]+) s"),
    "optstart": re.compile(r"\[TIME\] optimization start: t=([\d.]+) s"),
    "done": re.compile(r"\[TIME\] optimization done: t=([\d.]+) s"),
    "ksp": re.compile(r"\[KSP\] opt solve: reason (\S+) \((-?\d+)\) its (\d+) kappa_est ([\d.e+-]+)"),
    "step": re.compile(r"\[STRAT\] step alpha ([\d.]+) relstep ([\d.e+-]+)"),
    "drift": re.compile(r"\[STRAT\] iter (\d+): drift ([\d.]+) \(thresh ([\d.e+-]+)\)"),
    "trans": re.compile(r"\[STRAT\] iter (\d+): (.*)-> stage (\d)"),
    "phase": re.compile(r"\[PHASE\] iter (\d+): (.*full_hessian=(\d))"),
    "rung": re.compile(r"\[LGH-LADDER\] rung (\d+): k=(\d+) qcE=([\d.]+) qcM=([\d.]+)"),
    "cheb": re.compile(r"lgh_prior: mode (\d) bounds \[([\d.e+-]+), ([\d.e+-]+)\] \((\d+) its\) -> chebyshev nit (\d+)"),
    "glrd": re.compile(r"\[PENCIL-GLRD\] iter (\d+): kept (\d+) / ell (\d+) \(q=(\d+), cut ([\d.]+)\) \|lam\|max ([\d.e+-]+) next ([\d.e+-]+) raw \[([\d.e+-]+), ([\d.e+-]+)\] neg (\d+) t_engine ([\d.]+)s \(F ([\d.]+)s dense ([\d.]+)s\)"),
    # qcE=<energy> qcM=<rowmean> since ymir 2026-09-13; older logs say qc=<rowmean>.
    # Group 3 is the headline number either way -- the ENERGY ratio on new logs (which is
    # what the ladder actually decides on), the legacy row-mean on old ones.  qcM is
    # non-capturing so every later group index is unchanged.
    "pencil": re.compile(r"\[PENCIL\] iter (\d+): rc=(\d+) qcE?=([\d.]+)(?: qcM=[\d.]+)? nnz=(\d+) fit=(\d+) fallback=(\d+).* hd=(\d+) hr=(\d+) t=([\d.]+)/([\d.]+)/([\d.]+)s sym=([\d.]+)s(?: probe_rtol=([\d.e+-]+))?"),
    "fitw": re.compile(r"\[PENCIL-FIT\] iter (\d+): fit wall per rank max=\s*([\d.]+)\s*s? mean=\s*([\d.]+)\s*s? min=\s*([\d.]+)"),
    "inv": re.compile(r"\[INVOCATION\] mpirun -n (\d+) (\S+) (.*)"),
    "sdof": re.compile(r"state dofs: (\d+)"),
    "bdof": re.compile(r"beta dofs: (\d+)"),
    "grad": re.compile(r"Gradient norm: ([\d.e+-]+)"),
    "row": re.compile(r"^\[ymir\]\s+(\d+) \|(.*)\|(.*)\|(.*)\|(.*)\|(.*)$"),
    "foot": re.compile(r"^\[ymir\]\s+\|\s+(\d+)\s+(\d+)\s+(\d+)\s*$"),
    "incstate": re.compile(r"done with the incremental state solve"),
    # per-solve Krylov counts (I1, 2026-09-17): every linearized solve reports one --
    # incremental state/adjoint via krylov_count, the gradient adjoint via its own line,
    # and each nonlinear forward solve via the "Nonlinear iterations" table it prints
    # (one row per Newton step of the forward solve, last column = Krylov its).
    "kry": re.compile(r"krylov_count = (\d+)"),
    "adjkry": re.compile(r"Adjoint equation solve: (\d+) iterations taken"),
    "fwdhdr": re.compile(r"Nonlinear iterations: :"),
    "fwdrow": re.compile(r"^\[ymir\]\s+(\d+)\s+(\S+)\s+(\S+)\s+(\d+)\s*$"),
    "merrextra": re.compile(r"\[MODEL-ERR\].*?(\d+) extra Krylov its"),
    "incadj": re.compile(r"done with the incremental adjoint"),
    "adjsolve": re.compile(r"Adjoint equation solve:"),
    "nlit": re.compile(r"\biter (\d+), res = "),
    "modelerr": re.compile(r"\[MODEL-ERR\] iter (\d+): \|\(Hf-Hgn\)p\|/\|Hgn p\| = ([\d.e+-]+)\s+p'\(Hf-Hgn\)p/p'Hgn p = ([\d.e+-]+)"),   # 4 diagnostic solves each
    # PETSc's -ksp_monitor_singular_value on the outer CG: the Lanczos Ritz spread
    # after k steps.  The MIN column going to zero is negative curvature approaching.
    # after a diverged solve ymir hands back the best-residual iterate -- but ONLY
    # if CG ever beat |r0|; otherwise the step is PETSc's last iterate, the one
    # that blew up along the indefinite direction.
    "bestres": re.compile(r"\[KSP\] opt solve diverged: returning the best-residual iterate \(\|r\| ([\d.e+-]+) vs \|r0\| ([\d.e+-]+), ([-\d.]+) decades\)"),
    "sing": re.compile(r"^\s*(\d+) KSP Residual norm ([\d.e+-]+) % max ([\d.e+-]+) min ([\d.e+-]+) max/min ([\d.e+-]+)"),
    # stream fallbacks for a PARTIAL log (walltime / killed: ymir never prints its
    # end-of-run summary table): the accepted cost line, the per-iteration CG rtol
    "costline": re.compile(r"cost functional: ([\d.e+-]+) \(misfit ([\d.e+-]+), regul\. ([\d.e+-]+)\)"),
    "optcost": re.compile(r"Optimization cost functional ([\d.e+-]+)"),
    "optrtol": re.compile(r"Optimization iter (\d+), rtol ([\d.e+-]+)"),
    # CG-budget statistic per solve (2026-09-06): its, decades, its/decade, HIT
    "cgbudget": re.compile(r"\[STRAT\] cg budget: (\d+) its, ([\d.]+) decades -> ([\d.infa]+) its/decade \(budget ([\d.]+), kmin (\d+)[^)]*\)( -> HIT)?"),
}


def parse(path, exclude_instrument=False):
    d = dict(time={}, ksp=[], step=[], drift={}, trans={}, phase={}, builds={}, switch={},
             rows={}, foot=None, grad0=None, done=None, inv=None, sdof=None,
             bdof=None, lin_at_build={}, lin_total=0, probes={}, probe_solves={})
    cur_build = None
    cur_iter = None
    lin = 0
    d.update(costs=[], grads=[], eta={}, lin_at_iter={}, t_last=None, cost_last=None,
             merr={}, ritz={}, bestres={},
             # Krylov iterations by solve category (I1); "apply" = Hessian applies inside the
             # Newton solve (CG / SFN matvecs), "probe" = applies inside a pencil build,
             # "instrument" = the model-error instrument's 4 applies, "adjoint" = the
             # gradient adjoint, "forward" = the nonlinear forward solves (line search +
             # the initial state solve); n_* = number of solves in each category
             krylov=dict(apply=0, probe=0, instrument=0, adjoint=0, forward=0),
             nsolves=dict(apply=0, probe=0, instrument=0, adjoint=0, forward=0),
             krylov_at_iter={}, nsolves_at_iter={}, t_optstart=None)
    in_fwd = False
    with open(path, errors="replace") as f:
        for line in f:
            # the GN -> full-Hessian switch (2026-10-28): since tag K it is no longer tied to a rebuild ("no rebuild at the
            # switch"), so it is read from its own line, not inferred from the next build
            m = re.search(r"\[(?:STAGE|STRAT)\] iter (\d+): rel_g \S+ < (?:stage3-relg )?\S+ (?:trigger|-> the full Hessian)", line)
            if m:
                d["switch"].setdefault(int(m.group(1)), True); continue
            m = R["costline"].search(line)
            if m:
                d["cost_last"] = tuple(float(x) for x in m.groups()); continue
            m = R["optcost"].search(line)
            if m:
                d["costs"].append(d["cost_last"]); continue
            m = R["optrtol"].search(line)
            if m:
                d["eta"][int(m.group(1))] = m.group(2); continue
            if R["incstate"].search(line) or R["incadj"].search(line) or R["adjsolve"].search(line):
                lin += 1
                if cur_build is not None and R["incstate"].search(line):
                    d["probes"][cur_build] = d["probes"].get(cur_build, 0) + 1
                if cur_build is not None and (R["incstate"].search(line) or R["incadj"].search(line)):
                    # the linearized solves of the build's probe applies, both halves (2026-11-02: T1 used to show the
                    # applies, half the solves, and book the incremental adjoints with the iteration's ordinary work)
                    d["probe_solves"][cur_build] = d["probe_solves"].get(cur_build, 0) + 1
                mk = R["kry"].search(line)
                if mk:
                    cat = "probe" if cur_build is not None else "apply"
                    d["krylov"][cat] += int(mk.group(1)); d["nsolves"][cat] += 1
                ma = R["adjkry"].search(line)
                if ma:
                    d["krylov"]["adjoint"] += int(ma.group(1)); d["nsolves"]["adjoint"] += 1
                continue
            if R["fwdhdr"].search(line):
                in_fwd = True; d["nsolves"]["forward"] += 1
                continue
            if in_fwd:
                m = R["fwdrow"].match(line)
                if m:
                    d["krylov"]["forward"] += int(m.group(4)); continue
                if line.startswith("[ymir]") and not line.startswith("[ymir] it.") and not line.startswith("[ymir]   "):
                    in_fwd = False
                elif not line.startswith("[ymir]"):
                    in_fwd = False
            m = R["nlit"].search(line)
            if m and int(m.group(1)) >= 1:
                lin += 1
                continue
            m = R["modelerr"].search(line)
            if m:
                d["n_instr"] = d.get("n_instr", 0) + 1   # 4 solves each; counted in lin
                d["merr"][int(m.group(1))] = (float(m.group(2)), float(m.group(3)))
                me = R["merrextra"].search(line)
                if me:      # its 4 applies were booked as "apply" above; move them
                    d["krylov"]["instrument"] += int(me.group(1)); d["krylov"]["apply"] -= int(me.group(1))
                    d["nsolves"]["instrument"] += 4; d["nsolves"]["apply"] -= 4
                if exclude_instrument:
                    lin -= 4
                continue
            m = R["bestres"].search(line)
            if m and cur_iter is not None:
                d["bestres"][cur_iter] = tuple(float(x) for x in m.groups())
                continue
            m = R["sing"].match(line)
            if m and cur_iter is not None:
                d["ritz"].setdefault(cur_iter, []).append(
                    (int(m.group(1)), float(m.group(2)), float(m.group(3)), float(m.group(4))))
                continue
            m = R["time"].search(line)
            if m:
                it, what, dt, t = int(m.group(1)), m.group(2), m.group(3), float(m.group(4))
                d["time"].setdefault(it, {})[what] = (float(dt) if dt else None, t)
                d["t_last"] = t
                if what == "start":
                    d["lin_at_iter"][it] = lin
                    d["krylov_at_iter"][it] = dict(d["krylov"])
                    d["nsolves_at_iter"][it] = dict(d["nsolves"])
                    cur_iter = it
                continue
            m = R["done"].search(line)
            if m:
                d["done"] = float(m.group(1)); continue
            m = R["optstart"].search(line)
            if m:
                d["t_optstart"] = float(m.group(1)); continue
            m = R["ksp"].search(line)
            if m:
                d["ksp"].append((m.group(1), int(m.group(3)), float(m.group(4))))
                # by iteration too: a zeroed solve + its Gauss-Newton fallback are TWO [KSP]
                # lines in one iteration, so indexing the flat list by iteration misaligns
                # everything after the first fallback (review, 2026-09-17)
                d.setdefault("ksp_by_iter", {}).setdefault(cur_iter, []).append((m.group(1), int(m.group(3)), float(m.group(4))))
                continue
            m = R["cgbudget"].search(line)
            if m:
                d.setdefault("cgb", []).append((float(m.group(3)) if m.group(3) not in ("inf", "nan") else float("inf"), bool(m.group(6))))
                d.setdefault("cgb_by_iter", {}).setdefault(cur_iter, []).append(d["cgb"][-1])
                continue
            m = R["step"].search(line)
            if m:
                d["step"].append((float(m.group(1)), float(m.group(2)))); continue
            m = R["drift"].search(line)
            if m:
                d["drift"][int(m.group(1))] = (float(m.group(2)), float(m.group(3))); continue
            m = R["trans"].search(line)
            if m:
                d["trans"][int(m.group(1))] = (m.group(2).strip(), int(m.group(3))); continue
            m = R["phase"].search(line)
            if m and "without a pencil" in m.group(2):
                # a REG run's stage transition (ymir 6c22da52): no build follows, so nothing
                # opens -- otherwise every later apply would be booked as a probe (found on
                # R3 seg1, 2026-09-21: 2170 phantom probes)
                d["trans"][int(m.group(1))] = (m.group(2).strip(), int(m.group(3))); continue
            if m:
                it = int(m.group(1)); cur_build = it
                d["builds"][it] = dict(full=int(m.group(3)), rungs=[], desc=m.group(2))
                d["lin_at_build"][it] = lin
                continue
            if cur_build is not None:
                b = d["builds"][cur_build]
                m = R["rung"].search(line)
                if m:
                    b["rungs"].append((int(m.group(2)), float(m.group(3)), float(m.group(4)))); continue
                m = R["cheb"].search(line)
                if m:
                    b["cheb"] = (float(m.group(2)), float(m.group(3)), int(m.group(4)), int(m.group(5))); continue
                m = R["glrd"].search(line)
                if m:
                    g = m.groups()
                    b["glrd"] = dict(kept=int(g[1]), ell=int(g[2]), q=int(g[3]), cut=float(g[4]),
                                     lmax=float(g[5]), nxt=float(g[6]), rmin=float(g[7]), rmax=float(g[8]),
                                     neg=int(g[9]), teng=float(g[10]), tF=float(g[11]), tdense=float(g[12]))
                    continue
                m = R["pencil"].search(line)
                if m:
                    g = m.groups()
                    b["pencil"] = dict(qc=float(g[2]), nnz=int(g[3]), fit=int(g[4]), fallback=int(g[5]),
                                       hd=int(g[6]), tprobes=float(g[8]), tfit=float(g[9]), tsym=float(g[11]),
                                       probe_rtol=g[12])
                    cur_build = None
                    continue
                m = R["fitw"].search(line)
                if m:
                    b["fitw"] = (float(m.group(2)), float(m.group(3)), float(m.group(4))); continue
            m = R["inv"].search(line)
            if m and d["inv"] is None:
                d["inv"] = (int(m.group(1)), m.group(3)); continue
            m = R["sdof"].search(line)
            if m:
                d["sdof"] = int(m.group(1)); continue
            m = R["bdof"].search(line)
            if m:
                d["bdof"] = int(m.group(1)); continue
            m = R["grad"].search(line)
            if m:
                if d["grad0"] is None:
                    d["grad0"] = float(m.group(1))
                d["grads"].append(float(m.group(1)))
                continue
            m = R["row"].match(line)
            if m:
                r = int(m.group(1))
                cg, st, ad, cost, tot = [x.split() for x in m.groups()[1:]]
                d["rows"][r] = dict(cg=cg, st=st, ad=ad, cost=cost, tot=tot)
                continue
            m = R["foot"].match(line)
            if m:
                d["foot"] = tuple(int(x) for x in m.groups())
    d["lin_total"] = lin
    return d


def stage_of(d, it):
    """1 = reg-preconditioned, 2 = GN pencil, 3 = full-H pencil.  The switch to the full Hessian is the logged one when
    the log has it (tag K on: not tied to a build); older logs fall back on the build that came with it."""
    if any(j <= it for j in d.get("switch", {})):
        return 3
    s = 1
    for j in sorted(d["builds"]):
        if j <= it:
            s = 3 if d["builds"][j]["full"] else 2
    return s


def flag(inv, name, default="-"):
    """Last occurrence wins (the job template lets EXTRA_FLAGS override)."""
    ms = re.findall(r"--%s (\S+)" % re.escape(name), inv)
    return ms[-1] if ms else default


def run_status(d, default_rtol=1e-5):
    """(status, relative gradient, Newton iterations) of a parsed run.  status is 'converged' (the
    solver's own test: |g| < optim-rtol * |g_0|, with --forcing-g0 as |g_0| when given), 'iteration cap'
    (finished at --optim-maxiter without meeting it), 'stopped' (finished early for another reason) or
    'running' (no table foot).  The foot alone does not say converged: a run that stops at the Newton
    iteration cap prints it too (B1 at gamma 1e-3 and 3.16e-4, 2026-10-05)."""
    g = d["grads"]
    inv = d["inv"][1] if d.get("inv") else ""
    n = max(len(g) - 1, 0)
    if not g:
        return "running", None, 0
    g0 = float(flag(inv, "forcing-g0", 0.0)) or g[0]
    rel = g[-1] / g0
    if d["foot"] is None:
        return "running", rel, n
    if rel < float(flag(inv, "optim-rtol", default_rtol)):
        return "converged", rel, n
    return ("iteration cap" if n >= int(flag(inv, "optim-maxiter", 10 ** 9)) else "stopped"), rel, n


def met_rtol(d):
    return run_status(d)[0] == "converged"


def job_ended(run_dir):
    """Why the job behind <run_dir>/run.log is over although the solver did not finish, read from the
    SLURM output next to it: 'walltime', 'cancelled', or None (still going, or no SLURM file says).
    A run killed at the walltime prints no table foot, so run_status alone calls it 'running' for ever."""
    import glob as _glob, os as _os
    why = None
    for f in sorted(_glob.glob(_os.path.join(run_dir, "slurm_*"))):
        try:
            t = open(f, errors="replace").read()
        except OSError:
            continue
        if "DUE TO TIME LIMIT" in t:
            why = "walltime"
        elif "CANCELLED" in t and why is None:
            why = "cancelled"
    return why


def fmt(x, f="%.3g"):
    return "-" if x is None else (f % x)


def parse_segments(paths, exclude_instrument=False):
    """A chained run (R3: 48 h segments restarted from the bank with --load-beta, --forcing-g0,
    --iter-offset) as ONE run: the segments' logs parsed and merged so the result reads like an
    unbroken run's.  Per segment: only COMPLETED iterations count (a walltime kill loses the
    partial iteration's solves and time -- our segmenting's cost, not the algorithm's); a
    restart's preamble -- its initial state + adjoint solves before its iteration 0, which
    recompute what the previous segment already had -- is subtracted from the solve, Krylov
    and wall totals; iteration numbers and time stamps continue where the previous segment's
    completed iterations ended.  Verified on environment/archive/smoke/restart_test (2026-09-22):
    unbroken == truncated-segment + restart_offset3 row for row."""
    segs = [parse(p, exclude_instrument) for p in paths]
    out = None
    off = 0            # completed iterations before this segment
    L = 0              # merged linearized-solve count at the segment boundary
    T = 0.0            # merged wall at the segment boundary
    K = dict(apply=0, probe=0, instrument=0, adjoint=0, forward=0); NS = dict(K)
    keyed = ["time", "drift", "trans", "phase", "builds", "switch", "lin_at_build", "probes", "probe_solves", "eta",
             "merr", "ritz", "bestres", "cgb_by_iter", "ksp_by_iter", "lin_at_iter",
             "krylov_at_iter", "nsolves_at_iter"]
    for si, d in enumerate(segs):
        last = si == len(segs) - 1
        done_its = sorted(i for i in d["time"] if "line search + gradient" in d["time"][i])
        n = (max(done_its) + 1) if done_its else 0
        if last and d["foot"] is not None:
            n = max(n, len(d["grads"]) - 1)
        pre_lin = d["lin_at_iter"].get(0, 0) if si > 0 else 0
        pre_k = d["krylov_at_iter"].get(0, dict(K)) if si > 0 else dict((k, 0) for k in K)
        pre_ns = d["nsolves_at_iter"].get(0, dict(NS)) if si > 0 else dict((k, 0) for k in NS)
        t0 = d["time"].get(0, {}).get("start", (None, 0.0))[1] if si > 0 else 0.0
        shift = T - t0
        if out is None:
            out = dict((k, v) for k, v in d.items() if k not in keyed and k not in
                       ("costs", "grads", "step", "ksp", "krylov", "nsolves", "lin_total", "done", "t_last", "foot"))
            for k in keyed: out[k] = {}
            out.update(costs=[], grads=[], step=[], ksp=[], segments=list(paths), seg_bounds=[])
        # per-iteration dicts, offset and truncated to the completed iterations
        for k in keyed:
            for i, v in d.get(k, {}).items():
                if i >= n: continue
                if k == "time":
                    v = dict((w, (dt_, t + shift)) for w, (dt_, t) in v.items())
                elif k in ("lin_at_iter", "lin_at_build"):
                    v = v - pre_lin + L
                elif k == "krylov_at_iter":
                    v = dict((c, v[c] - pre_k[c] + K[c]) for c in v)
                elif k == "nsolves_at_iter":
                    v = dict((c, v[c] - pre_ns[c] + NS[c]) for c in v)
                out[k][i + off] = v
        # per-iteration lists (costs / grads have n + 1 entries when the last step's gradient was printed)
        c0 = 1 if si > 0 else 0
        # costs / grads carry one more entry than iterations (the state after the last step);
        # a killed segment's list is cut at its last completed step, a restart's first entry
        # (its recomputation at the loaded beta) is dropped
        out["costs"] = out["costs"][:off + (1 if si > 0 else 0)] + d["costs"][c0:n + 1]
        out["grads"] = out["grads"][:off + (1 if si > 0 else 0)] + d["grads"][c0:n + 1]
        out["step"] = out["step"][:off] + d["step"][:n]
        out["ksp"] += [x for i in range(n) for x in d.get("ksp_by_iter", {}).get(i, [])] if d.get("ksp_by_iter") else d["ksp"]
        # the boundary state for the next segment
        if last:
            end_lin = d["lin_total"]; end_k = d["krylov"]; end_ns = d["nsolves"]
            out["done"] = (d["done"] + shift) if d["done"] is not None else None
            out["t_last"] = (d["t_last"] + shift) if d["t_last"] is not None else None
            out["foot"] = d["foot"]
        else:
            end_lin = d["lin_at_iter"].get(n, d["lin_total"])
            end_k = d["krylov_at_iter"].get(n, d["krylov"]); end_ns = d["nsolves_at_iter"].get(n, d["nsolves"])
            t_end = d["time"][n - 1]["line search + gradient"][1] if n > 0 else t0
            out["seg_bounds"].append((off + n, t_end + shift))
            T = t_end + shift
        L = end_lin - pre_lin + L
        K = dict((c, end_k[c] - pre_k[c] + K[c]) for c in K)
        NS = dict((c, end_ns[c] - pre_ns[c] + NS[c]) for c in NS)
        off += n
    out["lin_total"] = L; out["krylov"] = K; out["nsolves"] = NS
    out["n_instr"] = sum(s_.get("n_instr", 0) or 0 for s_ in segs)
    return out


def parse_any(spec, exclude_instrument=False):
    """A log path, or several joined by '+' (a chained run's segments in order)."""
    return parse_segments(spec.split("+"), exclude_instrument) if "+" in spec else parse(spec, exclude_instrument)


def build_tables(d, title):
    inv = d["inv"][1] if d["inv"] else ""
    ini = flag(inv, "o").split("/")[-1] if "-o " in inv else "-"
    m = re.search(r"-o (\S+)", inv)
    ini = m.group(1).split("/")[-1] if m else "-"
    conf = [
        ("ranks", str(d["inv"][0]) if d["inv"] else "-"),
        ("options file", ini),
        ("state dofs / beta dofs", "%s / %s" % (fmt(d["sdof"], "%d"), fmt(d["bdof"], "%d"))),
        ("outer solve", "CG, unpreconditioned norm (`--PETSc:file %s`)" % flag(inv, "PETSc:file").split("/")[-1]),
        ("forcing", "%s, power %s, rtol caps (stage 2 / 3) %s / %s" % (
            flag(inv, "forcing"), flag(inv, "forcing-power"),
            flag(inv, "strategy-cap2"), flag(inv, "strategy-cap3"))),
        ("strategy", "stage-2 at it %s, stage-3 at it %s, drift refit %s, step test %s, QC targets %s / %s" % (
            flag(inv, "strategy-stage2-iter"), flag(inv, "strategy-stage3-iter"),
            flag(inv, "strategy-drift"), flag(inv, "strategy-step"),
            flag(inv, "strategy-qc2"), flag(inv, "strategy-qc3"))),
        ("CG budget / kmin", "%s / %s" % (flag(inv, "strategy-cg-budget"), flag(inv, "strategy-cg-kmin"))),
        ("pencil cache (rank budget)", flag(inv, "pencil-cache")),
        ("CG cap / Newton rtol / max its", "%s / %s / %s" % (flag(inv, "cg-maxiter"), flag(inv, "optim-rtol"), flag(inv, "optim-maxiter"))),
        ("L-BFGS", flag(inv, "lbfgs")),
    ]
    n_it = max(d["time"]) + 1 if d["time"] else 0
    # per-iteration rows
    it_rows = []
    for i in range(n_it):
        if "Hessian solve" not in d["time"].get(i, {}):
            continue
        row = d["rows"].get(i + 1, {})
        cg = row.get("cg", []); tot = row.get("tot", []); cost = row.get("cost", [])
        # this iteration's solves: the FIRST [KSP] line is the solve that defined the step or
        # was zeroed (its reason carries the negative-curvature exit); its count is the sum
        # over the iteration's solves (a fallback solve costs applies too)
        solves = d.get("ksp_by_iter", {}).get(i, [])
        ksp = (solves[0][0], sum(k[1] for k in solves), solves[0][2]) if solves else (None, None, None)
        eta = cg[0] if len(cg) >= 4 else d["eta"].get(i, "-")
        # inner iterations: the log's per-solve counts summed over the iteration (ymir's own
        # summary row records only the LAST solve of an iteration, so it drops a zeroed solve)
        ncg = ksp[1] if ksp[1] is not None else (int(cg[1]) if len(cg) >= 4 else None)
        inc_kry = int(cg[3]) if len(cg) >= 4 else None
        if not cost:
            # partial log: costs[0] is the initial cost; costs[i+1] / grads[i+1] follow iteration i's step
            c = d["costs"][i + 1] if i + 1 < len(d["costs"]) and d["costs"][i + 1] else None
            g = d["grads"][i + 1] if i + 1 < len(d["grads"]) else None
            cost = [c[0], c[1], c[2], g if g is not None else float("nan")] if c else []
        st = d["step"][i] if i < len(d["step"]) else (None, None)
        dr = d["drift"].get(i, (None, None))[0]
        b = d["builds"].get(i)
        t = d["time"][i]
        cgbi = d.get("cgb_by_iter", {}).get(i, [])
        ipd = cgbi[0] if cgbi else (None, False)
        rz = d["ritz"].get(i) or []
        br = d["bestres"].get(i)
        me = d["merr"].get(i, (None, None))
        it_rows.append(dict(
            ipd=ipd[0], ipd_hit=ipd[1],
            merr_n=me[0], merr_c=me[1],
            bestres=br[2] if br else None,
            ritz_min=rz[-1][3] if rz else None, ritz_max=rz[-1][2] if rz else None,
            ritz_k=rz[-1][0] if rz else None,
            it=i, stage=stage_of(d, i),
            build=("full-H" if b["full"] else "GN") if b else "",
            eta=eta, ncg=ncg, reason=ksp[0], kappa=ksp[2],
            alpha=st[0], relstep=st[1], drift=dr,
            cost=float(cost[0]) if cost else None, misfit=float(cost[1]) if cost else None,
            reg=float(cost[2]) if cost else None, grad=float(cost[3]) if cost else None,
            kry=int(tot[1]) if len(tot) >= 2 else None, inc_kry=inc_kry,
            t_build=t.get("pencil build", (None,))[0],
            t_solve=t.get("Hessian solve", (None,))[0],
            t_ls=t.get("line search + gradient", (None,))[0],
        ))
    # builds
    b_rows = []
    for i in sorted(d["builds"]):
        b = d["builds"][i]
        g = b.get("glrd", {}); p = b.get("pencil", {}); c = b.get("cheb")
        b_rows.append(dict(
            it=i, kind="full-H" if b["full"] else "GN",
            rungs=", ".join("k=%d qcE %.3f" % (k, e) for k, e, _ in b["rungs"]),
            probes=d["probes"].get(i), hd=p.get("hd"),
            probe_rtol=p.get("probe_rtol") or "-",
            fit=p.get("fit"), fallback=p.get("fallback"), nnz=p.get("nnz"),
            tprobes=p.get("tprobes"), tfit=p.get("tfit"), tsym=p.get("tsym"),
            fitw=b.get("fitw"),
            cheb=c, kept=g.get("kept"), ell=g.get("ell"), q=g.get("q"), cut=g.get("cut"),
            lmax=g.get("lmax"), nxt=g.get("nxt"), rmin=g.get("rmin"), neg=g.get("neg"),
            teng=g.get("teng"), tF=g.get("tF"), tdense=g.get("tdense"),
            ttotal=d["time"].get(i, {}).get("pencil build", (None,))[0],
            lin_at=d["lin_at_build"].get(i),
        ))
    # totals
    partial = d["foot"] is None
    foot = d["foot"] or (None, None, sum(k[1] for k in d["ksp"]) if d["ksp"] else None)
    if d["done"] is None and d["t_last"] is not None:
        d["done"] = d["t_last"]
    t_builds = sum(r["t_build"] or 0 for r in it_rows)
    t_solves = sum(r["t_solve"] or 0 for r in it_rows)
    t_ls = sum(r["t_ls"] or 0 for r in it_rows)
    g_last = it_rows[-1]["grad"] if it_rows else None
    totals = [
        ("Newton iterations", str(len(it_rows)) + (" (PARTIAL LOG: no end-of-run summary; CG total from [KSP] lines, wall = last [TIME] stamp, Krylov totals unavailable)" if partial else "")),
        ("outer CG iterations", fmt(foot[2], "%d")),
        ("pencil builds", "%d (%s)" % (len(b_rows), ", ".join("%s at it %d" % (r["kind"], r["it"]) for r in b_rows))),
        ("linearized Stokes solves (CG matvecs, probes, gradients, nonlinear Newton steps%s)" % (", incl. the model-error instrument's %d x 4" % d["n_instr"] if d.get("n_instr") else ""), str(d["lin_total"])),
        ("Stokes Krylov iterations (all solves)", fmt(foot[1], "%d")),
        ("Krylov its by category (log-derived, I1): apply / probe / instrument / adjoint / forward = TOTAL",
         "%d / %d / %d / %d / %d = %d" % (d["krylov"]["apply"], d["krylov"]["probe"], d["krylov"]["instrument"],
                                          d["krylov"]["adjoint"], d["krylov"]["forward"], sum(d["krylov"].values()))),
        ("solves by category: apply / probe / instrument / adjoint / forward",
         "%d / %d / %d / %d / %d" % tuple(d["nsolves"][k] for k in ("apply", "probe", "instrument", "adjoint", "forward"))),
        ("gradient norm: initial / final / relative", "%s / %s / %s" % (fmt(d["grad0"]), fmt(g_last), fmt(g_last / d["grad0"] if (g_last and d["grad0"]) else None, "%.2e"))),
        ("wall: total / builds / Hessian solves / line search + gradient",
         "%s s / %s s (%d%%) / %s s / %s s" % (fmt(d["done"], "%.0f"), fmt(t_builds, "%.0f"),
                                              round(100 * t_builds / d["done"]) if d["done"] else 0,
                                              fmt(t_solves, "%.0f"), fmt(t_ls, "%.0f"))),
    ]
    return conf, it_rows, b_rows, totals


def md_table(header, rows):
    out = ["| " + " | ".join(header) + " |", "|" + "|".join("---" for _ in header) + "|"]
    for r in rows:
        out.append("| " + " | ".join(str(x) for x in r) + " |")
    return "\n".join(out)


def html_table(header, rows, cls=""):
    out = ['<table class="%s"><thead><tr>' % cls + "".join("<th>%s</th>" % h for h in header) + "</tr></thead><tbody>"]
    for r in rows:
        out.append("<tr>" + "".join("<td>%s</td>" % x for x in r) + "</tr>")
    out.append("</tbody></table>")
    return "\n".join(out)


def render(d, title, html=False):
    conf, it_rows, b_rows, totals = build_tables(d, title)
    T = html_table if html else md_table
    H = (lambda lvl, s: "<h%d>%s</h%d>" % (lvl, s, lvl)) if html else (lambda lvl, s: "#" * lvl + " " + s)
    parts = [H(1, title) if title else ""]
    parts.append(H(2, "Run configuration"))
    parts.append(T(["item", "value"], conf))
    parts.append(H(2, "Per Newton iteration"))
    hdr = ["it", "stage", "build", "eta (CG rtol)", "CG its", "CG reason", "CG its/decade", "kappa_est",
           "Ritz min / max (last CG it)", "alpha", "rel. step", "drift",
           "cost", "misfit", "reg", "grad norm after step", "model err: norm / curv",
           "Stokes Krylov its", "wall build s", "wall solve s", "wall LS+grad s"]
    rows = []
    for r in it_rows:
        rows.append([r["it"], r["stage"], r["build"], r["eta"], fmt(r["ncg"], "%d"),
                     ((r["reason"] or "-").replace("CONVERGED_", "conv ").replace("DIVERGED_", "**DIV** ")
                      + ("" if not (r["reason"] or "").startswith("DIVERGED")
                         else (" (best-res, %.2f dec)" % r["bestres"] if r.get("bestres") is not None
                               else " (NO residual gain: step = CG's last, blown-up iterate)"))),
                     ("-" if r.get("ipd") is None else ("inf" if r["ipd"] == float("inf") else "%.1f" % r["ipd"]) + (" HIT" if r.get("ipd_hit") else "")),
                     fmt(r["kappa"], "%.3g"),
                     ("-" if r.get("ritz_min") is None else "%.2e / %.2e (k=%d)" % (r["ritz_min"], r["ritz_max"], r["ritz_k"])),
                     fmt(r["alpha"], "%.2f"), fmt(r["relstep"], "%.2e"), fmt(r["drift"], "%.3f"),
                     fmt(r["cost"], "%.4f"), fmt(r["misfit"], "%.2f"), fmt(r["reg"], "%.2f"), fmt(r["grad"], "%.2e"),
                     ("-" if r.get("merr_n") is None else "%.2f / %+.3f" % (r["merr_n"], r["merr_c"])),
                     fmt(r["kry"], "%d"), fmt(r["t_build"], "%.0f"), fmt(r["t_solve"], "%.0f"), fmt(r["t_ls"], "%.0f")])
    parts.append(T(hdr, rows))
    parts.append(("<p>" if html else "") + "stage 1 = regularization-preconditioned CG; 2 = Gauss-Newton pencil; 3 = full-Hessian pencil.  "
                 "|g| and cost are AFTER the iteration's step; CG its/decade = the CG-budget statistic (its per decade of residual reduction, tolerance-free; HIT = the solve was stopped by the budget and a (re)build followed); kappa_est is CG's Lanczos estimate at termination: a LOWER bound on the preconditioned condition number that grows with the iteration count, so it is meaningful only for solves that ran many iterations -- for stage-1 solves to rtol 0.5 in a handful of iterations (kappa 1-81 in these tables) it is the Ritz spread after k steps, not a condition number, and CG counts are not comparable across stages (rtol 0.5 vs 1e-2); "
                 "Stokes Krylov its = all linearized-Stokes Krylov iterations charged to the iteration (CG matvecs, probes, line search, gradient); "
                 "Ritz min / max = PETSc's singular-value monitor on the LAST CG iteration that printed (the Lanczos Ritz spread of the "
                 "PRECONDITIONED operator after k steps): min collapsing towards zero is negative curvature approaching, and a DIVERGED_INDEFINITE_MAT "
                 "exit means CG met p'Hp <= 0 on the next step (kappa_est is not recorded then).  On a diverged solve ymir hands back "
                 "the BEST-RESIDUAL iterate, but only if CG ever beat |r0|; where it did not, the step is PETSc's last iterate -- the one that "
                 "blew up along the indefinite direction -- and those are exactly the iterations where |g| goes back up.  model err = the --instrument-model-error ratios along "
                 "the accepted step, |(Hf-Hgn)p|/|Hgn p| and p'(Hf-Hgn)p / p'Hgn p (the second is the curvature correction: negative = the full Hessian "
                 "is LESS convex than Gauss-Newton along the step)." + ("</p>" if html else ""))
    parts.append(H(2, "Pencil builds"))
    hdr = ["it", "kind", "ladder rungs", "probes (Hessian actions)", "probe inc rtol", "fitted / fallback nodes", "nnz(B)",
           "t probes s", "t fit s", "t symmetrize s", "Chebyshev: bounds -> nit", "GLR: kept / ell", "lam_max", "next", "raw min", "neg",
           "t engine s (F / dense)", "t build total s", "at linearized solve #"]
    rows = []
    for r in b_rows:
        c = r["cheb"]
        if c is None and b_rows and b_rows[0]["cheb"]:
            c = b_rows[0]["cheb"]          # the prior (and its Chebyshev count) is cached from the first build
        rows.append([r["it"], r["kind"], r["rungs"], fmt(r["probes"], "%d"), r["probe_rtol"],
                     "%s / %s" % (fmt(r["fit"], "%d"), fmt(r["fallback"], "%d")), fmt(r["nnz"], "%d"),
                     fmt(r["tprobes"], "%.1f"), fmt(r["tfit"], "%.1f"), fmt(r["tsym"], "%.1f"),
                     ("[%.3g, %.3g] -> %d" % (c[0], c[1], c[3])) if c else "-",
                     "%s / %s" % (fmt(r["kept"], "%d"), fmt(r["ell"], "%d")), fmt(r["lmax"], "%.3g"), fmt(r["nxt"], "%.4f"),
                     fmt(r["rmin"], "%.3g"), fmt(r["neg"], "%d"),
                     "%s (%s / %s)" % (fmt(r["teng"], "%.0f"), fmt(r["tF"], "%.0f"), fmt(r["tdense"], "%.0f")),
                     fmt(r["ttotal"], "%.0f"), fmt(r["lin_at"], "%d")])
    parts.append(T(hdr, rows))
    parts.append(("<p>" if html else "") + "Ladder: PSF fit order k raised until the energy-ratio QC meets the stage target.  "
                 "GLR: randomized sketch of width ell (cache + 200 oversampling, q power passes); kept = generalized eigenvalues above the cut; "
                 "next = largest sketched eigenvalue NOT kept (rank converged when it sits below the cut); neg = negative raw eigenvalues (flipped).  The prior Z-solve (Chebyshev count) is set up once at the first build and reused." + ("</p>" if html else ""))
    parts.append(H(2, "Totals"))
    parts.append(T(["item", "value"], totals))
    return "\n\n".join(p for p in parts if p)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("log")
    ap.add_argument("--html")
    ap.add_argument("--md")
    ap.add_argument("--title", default="")
    ap.add_argument("--exclude-instrument", action="store_true", help="subtract the model-error instrument's 4 solves per [MODEL-ERR] line (default: counted)")
    a = ap.parse_args()
    d = parse(a.log, a.exclude_instrument)
    md = render(d, a.title, html=False)
    if a.md:
        open(a.md, "w").write(md + "\n")
    if a.html:
        open(a.html, "w").write(render(d, a.title, html=True) + "\n")
    if not a.md and not a.html:
        sys.stdout.write(md + "\n")
    else:
        print("wrote", a.md or "", a.html or "")


if __name__ == "__main__":
    main()
