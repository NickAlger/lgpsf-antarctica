#!/usr/bin/env python
"""LGPSF and REG iterates at matched wall time (2026-11-02, Nick).  Rows: the LGPSF iterate, the REG iterate, REG minus
LGPSF (log10 basal drag).  Columns: the REG iterates given by --reg-iters, each paired with the LGPSF iterate nearest to it in
wall time (the LGPSF MAP once REG is past the end of the LGPSF run).  Wall time = the start of the iteration, as in F1.

  matched_wall.py --lg-log L/run.log --lg-bank L/beta/beta.petsc --reg-log R/run.log --reg-bank R/beta/beta.petsc \
                  --mesh albmap40_basal.npz --reg-iters 6,9,10,13,35 --jstar <J*> [--out matched_wall.pdf]
"""
import argparse, os, sys
import numpy as np
import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools")); sys.path.insert(0, ROOT); sys.path.insert(0, os.path.join(ROOT, "figures", "locked", "wall_convergence"))
import stamp; stamp.install()
import basalmesh
from plot_beta_iterates import read_vec, stored_to_log10_si
from beta_law import add_law_args, resolve_law
from make_fig import load as load_log      # fig_wall_convergence's log reader: (t, |g|, J) at the start of each iteration


def bank(path, k, n):
    f = "%s.it%02d" % (path, k)
    return f if os.path.exists(f) or k != n else path


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--lg-log", required=True); ap.add_argument("--lg-bank", required=True)
    ap.add_argument("--reg-log", required=True); ap.add_argument("--reg-bank", required=True)
    ap.add_argument("--mesh", default=basalmesh.DEFAULT)
    ap.add_argument("--reg-iters", default="6,9,10,13,35")
    ap.add_argument("--jstar", type=float, required=True, help="J* for the labels (the LGPSF MAP's 17-digit cost)")
    ap.add_argument("--log-range", type=float, nargs=2, default=(8.5, 13.8))
    ap.add_argument("--diff-max", type=float, default=1.0)
    ap.add_argument("--out", default="matched_wall.pdf")
    add_law_args(ap)
    a = ap.parse_args()
    law = resolve_law(a, a.reg_bank)
    L, G = load_log(a.lg_log), load_log(a.reg_log)
    lk, lt, lJ = np.array(L["ks"]), L["pts"][:, 0] / 3600., L["pts"][:, 2]
    gk, gt, gJ = np.array(G["ks"]), G["pts"][:, 0] / 3600., G["pts"][:, 2]
    nl, ng = lk[-1], gk[-1]
    pairs = []
    for k in [int(v) for v in a.reg_iters.split(",")]:
        i = int(np.where(gk == k)[0][0]); j = int(np.argmin(np.abs(lt - gt[i])))
        pairs.append((j, i))
        print("REG k=%2d at %5.2f h (J - J* %.3g)  <->  LGPSF k=%2d at %5.2f h (J - J* %.3g)"
              % (gk[i], gt[i], gJ[i] - a.jstar, lk[j], lt[j], lJ[j] - a.jstar))
    x, y, tri, _ = basalmesh.load(a.mesh)
    f = lambda p, k, n: stored_to_log10_si(read_vec(bank(p, k, n), x.size), *law)
    gap = lambda v: "MAP" if v < 1e-3 else r"$J - J^*$ = %.3g" % v
    nc = len(pairs)
    fig, axs = plt.subplots(3, nc, figsize=(2.9 * nc, 8.7))
    for c, (j, i) in enumerate(pairs):
        bl, bg = f(a.lg_bank, lk[j], nl), f(a.reg_bank, gk[i], ng)
        kw = dict(vmin=a.log_range[0], vmax=a.log_range[1], cmap="viridis", shading="gouraud", rasterized=True)
        pc0 = axs[0, c].tripcolor(tri, bl, **kw)
        axs[0, c].set_title("LGPSF $k=%d$, %.2f h\n(%s)" % (lk[j], lt[j], gap(lJ[j] - a.jstar)), fontsize=8)
        axs[1, c].tripcolor(tri, bg, **kw)
        axs[1, c].set_title("REG $k=%d$, %.2f h\n(%s)" % (gk[i], gt[i], gap(gJ[i] - a.jstar)), fontsize=8)
        d = bg - bl
        pc2 = axs[2, c].tripcolor(tri, d, vmin=-a.diff_max, vmax=a.diff_max, cmap="PuOr_r", shading="gouraud", rasterized=True)
        axs[2, c].set_title(r"REG $-$ LGPSF:  $|d| > 0.1$ dec on %.0f%%" % (100 * (np.abs(d) > 0.1).mean()), fontsize=8)
    for ax in axs.ravel():
        ax.set_aspect("equal"); ax.set_xticks([]); ax.set_yticks([])
        for s in ax.spines.values(): s.set_visible(False)
    fig.subplots_adjust(left=0.01, right=0.92, top=0.93, bottom=0.02, wspace=0.03, hspace=0.2)
    fig.suptitle("LGPSF-GN-FN and REG-GN-FN at matched wall time ($J^*$: the LGPSF MAP)", fontsize=10)
    cb = fig.colorbar(pc0, ax=axs[:2, :].ravel().tolist(), fraction=0.02, pad=0.01)
    cb.set_label(r"$\log_{10}$ basal drag coefficient [Pa s/m]", fontsize=8); cb.ax.tick_params(labelsize=7)
    cb = fig.colorbar(pc2, ax=axs[2, :].tolist(), fraction=0.02, pad=0.01)
    cb.set_label("REG minus LGPSF  [decades]", fontsize=8); cb.ax.tick_params(labelsize=7)
    fig.savefig(a.out, dpi=150); print("wrote", a.out)


if __name__ == "__main__":
    main()
