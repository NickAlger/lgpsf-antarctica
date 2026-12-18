#!/usr/bin/env python
"""M1: the a-priori ellipsoids of the row fit, qualitatively (2026-11-03, Nick): three fields of 1-sigma ellipses over the
basal drag at which they are computed, in the Pine Island 600 km box of the mesh figure.  All three are the standard
deviations of the same thing, the misfit Hessian's impulse response (2026-12-16, Nick; before, (a) was the velocity
response and (c) the frame Sf of the LG modes, which is narrower than the response the modes add up to).

  (a) the length-scale formula: sqrt2 ell along the flow, ell / sqrt2 across, ell = sqrt(4 H eta / beta), centred at the node (ell and ell / 2
      are the velocity response's; the Hessian applies it twice, so the variances double)
  (b) the screened-Poisson surrogate as the fit receives it: the selected (hessian) kernel's moments -- centre the
      surrogate MEAN (mux1, muy1), covariance Sxx_s .. floored at 0.25 x the node mass; a flagged row (V1 = 0) the
      isotropic fallback 2 ell^2 I at the node, ell as production caps it (dashed)
  (c) the fitted impulse responses at N probes (the closest thing to a ground truth): mean and covariance of the positive
      part of the fitted row at the mesh nodes (the kernel on its deployed support, plus the spike), degenerate rows left out (dev/PLAN.md M1: status 0, finite, major <= the window radius, minor >=
      0.1 sqrt(m1)) and rows without an LG model
No quantitative error measure (Nick: the reader judges the behaviour).  Glyphs at the nodes nearest a GRID-km lattice.

  make_fig.py --apriori <a-priori dump prefix ..._b1_> --bank <beta.petsc of the MAP> --fitdump <LGH_FIT_DUMP prefix> --k N
              [--mesh basal.npz] [--grid 40] [--out apriori]
Writes <out>.tikz (pgfplots; ellipses and node dots in TikZ) and <out>_beta.png (the drag over the box, used by all three
panels).  Width \\apfigwidth (default \\linewidth, sized for JCP's 390 pt); the PNG in \\apfigdir.
(The 2026-09 prototype -- formula with the calibration and flow stretch of tags C-F, error maps -- is in git history.)
"""
import argparse, importlib.util, os, sys
import numpy as np
from scipy.spatial import cKDTree
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import basalmesh, petsc_vec, fitdump as fd, tikzfile
from plot_beta_iterates import stored_to_log10_si
from beta_law import add_law_args, resolve_law
_spec = importlib.util.spec_from_file_location("map_paper", os.path.join(ROOT, "figures", "locked", "map", "make_fig.py"))
mp = importlib.util.module_from_spec(_spec); _spec.loader.exec_module(mp)      # raster / colormap / logbar, LOGB (the MAP figure's)

BOX = (-1950., -1350., -560., 40.)        # the mesh figure's 600 km box at Pine Island
FLOOR, TAU_W = 0.25, 4.0                  # production: --apriori-floor (x the node mass), the window inflation (tags H-M)


def sym(a, b, c):
    return np.array([[a, b], [b, c]])


