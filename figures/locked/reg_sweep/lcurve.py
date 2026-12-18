#!/usr/bin/env python3
"""The L-curve of a cold-start regularization sweep, for assessment (dev/PLAN.md, F6): which gammas are
converged, where the unconverged ones still move, and where the corner falls.

  lcurve.py --run 1=<dir> --run 0.316=<dir> ... [--rtol 1e-5] [--out lcurve.pdf] [--note TEXT]
            [--point GAMMA=JD,REG,ITER[,LABEL]]   a run not synced yet, quoted from its queue: the misfit and the
                                                  regularization term of its last cost line (cost units) and its
                                                  iteration; drawn hollow grey, outside the spline (2026-10-14)

A run is CONVERGED when its last gradient norm is below --optim-rtol times the first one (the solver's
own test; tools/diag_tables.py run_status), CAPPED when it finished without that (the Newton iteration
cap), RUNNING when its log has no table foot.  Only converged runs carry the spline and the corner.  An unconverged run is drawn
hollow, with the path of its last iterates behind it, so the direction it still moves in shows.

(a) misfit J_d against the regularization term J_r (without gamma), log-log; a natural cubic spline in
    log10 gamma through the converged points and its maximum-curvature point (Hansen & O'Leary 1993)
(b) J_d against gamma    (c) J_r against gamma    (d) Newton and CG iterations against gamma
Also prints the table of the points and the corner's leave-one-out spread."""
import argparse, os, re, sys
import numpy as np
from scipy.interpolate import CubicSpline
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "..", "tools"))
import diag_tables as dt

INK, MUTED, DATA, ACCENT, WARN = "#1f2937", "#9ca3af", "#1d4ed8", "#b91c1c", "#b45309"


def load(gamma, d, rtol):
    log = os.path.join(d, "run.log")
    p = dt.parse(log, exclude_instrument=True)
    g, c = p["grads"], [x for x in p["costs"] if x]
    # costs: (total, misfit, gamma * J_r) at every accepted iterate
    jd = np.array([x[1] for x in c]); jr = np.array([x[2] for x in c]) / gamma
    status, rel, nit = dt.run_status(p, rtol)
    why = {"iteration cap": "stopped at the iteration cap", "stopped": "stopped unconverged", "running": "running"}.get(status, status)
    ended = dt.job_ended(d) if status == "running" else None
    if ended:                                                    # killed: not "still running"
        status = "stopped"
        why = "ended at the walltime" if ended == "walltime" else "job " + ended
    status = {"iteration cap": "capped", "stopped": "capped"}.get(status, status)
    # CG iterations as T1 / T3 count them: every solve, those redone after a breakdown included
    cg = sum(r["ncg"] for r in dt.build_tables(p, "")[1])
    # the seminorm in the log's own units, (Pa / (km / a))^2: the cost table carries gamma * J_r in code
    # units, a constant factor away; the factor is read off the last printed pair of a finished run
    txt = open(log, errors="replace").read()
    phys = re.findall(r"regul\. component of cost: \(\S+\) \* (\S+)", txt.split("Done optimizing")[0])
    unit = float(phys[-1]) / jr[-1] if (phys and p["foot"] is not None) else None
    return dict(gamma=gamma, dir=d, jd=jd, jr=jr, rel=rel, status=status, why=why, nit=nit, cg=cg, unit=unit)


