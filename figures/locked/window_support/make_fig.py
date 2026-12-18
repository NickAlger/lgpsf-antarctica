#!/usr/bin/env python
"""M5: one row's window, its fit batch, and its stored entries -- a computed schematic.

Three panels, one node rho, one geometry (docs/pencil/operator_fit.tex, Secs. 3, 4, 6):
(a) the window  W = {j : |x_j - x_rho| <= tau_w sqrt(lambda_max(Sigma0))}, a ball sized by the
    a-priori ellipsoid Sigma0 (tau_w = 4 since tag H; 3.5 in tag G; 5 before, on a 4x smaller Sigma0);
(b) the fit batch: above 250 window nodes (3000 through tag G) the row is fitted on graded cells (Algorithm
    "coarsen_window": a quadtree in window coordinates, a box is a cell once its diagonal is
    <= eps_c x its distance from the node; rho and the farthest node stay single);
(c) the stored entries  D = W  intersected with  {j : |L^-1 (x_j - mu)| <= tau_a}, tau_a = 4 (6 through tag G),
    L L^T the FITTED ellipsoid, mu its centre (drawn at the node: a circle entry's; an a-priori entry's is the
    surrogate mean since tag H).
2026-11-02: production values of tags H-M (docs/pencil/operator_fit.tex); the art a PNG and one self-contained
window_support.tikz (the overlay template window_support_overlay.tex with the coordinates written in), for the paper.

What is computed and what is chosen: the node sets (W, the cells, D) come from the algorithms
as documented, on a synthetic warped quadrilateral mesh; the two ellipsoids are chosen for the
picture, not fitted (the fitted one rotated against and longer than the a-priori one, narrow
enough that both the window and the 4-sigma contour cut the support).  tau_w, tau_a and EPS_C are
the production values.

The art carries NO text.  Titles and labels are typeset by LaTeX in window_support_tikz.tex (a
TikZ overlay, so they take the paper's fonts and notation); this script writes the art and the
overlay's coordinates (per-panel frames, leader targets, the counts quoted in the titles).

    make_fig.py                 writes window_support_art.png and window_support.tikz
    make_fig.py --check-lgpsf   also asserts that the cells equal lgpsf.coarsen_window's
                                (needs the lgpsf Python module on PYTHONPATH)
"""
import argparse, os, sys
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "tools"))
import tikzfile   # .tikz writes without stray spaces
import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.collections import LineCollection
from matplotlib.patches import Circle, Ellipse, Rectangle

TAU_W, TAU_A = 4.0, 4.0                  # production (tags H-M): window inflation, assembly cut
EPS_C = 0.3                              # production (tags H-M) grading ratio
PRIOR_AXES, PRIOR_ANGLE = (1.0 * 2 ** 0.5, 0.5 * 2 ** 0.5), 15.0   # a-priori 1-sigma semi-axes (tag G: the surrogate's own moment, sqrt 2 wider than tag F's calibrated one; the 3.5-sigma window is tag F's 5-sigma one), orientation (deg)
FIT_AXES, FIT_ANGLE = (1.60, 0.42), 52.0       # fitted 1-sigma semi-axes (major 1.15 at tau_a 6; 1.60 so that the window still cuts the 4-sigma contour), orientation (deg)
R_OVER_H = 31.6                          # window radius in mesh spacings (just above 3000 nodes)
HALF = 1.50                              # panel half-width in window radii

INK, MUTED, FAINT = "#1a1a1a", "#8a8a8a", "#d4d4d4"
C_PRIOR, C_FIT = "#0072B2", "#D55E00"    # Okabe-Ito blue / vermillion


def covariance(axes, angle):
    c, s = np.cos(np.radians(angle)), np.sin(np.radians(angle))
    Q = np.array([[c, -s], [s, c]])
    return Q @ np.diag(np.square(axes)) @ Q.T


def mesh(R):
    """A warped structured quadrilateral mesh with a node at the origin: nodes (n, 2), lumped
    masses (the warp's Jacobian times h^2), and the edges as node-index pairs."""
    h = R / R_OVER_H
    n1 = int(np.ceil(1.25 * HALF * R / h))
    idx = np.arange(-n1, n1 + 1)
    I, J = np.meshgrid(idx, idx, indexing="ij")
    X, Y = I * h, J * h
    a, lam = 1.1 * h, 17.0 * h; k = 2 * np.pi / lam      # displacement is zero at the origin
    x = X + a * np.sin(k * Y) + 0.5 * a * np.sin(0.6 * k * X)
    y = Y + a * np.sin(0.8 * k * X) - 0.5 * a * np.sin(0.7 * k * Y)
    jac = ((1 + 0.3 * a * k * np.cos(0.6 * k * X)) * (1 - 0.35 * a * k * np.cos(0.7 * k * Y))
           - (a * k * np.cos(k * Y)) * (0.8 * a * k * np.cos(0.8 * k * X)))
    num = np.arange(I.size).reshape(I.shape)
    edges = np.vstack([np.c_[num[:-1, :].ravel(), num[1:, :].ravel()],
                       np.c_[num[:, :-1].ravel(), num[:, 1:].ravel()]])
    return np.c_[x.ravel(), y.ravel()], (jac * h * h).ravel(), edges


