#!/usr/bin/env python3
"""Can the sweep runs that are not converged yet move the L-curve's corner?  (2026-10-05; dev/PLAN.md, F6.)

  corner_checks.py --run 1=<dir> ... [--uobs <field-dump prefix>]      (the same --run list as lcurve.py)

Prints, from the logs alone:
 1. calibration: how far each CONVERGED run was from its final (misfit, J_r) when its relative gradient
    first fell to the level the unconverged runs stopped at;
 2. how far the first unconverged point would have to move for the turning at its converged neighbour to
    reach the turning at the corner;
 3. a Monte Carlo over where the unconverged points may end, keeping only draws that a sweep of minimizers
    can produce: for gamma_a > gamma_b, gamma_b dJ_r <= J_d(a) - J_d(b) <= gamma_a dJ_r (each point is
    optimal for its own gamma), and a run's converged cost is not above the cost of its last iterate;
 4. with --uobs: the discrepancy-principle cross-check, the misfit expected if the data error were a
    fraction of the observed speed, under the solver's weight 1 / (|d|^2 + eps).
The corner measure of 2 and 3 is the angle the L-curve's polyline turns through at a point per unit arc
length (log-log plane); the spline corner of lcurve.py is reported beside it."""
import argparse, glob, os, re, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE); sys.path.insert(0, os.path.join(HERE, "..", "..", "..", "tools"))
import lcurve, basalmesh
import diag_tables as dt