def response_moments(d, modes, i, x, y, mass, tree):
    """mean and covariance of the positive part of fit row i, as a density at the mesh nodes; None if it has under 3 positive nodes"""
    j = np.array(tree.query_ball_point(d["mu"][i], TAU_W * np.linalg.norm(d["L"][i], 2)), dtype=int)     # the kernel's support
    v = fd.kernel(d, modes, i, x[j], y[j]); v[j == d["gid"][i]] += d["s"][i] / d["m1"][i]
    w = np.clip(v, 0, None) * mass[j]
    if (w > 0).sum() < 3:
        return None
    X = np.c_[x[j], y[j]]; mu = w @ X / w.sum(); D = X - mu
    return tuple(mu), (D * w[:, None]).T @ D / w.sum()


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--apriori", required=True); ap.add_argument("--bank", required=True)
    ap.add_argument("--fitdump", required=True); ap.add_argument("--k", type=int, required=True)
    ap.add_argument("--mesh", default=basalmesh.DEFAULT); ap.add_argument("--grid", type=float, default=40.0)
    ap.add_argument("--px", type=int, default=1400, help="pixels across the box in the drag PNG")
    ap.add_argument("--out", default="apriori")
    add_law_args(ap)
    a = ap.parse_args()
    v = lambda n: petsc_vec.read_vec(a.apriori + n + ".petsc")
    x, y, H, eta, b, ell, ux, uy, mass = (v(n) for n in ["x", "y", "H", "eta", "bcoef", "ell", "ux", "uy", "mass"])
    V1, mx, my, Sxx, Sxy, Syy = (v(n) for n in ["V1", "mux1", "muy1", "Sxx_s", "Sxy_s", "Syy_s"])
    lf = np.sqrt(4 * H * eta / b)                                            # the formula, uncapped
    capped = ell < 0.999 * np.nanmax(ell)
    assert np.allclose(ell[capped], lf[capped], rtol=1e-9), "the dump's ell is not sqrt(4 H eta / b): units changed?"
    xm, ym, tri, _ = basalmesh.load(a.mesh)
    assert xm.size == x.size and np.allclose(xm, x) and np.allclose(ym, y), "mesh and a-priori dump disagree"
    lb = stored_to_log10_si(petsc_vec.read_vec(a.bank), *resolve_law(a, a.bank))
    _, d, modes = fd.load(a.fitdump, k=a.k, resolve=False)
    Sf, Sp = d["Sf"], d["Sp"]
    fin = np.isfinite(Sf).all(1) & np.isfinite(Sp).all(1)
    lam = np.full((len(Sf), 2), np.nan); lamp = np.full((len(Sf), 2), np.nan)
    lam[fin] = np.linalg.eigvalsh(np.stack([sym(*s) for s in Sf[fin]])); lamp[fin] = np.linalg.eigvalsh(np.stack([sym(*s) for s in Sp[fin]]))
    good = (d["has_model"] & (d["status"] == 0) & fin & (lam[:, 0] > 0)
            & (np.sqrt(lam[:, 1]) <= TAU_W * np.sqrt(lamp[:, 1])) & (np.sqrt(lam[:, 0]) >= 0.1 * np.sqrt(d["m1"])))
    fit_of = np.full(x.size, -1); fit_of[d["gid"]] = np.arange(len(d["gid"]))
    print("fit rows %d: with an LG model %d, kept %d (degenerate or without a model: %d)"
          % (len(Sf), d["has_model"].sum(), good.sum(), len(Sf) - good.sum()))

    gx, gy = np.meshgrid(np.arange(BOX[0] + a.grid / 2, BOX[1], a.grid), np.arange(BOX[2] + a.grid / 2, BOX[3], a.grid))
    tree = cKDTree(np.c_[x, y])
    dist, nodes = tree.query(np.c_[gx.ravel(), gy.ravel()])
    nodes = np.unique(nodes[dist < a.grid / 3])
    G = [[], [], []]                                                         # (node, centre, covariance, dashed)
    for j in nodes:
        s = np.hypot(ux[j], uy[j]); t = np.array([ux[j], uy[j]]) / s if s > 0 else np.array([1.0, 0.0]); n_ = np.array([-t[1], t[0]])
        G[0].append((j, (x[j], y[j]), 2 * lf[j] ** 2 * np.outer(t, t) + lf[j] ** 2 / 2 * np.outer(n_, n_), False))
        if V1[j] == 0:
            G[1].append((j, (x[j], y[j]), 2 * ell[j] ** 2 * np.eye(2), True))
        else:
            w, Q = np.linalg.eigh(sym(Sxx[j], Sxy[j], Syy[j])); w = np.maximum(w, FLOOR * mass[j])
            G[1].append((j, (mx[j], my[j]), Q @ np.diag(w) @ Q.T, False))
        i = fit_of[j]
        m = response_moments(d, modes, i, x, y, mass, tree) if i >= 0 and good[i] else None
        if m is not None:
            G[2].append((j, m[0], m[1], False))
    print("lattice %g km: %d nodes; glyphs formula %d, surrogate %d (%d flagged), fitted %d"
          % (a.grid, len(nodes), len(G[0]), len(G[1]), sum(g[3] for g in G[1]), len(G[2])))

    png = a.out + "_beta.png"
    mp.raster(png, tri, lb, BOX, a.px, vmin=mp.LOGB[0], vmax=mp.LOGB[1], cmap="viridis")
    titles = [r"Length-scale formula", r"Screened Poisson", r"Fitted, $\nprobe = %d$" % a.k]
    L = [r"% fig_apriori (M1): generated by figures/locked/apriori/make_fig.py; do not edit by hand.",
         r"% Needs \usepackage{pgfplots} \pgfplotsset{compat=1.16}; " + os.path.basename(png) + r" in \apfigdir.",
         r"\providecommand{\apfigwidth}{\linewidth}\providecommand{\apfigdir}{}",
         r"\pgfmathsetlengthmacro{\apW}{\apfigwidth}",
         r"\pgfmathsetlengthmacro{\apgap}{0.012*\apW}",
         r"\pgfmathsetlengthmacro{\appanel}{(\apW - 2*\apgap) / 3}",
         r"\begin{tikzpicture}", mp.colormap("apdrag", "viridis")]
    for k in range(3):
        at = "" if k == 0 else r"at={(p%d.south east)}, anchor=south west, xshift=\apgap, " % (k - 1)
        bar = ""
        if k == 1:
            bar = (r", colormap name=apdrag, point meta min=%.4f, point meta max=%.4f, colorbar horizontal, colorbar style={"
                   r"at={(0.5,-0.06)}, anchor=north, width=1.6*\appanel, height=0.12cm, tick label style={font=\scriptsize}, "
                   r"xlabel={\scriptsize basal friction [Pa s/m]}, xlabel style={yshift=0.8ex}, %s}"
                   % (mp.LOGB[0], mp.LOGB[1], mp.logbar(*mp.LOGB, minors=False, ax="x")))
        L += [r"\begin{axis}[name=p%d, %sscale only axis, width=\appanel, height=\appanel, xmin=%.1f, xmax=%.1f, ymin=%.1f, ymax=%.1f, "
              r"xtick=\empty, ytick=\empty, axis line style={line width=0.4pt}, title={%s}, title style={font=\footnotesize, yshift=-1ex, text height=1.9ex, text depth=0.5ex}%s]"
              % (k, at, BOX[0], BOX[1], BOX[2], BOX[3], titles[k], bar),
              r"\addplot graphics[xmin=%.1f, xmax=%.1f, ymin=%.1f, ymax=%.1f] {\apfigdir %s};" % (BOX + (os.path.basename(png),))]
        for j, c, S, dashed in G[k]:
            w, Q = np.linalg.eigh(S); ang = np.degrees(np.arctan2(Q[1, 1], Q[0, 1]))
            L.append(tikzfile.ellipse_plot("white, line width=0.5pt" + (", dash pattern=on 1.4pt off 0.9pt" if dashed else ""),
                                           c[0], c[1], np.sqrt(w[1]), np.sqrt(w[0]), ang))   # data coordinates: safe in any pgfplots
        L.append(r"\fill[white] " + " ".join(r"(axis cs:%.2f,%.2f) circle[radius=0.45pt]" % (x[j], y[j]) for j, *_ in G[k]) + ";")
        L.append(r"\end{axis}")
    L.append(r"\end{tikzpicture}")
    tikzfile.write(a.out + ".tikz", L)
    print("wrote", a.out + ".tikz", "and", png)


if __name__ == "__main__":
    main()