def coarsen_window(x, m, centre, Lw, eps, protected):
    """operator_fit.tex, Algorithm "Graded coarsening of a window".  x (K, 2) window points in
    ascending index order, m (K,) masses.  Returns cell_of (K,), the leaf boxes (lo, hi) in
    window coordinates, and the cells' centroids and masses, cells ordered by their smallest
    member."""
    K = len(x)
    far = int(np.argmax(np.linalg.norm(x - centre, axis=1)))        # ties: the smallest index
    prot = set(protected) | {far}
    u = np.linalg.solve(Lw, (x - centre).T).T
    lo0, hi0 = u.min(axis=0), u.max(axis=0)
    d_root = np.linalg.norm(hi0 - lo0)
    stack, leaves = [(lo0, hi0, np.arange(K), 0)], []
    while stack:
        lo, hi, M, depth = stack.pop()
        diag = np.linalg.norm(hi - lo)
        dist = np.linalg.norm(np.maximum(0.0, np.maximum(lo, -hi)))  # origin to the box
        if len(M) <= 1 or diag <= 1e-12 * d_root or depth > 60:
            leaves.append((lo, hi, M)); continue
        if not prot.intersection(M.tolist()) and diag <= eps * dist:
            leaves.append((lo, hi, M)); continue
        mid = 0.5 * (lo + hi)
        code = (u[M, 0] >= mid[0]).astype(int) + 2 * (u[M, 1] >= mid[1]).astype(int)
        for c in range(4):
            Mc = M[code == c]
            if len(Mc):
                clo = np.where([c & 1, c & 2], mid, lo); chi = np.where([c & 1, c & 2], hi, mid)
                stack.append((clo, chi, Mc, depth + 1))
    leaves.sort(key=lambda t: t[2].min())
    cell_of = np.empty(K, dtype=int)
    cen, mass = np.empty((len(leaves), 2)), np.empty(len(leaves))
    for c, (_, _, M) in enumerate(leaves):
        cell_of[M] = c; mass[c] = m[M].sum(); cen[c] = (m[M, None] * x[M]).sum(axis=0) / mass[c]
    return cell_of, leaves, cen, mass, far