def turning(JD, JR):
    P = np.c_[np.log10(JR), np.log10(JD)]; seg = np.diff(P, axis=0)
    ang = np.degrees(np.arctan2(seg[:, 1], seg[:, 0])); ln = np.hypot(seg[:, 0], seg[:, 1])
    return np.array([(ang[i] - ang[i - 1]) / (0.5 * (ln[i] + ln[i - 1])) for i in range(1, len(P) - 1)])


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--run", action="append", required=True); ap.add_argument("--rtol", type=float, default=1e-5)
    ap.add_argument("--draws", type=int, default=4000); ap.add_argument("--uobs", default=None)
    ap.add_argument("--eps", type=float, default=1e-9, help="scale-misfit-eps, (m/s)^2")
    a = ap.parse_args()
    runs = []
    for s in a.run:
        g, d = s.split("=", 1)
        if os.path.exists(os.path.join(d, "run.log")):
            runs.append(lcurve.load(float(g), d, a.rtol))
    runs = sorted([r for r in runs if r["status"] != "running"], key=lambda r: -r["gamma"])
    G = np.array([r["gamma"] for r in runs]); JD = np.array([r["jd"][-1] for r in runs]); JR = np.array([r["jr"][-1] for r in runs])
    open_ = [k for k, r in enumerate(runs) if r["status"] != "converged"]
    conv = [k for k, r in enumerate(runs) if r["status"] == "converged"]
    t0 = turning(JD, JR); ic = int(np.argmax(t0[:max(conv) - 1])) + 1          # the corner among points with converged neighbours
    print("turning per unit arc length: " + ", ".join("%g: %.1f" % (G[k + 1], v) for k, v in enumerate(t0)))
    print("corner by that measure, converged neighbours only: gamma %g (%.1f)" % (G[ic], t0[ic - 1]))

    print("\n1. distance from the final point at the first iterate with rel_g <= level (misfit, J_r)")
    levels = sorted({float("%.2g" % runs[k]["rel"]) for k in open_}, reverse=True)
    for k in conv:
        p = dt.parse(os.path.join(runs[k]["dir"], "run.log"), exclude_instrument=True)
        gr = np.array(p["grads"]) / p["grads"][0]; c = [x for x in p["costs"] if x]
        row = []
        for lev in levels:
            i = next(j for j in range(len(gr)) if gr[j] <= lev)
            row.append("<= %.2g at it %2d: %+.2f%% / %+.2f%%" % (lev, i, 100 * (c[i][1] / c[-1][1] - 1), 100 * (c[i][2] / c[-1][2] - 1)))
        print("   gamma %-8g %s" % (G[k], " | ".join(row)))
    if not open_:
        print("\nevery run is converged: nothing can move."); return

    k1 = open_[0]
    print("\n2. gamma %g (rel_g %.1e): the turning at gamma %g reaches the corner's only if its misfit ends at" % (G[k1], runs[k1]["rel"], G[k1 - 1]))
    for dJr in (0.0, 0.05):
        for f in np.arange(0.90, 1.1001, 0.001):
            JD2 = JD.copy(); JR2 = JR.copy(); JD2[k1] *= f; JR2[k1] *= 1 + dJr
            if turning(JD2, JR2)[k1 - 2] >= t0[ic - 1]:
                print("   >= %.1f (%+.1f%% from its last iterate) with J_r %+.0f%%" % (JD2[k1], 100 * (f - 1), 100 * dJr)); break
    last = [x for x in dt.parse(os.path.join(runs[k1]["dir"], "run.log"), exclude_instrument=True)["costs"] if x]
    n = min(20, len(last) - 1)
    print("   its last %d iterations moved the misfit %+.2f%% and gamma J_r %+.2f%%" % (n, 100 * (last[-1][1] / last[-1 - n][1] - 1), 100 * (last[-1][2] / last[-1 - n][2] - 1)))

    Jcap = {k: JD[k] + G[k] * JR[k] for k in open_}

    def consistent(JD2, JR2):
        for b in open_:
            for a_ in range(b):
                dJr = JR2[b] - JR2[a_]; dJd = JD2[a_] - JD2[b]
                if dJr <= 0 or dJd < G[b] * dJr or dJd > G[a_] * dJr:
                    return False
        return all(JD2[k] + G[k] * JR2[k] <= Jcap[k] * (1 + 1e-12) for k in open_)
    print("\n3. Monte Carlo, consistent draws only (the last iterates themselves are consistent: %s)" % consistent(JD, JR))
    for name, scale in (("calibrated", 1.0), ("generous (3x)", 3.0)):
        rng = np.random.default_rng(1); rec = []; tried = 0
        while len(rec) < a.draws and tried < 500 * a.draws:
            tried += 1
            JD2 = JD.copy(); JR2 = JR.copy(); d1 = None
            for j, k in enumerate(open_):
                # the further from converged, the wider: misfit down by up to 1% (first) / 3.3% (later), J_r up by up to 2% / 8%
                dm, dr = ((0.01, 0.02) if j == 0 else (0.033, 0.08))
                x = rng.uniform(0, dm * scale); JD2[k] *= 1 - x; JR2[k] *= 1 + rng.uniform(-0.01 * scale, dr * scale)
                d1 = x if j == 0 else d1
            if not consistent(JD2, JR2): continue
            t = turning(JD2, JR2)
            rec.append((d1, G[1:-1][np.argmax(t)], 10 ** lcurve.corner(np.log10(G), np.log10(JD2), np.log10(JR2))[0]))
        rec = np.array(rec)
        print("   %-14s %d draws of %d tried" % (name, len(rec), tried))
        print("      turning-angle corner: " + ", ".join("gamma %g in %.1f%%" % (v, 100 * np.mean(rec[:, 1] == v)) for v in sorted(set(rec[:, 1]), reverse=True)))
        off = rec[:, 1] != G[ic]
        if off.any():
            print("      it leaves gamma %g only when the misfit at gamma %g ends at least %.1f%% lower (median %.1f%%)" % (G[ic], G[k1], 100 * rec[off, 0].min(), 100 * np.median(rec[off, 0])))
        print("      spline corner (lcurve.py's rule): within a factor 2 of gamma %g in %.1f%%; min %.2g, max %.2g"
              % (G[ic], 100 * np.mean((rec[:, 2] > G[ic] / 2) & (rec[:, 2] < G[ic] * 2)), rec[:, 2].min(), rec[:, 2].max()))

    if a.uobs:
        from scipy.spatial import cKDTree
        x, y, tri, _ = basalmesh.load()
        files = sorted(glob.glob(a.uobs + "_surf.rank*"), key=lambda f: int(re.search(r"rank(\d+)$", f).group(1)))
        s = np.vstack([np.loadtxt(f) for f in files]); idx = cKDTree(s[:, :2]).query(np.c_[x, y])[1]
        d2 = s[idx, 3] ** 2 + s[idx, 4] ** 2                                     # (km/a)^2
        t = tri.triangles
        A = 0.5 * np.abs((x[t[:, 1]] - x[t[:, 0]]) * (y[t[:, 2]] - y[t[:, 0]]) - (x[t[:, 2]] - x[t[:, 0]]) * (y[t[:, 1]] - y[t[:, 0]]))
        w = np.zeros(x.size); np.add.at(w, t.ravel(), np.repeat(A / 3.0, 3))
        eps = a.eps / (1000.0 / 31557600.0) ** 2
        m = np.average(d2 / (d2 + eps), weights=w)
        print("\n4. discrepancy principle.  Observed speed: area mean %.1f m/a, area RMS %.1f m/a; eps = (%.2f km/a)^2"
              % (1e3 * np.average(np.sqrt(d2), weights=w), 1e3 * np.sqrt(np.average(d2, weights=w)), np.sqrt(eps)))
        print("   misfit per unit area, J_d / area = 0.5 <|u - d|^2 / (|d|^2 + eps)>, if the error is a fraction f of the speed:")
        print("   " + ", ".join("f = %g: %.2e" % (f, 0.5 * f * f * m) for f in (0.05, 0.1, 0.2)) + "   (twice that if each component carries f)")
        area = w.sum()
        print("   the sweep (area %.3e km^2 here): " % area + ", ".join("%g: %.2e" % (G[k], JD[k] / area) for k in range(len(G))))
        print("   as an RMS velocity error: " + ", ".join("%g: %.1f m/a" % (G[k], 1e3 * np.sqrt(2 * JD[k] / area * eps)) for k in range(len(G))))


if __name__ == "__main__":
    main()
