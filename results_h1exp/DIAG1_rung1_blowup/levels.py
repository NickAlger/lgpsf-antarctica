#!/usr/bin/env python3
"""Which LG level each row's fit ends on, from the DIAG1 fit dumps (2026-10-05).

  python results_h1exp/DIAG1_rung1_blowup/levels.py [--out levels.png]

The level cap of the mode ladder (10) is not what limits a row: a level with n modes is tried only when
the rung has k >= 2 (n + 4) probes (lgpsf's counting rule; n = (L+1)(L+2)/2), i.e. 10, 14, 20, 28, 38, 50,
64, 80, 98, 118, 140 probes for levels 0..10.  Under the 100-probe cap the top level is 8.  This script
prints, per dumped rung, the share of searched rows at each level and at the top level the rung allows, and
draws where those rows are (share per cell, so the mesh density does not paint the picture)."""
import argparse, os, sys
import numpy as np
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "tools"))
import fitdump

NS = [(L + 1) * (L + 2) // 2 for L in range(11)]
KMIN = [2 * (n + 4) for n in NS]
CASES = (("g1e-2_it11_s16", "gamma 1e-2, iteration 11", (10, 15, 20, 25)), ("g1e-1_it11_s16", "gamma 1e-1, iteration 11", (10, 15, 20)))


def top_level(k):
    return max(L for L in range(11) if KMIN[L] <= k)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--out", default="levels.png"); ap.add_argument("--cell", type=float, default=60.0, help="km")
    a = ap.parse_args()
    res = {}
    for case, name, ks in CASES:
        for k in ks:
            _, d, modes = fitdump.load(os.path.join(HERE, case, "fitdump", "fit"), k=k)
            lev = {sid: max(2 * p + l for p, l, m in ms) for sid, ms in modes.items()}
            L = np.array([lev.get(s, -1) for s in d["mode_set"]]); st = d["status"].astype(int)
            fit = d["has_model"] & (st == 0); base = d["has_model"] & (st == 2); top = top_level(k)
            c = np.bincount(L[fit], minlength=top + 1)
            print("%-24s k=%2d  searched rows %d (%.1f%%), baseline %.1f%%; top level %d; shares: %s"
                  % (name, k, fit.sum(), 100 * fit.mean(), 100 * base.mean(), top, "  ".join("L%d %.1f%%" % (i, 100 * v / fit.sum()) for i, v in enumerate(c))))
            res[(case, k)] = dict(x=d["x"], y=d["y"], L=L, fit=fit, top=top)
    fig, axs = plt.subplots(1, 3, figsize=(19, 6.2))
    ex = np.arange(-2700, 2700 + a.cell, a.cell); ey = np.arange(-2400, 2400 + a.cell, a.cell)
    for ax, (case, name, ks) in zip(axs[:2], CASES):
        d = res[(case, ks[-1])]
        sc = 1e-3 if np.abs(d["x"]).max() > 1e5 else 1.0
        x, y = d["x"] * sc, d["y"] * sc
        top = d["fit"] & (d["L"] == d["top"])
        nf = np.histogram2d(x[d["fit"]], y[d["fit"]], bins=(ex, ey))[0]; nt = np.histogram2d(x[top], y[top], bins=(ex, ey))[0]
        pc = ax.pcolormesh(ex, ey, np.where(nf >= 2, nt / np.maximum(nf, 1), np.nan).T, vmin=0, vmax=1, cmap="magma_r", rasterized=True)
        ax.set_aspect("equal"); ax.set_xticks([]); ax.set_yticks([])
        for s in ax.spines.values(): s.set_visible(False)
        ax.set_title("%s, final rung (%d probes)\nshare of searched rows at level %d, the top level this rung allows"
                     % (name, ks[-1], d["top"]), fontsize=10)
        dens = nf[nf >= 2]; fr = (nt / np.maximum(nf, 1))[nf >= 2]; cls = np.digitize(dens, np.quantile(dens, [0.25, 0.5, 0.75]))
        print("%-24s share at the top level, cells by node count (sparse -> dense quartile): %s"
              % (name, ", ".join("%.0f%%" % (100 * np.average(fr[cls == q], weights=dens[cls == q])) for q in range(4))))
    fig.colorbar(pc, ax=list(axs[:2]), location="bottom", shrink=0.4, fraction=0.04, pad=0.02).set_label("share at the top level (%g km cells)" % a.cell)
    ax = axs[2]; case, name, ks = CASES[0]
    for lv, col in zip((0, 1, 2), ("#a5b4fc", "#3b82f6", "#b91c1c")):
        ax.plot(ks, [100 * (res[(case, k)]["fit"] & (res[(case, k)]["L"] == lv)).sum() / res[(case, k)]["fit"].sum() for k in ks],
                "o-", color=col, lw=2, label="level %d (%d modes)" % (lv, NS[lv]))
    for k in ks:
        ax.annotate("top %d" % res[(case, k)]["top"], (k, 103), ha="center", fontsize=9, color="#6b7280")
    ax.set_ylim(0, 110); ax.set_xticks(ks); ax.set_xlabel("probes at the rung"); ax.set_ylabel("% of searched rows")
    ax.set_title("%s: winning level against the rung" % name, fontsize=10); ax.legend(frameon=False, loc="center right"); ax.grid(True, color="#e5e7eb")
    for s in ("top", "right"): ax.spines[s].set_visible(False)
    fig.savefig(a.out, dpi=140, bbox_inches="tight")
    print("wrote", a.out)


if __name__ == "__main__":
    main()