def corner(t, x, y):
    """max |curvature| of the spline through (y, x) = (log J_r, log J_d) in t = log10 gamma"""
    o = np.argsort(t); t, x, y = t[o], x[o], y[o]
    sx, sy = CubicSpline(t, x, bc_type="natural"), CubicSpline(t, y, bc_type="natural")
    tt = np.linspace(t[0], t[-1], 4001)
    k = (sx(tt, 1) * sy(tt, 2) - sx(tt, 2) * sy(tt, 1)) / (sx(tt, 1) ** 2 + sy(tt, 1) ** 2) ** 1.5
    i = np.argmax(np.abs(k))
    return tt[i], sx, sy, tt


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--run", action="append", required=True, help="GAMMA=<run dir>")
    ap.add_argument("--rtol", type=float, default=1e-5, help="the tolerance of a log that carries no --optim-rtol")
    ap.add_argument("--tail", type=int, default=20, help="iterates of an unconverged run drawn as its path")
    ap.add_argument("--out", default="lcurve.pdf"); ap.add_argument("--note", default="")
    ap.add_argument("--point", action="append", default=[], help="GAMMA=JD,REG,ITER[,LABEL]: a run quoted from the queue (see above)")
    a = ap.parse_args()

    runs = []
    for s in a.run:
        gs, d = s.split("=", 1)
        if os.path.exists(os.path.join(d, "run.log")):
            r = load(float(gs), d, a.rtol)
            if r["rel"] is None or len(r["jd"]) == 0:          # a job in its first minutes: no iterate to draw
                print("gamma %s: %s has no iterate yet, left out" % (gs, d)); continue
            runs.append(r)
    runs.sort(key=lambda r: -r["gamma"])
    unit = np.median([r["unit"] for r in runs if r["unit"]])
    for r in runs:
        r["jr"] = r["jr"] * unit
    conv = [r for r in runs if r["status"] == "converged"]
    rest = [r for r in runs if r["status"] != "converged"]
    pts = []                                                     # runs quoted from the queue, not synced
    for s in a.point:
        gs, v = s.split("=", 1); f = v.split(",", 3)
        pts.append(dict(gamma=float(gs), jd=float(f[0]), jr=float(f[1]) / float(gs) * unit, nit=int(f[2]),
                        label=f[3] if len(f) > 3 else "quoted from the queue"))

    t = np.log10([r["gamma"] for r in conv]); x = np.log10([r["jd"][-1] for r in conv]); y = np.log10([r["jr"][-1] for r in conv])
    tc, sx, sy, tt = corner(t, x, y)
    loo = [10 ** corner(np.delete(t, i), np.delete(x, i), np.delete(y, i))[0] for i in range(1, len(t) - 1)] if len(t) >= 5 else []
    # the same with the capped runs taken at face value (what the corner would be if they moved no further)
    capped = [r for r in rest if r["status"] == "capped"]
    tc_all = None
    if capped:
        allr = conv + capped
        tc_all = corner(np.log10([r["gamma"] for r in allr]), np.log10([r["jd"][-1] for r in allr]),
                        np.log10([r["jr"][-1] for r in allr]))[0]

    fig, axs = plt.subplots(2, 2, figsize=(12.5, 9.5))
    title = "L-curve, cold starts; converged to rel. gradient %.0e: " % a.rtol + ", ".join("%g" % r["gamma"] for r in conv)
    if rest:
        title += "\nnot converged: " + "; ".join("%g (%s, iteration %d, rel. gradient %.1e)"
                                                  % (r["gamma"], r["why"], r["nit"], r["rel"]) for r in rest)
    if pts:
        title += "\nnot synced, quoted from the queue (hollow grey, no path): " + "; ".join(
            "%g (%s, iteration %d)" % (q["gamma"], q["label"], q["nit"]) for q in pts)
    if a.note:
        title = a.note + "\n" + title
    fig.suptitle(title, fontsize=10, color=INK)

    ax = axs[0, 0]
    ax.plot(10 ** sy(tt), 10 ** sx(tt), "-", color=MUTED, lw=1.5, label="spline through the converged points")
    ax.plot([r["jr"][-1] for r in conv], [r["jd"][-1] for r in conv], "o", color=DATA, ms=8, label="converged")
    for r in rest:
        col = WARN if r["status"] == "capped" else MUTED
        n = min(a.tail, len(r["jd"]))
        ax.plot(r["jr"][-n:], r["jd"][-n:], "-", color=col, lw=1, alpha=0.8)
        ax.plot(r["jr"][-1], r["jd"][-1], "o", mfc="white", mec=col, mew=1.8, ms=8,
                label="%s, last %d iterates as a path" % ("stopped unconverged" if r["status"] == "capped" else "still running", n)
                if r is [q for q in rest if q["status"] == r["status"]][0] else None)
    for q in pts:
        ax.plot(q["jr"], q["jd"], "o", mfc="white", mec=MUTED, mew=1.8, ms=8, label="%s (iteration %d)" % (q["label"], q["nit"]))
        ax.annotate("%g" % q["gamma"], (q["jr"], q["jd"]), textcoords="offset points", xytext=(6, -15), fontsize=9, color=INK)
    for r in runs:
        ax.annotate("%g" % r["gamma"], (r["jr"][-1], r["jd"][-1]), textcoords="offset points",
                    xytext=(8, 6) if r["status"] == "converged" else (6, -15), fontsize=9, color=INK)
    ax.plot(10 ** sy(tc), 10 ** sx(tc), "*", color=ACCENT, ms=16, label="max curvature: gamma %.2g" % 10 ** tc)
    ax.set_xscale("log"); ax.set_yscale("log")
    # the running run sits far above the curve early on: keep the window on the curve itself
    lo = min([r["jd"][-1] for r in runs if r["status"] != "running"] + [q["jd"] for q in pts]); hi = max(r["jd"][-1] for r in conv)
    ax.set_ylim(lo / 1.15, hi * 1.25)
    ax.set_xlabel("J_r, regularization term without gamma [(Pa / (km / a))^2]"); ax.set_ylabel("J_d misfit (km^2)")
    ax.set_title("(a) the L-curve", color=INK); ax.legend(fontsize=8, frameon=False, loc="upper center", bbox_to_anchor=(0.53, 1.0))

    sty = dict(converged=dict(color=DATA, mfc=DATA), capped=dict(color=WARN, mfc="white"), running=dict(color=MUTED, mfc="white"))

    def against_gamma(ax, key, ylabel, ttl, logy=True, pkey=None):
        gg = [r["gamma"] for r in conv]
        ax.plot(gg, [key(r) for r in conv], "-", color=DATA, lw=2)
        for r in runs:
            s = sty[r["status"]]
            ax.plot(r["gamma"], key(r), "o", mec=s["color"], mfc=s["mfc"], mew=1.8, ms=7)
        for q in (pts if pkey else []):
            ax.plot(q["gamma"], pkey(q), "o", mec=MUTED, mfc="white", mew=1.8, ms=7)
        ax.set_xscale("log")
        if logy: ax.set_yscale("log")
        ax.set_xlabel("gamma"); ax.set_ylabel(ylabel); ax.set_title(ttl, color=INK); ax.invert_xaxis()

    against_gamma(axs[0, 1], lambda r: r["jd"][-1], "J_d misfit (km^2)", "(b) misfit against gamma (hollow: not converged)", pkey=lambda q: q["jd"])
    axs[0, 1].set_ylim(lo / 1.08, hi * 1.25)
    against_gamma(axs[1, 0], lambda r: r["jr"][-1], "J_r", "(c) regularization term against gamma", pkey=lambda q: q["jr"])
    ax = axs[1, 1]
    against_gamma(ax, lambda r: r["cg"], "iterations (whole solve)", "(d) solver cost against gamma: CG (circles), Newton (squares)", logy=True)
    ax.text(0.02, 0.97, "CG: every solve, those redone after a breakdown included", transform=ax.transAxes, va="top", fontsize=8, color=MUTED)
    for r in runs:
        s = sty[r["status"]]
        ax.plot(r["gamma"], r["nit"], "s", mec=s["color"], mfc=s["mfc"], mew=1.5, ms=6)
    for q in pts:
        ax.plot(q["gamma"], q["nit"], "s", mec=MUTED, mfc="white", mew=1.5, ms=6)
    for a_ in axs.flat:
        a_.grid(True, which="major", color="#e5e7eb", lw=0.8)
        for sp in ("top", "right"): a_.spines[sp].set_visible(False)
    fig.subplots_adjust(left=0.07, right=0.985, bottom=0.06, top=0.885 if a.note else 0.9, hspace=0.26, wspace=0.2)
    fig.savefig(a.out, dpi=140); fig.savefig(os.path.splitext(a.out)[0] + ".png", dpi=140)

    print("%-9s %-9s %6s %5s %9s %12s %12s %12s" % ("gamma", "status", "Newton", "CG", "rel_g", "J_d km^2", "J_r", "reg in cost"))
    for r in runs:
        print("%-9g %-9s %6d %5d %9.1e %12.3f %12.4e %12.3f" % (r["gamma"], r["status"], r["nit"], r["cg"], r["rel"],
                                                                 r["jd"][-1], r["jr"][-1], r["gamma"] * r["jr"][-1] / unit))
    for q in pts:
        print("%-9g %-9s %6d %5s %9s %12.3f %12.4e %12.3f   (%s)" % (q["gamma"], "quoted", q["nit"], "-", "-", q["jd"], q["jr"],
                                                                     q["gamma"] * q["jr"] / unit, q["label"]))
    # how sharp the corner is: the angle the polyline turns through at each interior point, per unit arc
    # length (log-log plane).  A flat maximum means the corner is a region, not a point.
    P = np.array([[np.log10(r["jr"][-1]), np.log10(r["jd"][-1])] for r in runs if r["status"] != "running"])
    G = [r["gamma"] for r in runs if r["status"] != "running"]
    seg = np.diff(P, axis=0); ang = np.degrees(np.arctan2(seg[:, 1], seg[:, 0])); ln = np.hypot(seg[:, 0], seg[:, 1])
    print("slope d log J_d / d log J_r between neighbours: " + ", ".join("%.3f" % (v[1] / v[0]) for v in seg))
    print("turning at interior points (deg, and deg per unit arc length):")
    for i in range(1, len(P) - 1):
        print("  gamma %-9g %5.1f  %6.1f%s" % (G[i], ang[i] - ang[i - 1], (ang[i] - ang[i - 1]) / (0.5 * (ln[i] + ln[i - 1])),
                                             "" if all(r["status"] == "converged" for r in runs if r["gamma"] in G[i - 1:i + 2]) else "   (uses an unconverged point)"))
    print("corner (max |curvature|, converged points): gamma %.3g" % 10 ** tc)
    if loo:
        print("  leave-one-out (interior points dropped in turn): " + ", ".join("%.3g" % v for v in loo))
    if tc_all is not None:
        print("  with the capped runs taken at face value: gamma %.3g" % 10 ** tc_all)
    print("wrote", a.out)


if __name__ == "__main__":
    main()