def ellipse(ax, S, scale, **kw):
    lam, Q = np.linalg.eigh(S)
    ang = np.degrees(np.arctan2(Q[1, 1], Q[0, 1]))
    e = Ellipse((0, 0), 2 * scale * np.sqrt(lam[1]), 2 * scale * np.sqrt(lam[0]), angle=ang, **kw)
    ax.add_patch(e); return e


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default="window_support")
    ap.add_argument("--check-lgpsf", action="store_true")
    args = ap.parse_args()

    S0, Sf = covariance(PRIOR_AXES, PRIOR_ANGLE), covariance(FIT_AXES, FIT_ANGLE)
    R = TAU_W * np.sqrt(np.linalg.eigvalsh(S0)[1])                   # window radius
    x, m, edges = mesh(R)
    rho = int(np.argmin(np.linalg.norm(x, axis=1))); centre = x[rho]
    assert np.allclose(centre, 0.0)
    r = np.linalg.norm(x - centre, axis=1)
    W = np.flatnonzero(r <= R)                                       # ascending
    cell_of, leaves, cen, cmass, far = coarsen_window(x[W], m[W], centre, R * np.eye(2), EPS_C,
                                                      [int(np.searchsorted(W, rho))])
    uf = np.linalg.solve(np.linalg.cholesky(Sf), (x - centre).T).T
    in_fit = np.einsum("ij,ij->i", uf, uf) <= TAU_A ** 2
    D = W[in_fit[W]]                                                 # stored entries
    sizes = np.bincount(cell_of)
    print("window radius %.2f = %.1f mesh spacings; |W| = %d nodes; %d cells (eps_c = %g): "
          "%d single nodes, largest cell %d nodes; |D| = %d (%.0f%% of the window)"
          % (R, R_OVER_H, len(W), len(leaves), EPS_C, (sizes == 1).sum(), sizes.max(), len(D),
             100.0 * len(D) / len(W)))

    if args.check_lgpsf:
        import lgpsf
        frame = lgpsf.make_frame(centre, R * np.eye(2))
        z = np.zeros((1, len(W)))
        cw = lgpsf.coarsen_window(np.ascontiguousarray(x[W].T), m[W], z,
                                  [int(np.searchsorted(W, rho))], centre, frame, EPS_C)
        ref = np.asarray(cw.cell_of)
        assert len(set(zip(cell_of.tolist(), ref.tolist()))) == len(leaves) == len(set(ref.tolist())), \
            "cells differ from lgpsf.coarsen_window"
        assert np.allclose(np.asarray(cw.x).T, cen, rtol=0, atol=1e-12) and np.allclose(cw.m2, cmass)
        print("cells, centroids and masses equal lgpsf.coarsen_window's (%d cells)" % len(leaves))

    lim = HALF * R
    pw, gap, mar = 3.414, 0.171, 0.03                                 # panel, gap, margin (inches)
    FW, FH = 3 * pw + 2 * gap + 2 * mar, pw + 2 * mar
    fig = plt.figure(figsize=(FW, FH))
    axes = [fig.add_axes([(mar + i * (pw + gap)) / FW, mar / FH, pw / FW, pw / FH]) for i in range(3)]
    seg = x[edges]
    inW = np.zeros(len(x), bool); inW[W] = True
    inD = np.zeros(len(x), bool); inD[D] = True
    both = inW[edges].all(axis=1)
    for ax in axes:
        ax.set_xlim(-lim, lim); ax.set_ylim(-lim, lim); ax.set_aspect("equal")
        ax.set_xticks([]); ax.set_yticks([])
        for sp in ax.spines.values(): sp.set_edgecolor(FAINT); sp.set_linewidth(0.8)
        ax.add_collection(LineCollection(seg[~both], colors="#ececec", linewidths=0.35, zorder=1))
        ax.scatter(x[~inW, 0], x[~inW, 1], s=0.9, c=FAINT, lw=0, zorder=2)

    # (a) the window: a ball sized by the a-priori ellipsoid
    ax = axes[0]
    ax.add_collection(LineCollection(seg[both], colors="#c9c9c9", linewidths=0.35, zorder=1))
    ax.scatter(x[W, 0], x[W, 1], s=1.5, c="#4d4d4d", lw=0, zorder=3)
    ellipse(ax, S0, 1.0, fc=C_PRIOR, ec="none", alpha=0.30, zorder=4)
    ellipse(ax, S0, 1.0, fc="none", ec=C_PRIOR, lw=1.4, zorder=5)
    ax.add_patch(Circle((0, 0), R, fc="none", ec=C_PRIOR, lw=1.4, zorder=5))
    c0, s0 = np.cos(np.radians(PRIOR_ANGLE)), np.sin(np.radians(PRIOR_ANGLE))
    ax.plot([0, R * c0], [0, R * s0], color=INK, lw=0.7, zorder=6)

    # (b) the fit batch: graded cells
    ax = axes[1]
    clip = Circle((0, 0), R, transform=ax.transData)
    ax.scatter(x[W, 0], x[W, 1], s=0.9, c="#bdbdbd", lw=0, zorder=2)
    for c, (lo, hi, M) in enumerate(leaves):
        if len(M) > 1:
            rect = Rectangle(R * lo, R * (hi[0] - lo[0]), R * (hi[1] - lo[1]), ec="#5c5c5c", lw=0.45,
                             fc=plt.cm.Greys(0.07 + 0.17 * np.log(len(M)) / np.log(sizes.max())), zorder=1.5)
            ax.add_patch(rect); rect.set_clip_path(clip)
    h2 = (R / R_OVER_H) ** 2
    ax.scatter(cen[:, 0], cen[:, 1], s=1.5 * np.sqrt(cmass / h2) ** 1.6, c=INK, lw=0, zorder=4)
    ax.add_patch(Circle((0, 0), R, fc="none", ec=C_PRIOR, lw=1.4, zorder=5))
    xf = x[W[far]]
    ax.scatter([xf[0]], [xf[1]], s=26, fc="none", ec=INK, lw=0.8, zorder=6)

    # (c) the stored entries: window  AND  tau_a sigma of the fitted ellipsoid
    ax = axes[2]
    rest = inW & ~inD
    ax.scatter(x[rest, 0], x[rest, 1], s=1.5, c="#9a9a9a", lw=0, zorder=3)
    ax.scatter(x[D, 0], x[D, 1], s=1.9, c=C_FIT, lw=0, zorder=3)
    ellipse(ax, S0, 1.0, fc="none", ec=C_PRIOR, lw=1.0, zorder=5)
    ax.add_patch(Circle((0, 0), R, fc="none", ec=C_PRIOR, lw=1.4, zorder=5))
    ellipse(ax, Sf, 1.0, fc="none", ec=INK, lw=1.4, zorder=6)
    ellipse(ax, Sf, TAU_A, fc="none", ec=INK, lw=1.2, ls=(0, (5, 2.5)), zorder=6)
    cf, sf = np.cos(np.radians(FIT_ANGLE)), np.sin(np.radians(FIT_ANGLE))

    for ax in axes:                                                   # the node itself
        ax.scatter([0], [0], s=30, c=INK, ec="white", lw=0.9, zorder=30)

    fig.savefig(args.out + "_art.png", dpi=600)                      # ~1200 px per inch at 390 pt

    # everything the TikZ overlay needs: per-panel frames (origin at the node, unit = the window
    # radius, in the art's normalized coordinates), the leaders' targets in those units, the counts
    e6, tip = TAU_A * FIT_AXES[1], TAU_A * FIT_AXES[0]
    big = np.flatnonzero(sizes >= 0.8 * sizes.max())                 # a large cell at lower left
    k_big = big[np.argmin(np.linalg.norm(cen[big] - np.array([-0.52, -0.62]) * R, axis=1))]
    on_fit = lambda t: (FIT_AXES[0] * np.cos(t) * cf - FIT_AXES[1] * np.sin(t) * sf,
                        FIT_AXES[0] * np.cos(t) * sf + FIT_AXES[1] * np.sin(t) * cf)   # 1-sigma contour
    targets = dict(
        a=[("ellipse", (-0.55 * c0, -0.55 * s0 - 0.42)), ("window", (R * np.cos(2.2), R * np.sin(2.2))),
           ("radius", (0.62 * R * c0, 0.62 * R * s0))],
        b=[("far", xf), ("cell", cen[k_big]), ("singles", (0.07 * R, -0.07 * R))],
        c=[("fitted", on_fit(1.3)), ("contour", tuple(TAU_A * v for v in on_fit(0.40))),
           ("stored", (-0.42 * R, -0.50 * R)), ("notstored", (0.60 * R, -0.60 * R))])
    import io; f = io.StringIO()
    if True:
        f.write("% the coordinates (make_fig.py)\n")
        f.write("\\def\\wsNumWindow{%s}\\def\\wsNumCells{%s}\\def\\wsNumStored{%s}\n"
                % tuple(format(v, ",") for v in (len(W), len(leaves), len(D))))
        f.write("\\def\\wsEpsC{%g}\\def\\wsTauW{%g}\\def\\wsTauA{%g}\\def\\wsHalf{%g}\\def\\wsAspect{%.5f}\n"
                % (EPS_C, TAU_W, TAU_A, HALF, FH / FW))
        for ax, key in zip(axes, "abc"):
            o = fig.transFigure.inverted().transform(ax.transData.transform((0.0, 0.0)))
            u = fig.transFigure.inverted().transform(ax.transData.transform((R, R))) - o
            f.write("\\tikzset{ws panel %s/.style={shift={(%.5f,%.5f)},x={(%.5f,0)},y={(0,%.5f)}}}\n"
                    % (key, o[0], o[1], u[0], u[1]))
            f.write("\\def\\wsTargets%s{%s}\n" % (key.upper(), "".join(
                "\\coordinate (ws-%s) at (%.4f,%.4f);" % (n, q[0] / R, q[1] / R) for n, q in targets[key])))
    # one self-contained file: the overlay template with the coordinates written in, the art a PNG
    tpl = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "window_support_overlay.tex")).read()
    a1, a2 = r"\input{\wsDir window_support_coords}", r"\wsDir window_support_art.pdf"
    assert tpl.count(a1) == 1 and tpl.count(a2) == 1
    body = tpl.replace(a1, f.getvalue().rstrip("\n")).replace(a2, r"\wsDir " + os.path.basename(args.out) + "_art.png")
    hdr = ["% fig_window_support: generated by figures/locked/window_support/make_fig.py from window_support_overlay.tex; do not edit by hand."]
    tikzfile.write(args.out + ".tikz", hdr + body.rstrip("\n").split("\n"))
    print("wrote", args.out + ".tikz", "and", args.out + "_art.png")


if __name__ == "__main__":
    main()
