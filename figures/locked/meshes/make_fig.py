#!/usr/bin/env python
"""The paper's mesh figure (2026-11-02, Nick): the four R9 meshes (M150, M75, M50, M40), element edges only.  Top row: each
whole basal mesh; bottom row: the same 200 km box at Pine Island, joined to its box on the continent by red zoom lines.  The
meshes are PNGs drawn at their printed size; the titles, boxes, zoom lines and label are pgfplots/TikZ (mesh_paper.tikz).

  make_fig.py --mesh-dir results_h1exp/common/mesh [--out mesh_paper]
Width \\meshfigwidth (default \\linewidth, sized for JCP's 390 pt); the PNGs in \\meshfigdir (default: where LaTeX runs).
"""
import argparse, os
import numpy as np
import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.collections import PolyCollection, LineCollection

import os as _os, sys as _sys
_sys.path.insert(0, _os.path.join(_os.path.dirname(_os.path.abspath(__file__)), "..", "..", "..", "tools"))
import tikzfile, basalmesh   # .tikz writes without stray spaces; the plotting mesh

MESHES = [("M150", "albmap150"), ("M75", "albmap75"), ("M50", "albmap50"), ("M40", "albmap40")]
BOX = (-1750., -1550., -360., -160.)          # 200 km at Pine Island (its refined trunk in the middle)
GAP_PT, COL_PT = 6.0, (390.0 - 3 * 6.0 - 4.0) / 4    # the printed column (for the PNGs' line widths)
DPI = 1200


def corners(npz):
    z = np.load(npz); x, y, t = z["x"], z["y"], z["triangles"]
    ne = t.shape[0] // 8; T = t.reshape(ne, 2, 2, 2, 3)        # tools/basal_mesh.element_triangles' layout
    q = np.stack([T[:, 0, 0, 0, 0], T[:, 0, 1, 0, 1], T[:, 1, 1, 0, 2], T[:, 1, 0, 1, 2]], 1)
    return np.stack([x[q], y[q]], -1), ne, x.size        # x.size = the basal parameters (one per basal node)


def png(path, P, ext, lw, face):
    w = COL_PT / 72.0; h = w * (ext[3] - ext[2]) / (ext[1] - ext[0])
    fig = plt.figure(figsize=(w, h)); ax = fig.add_axes([0, 0, 1, 1]); ax.set_axis_off()
    ax.add_collection(PolyCollection(P, facecolors=face, edgecolors="k", linewidths=lw))
    ax.set_xlim(ext[:2]); ax.set_ylim(ext[2:])
    fig.savefig(path, dpi=DPI, transparent=True); plt.close(fig)


def png_w(path, P, ext, lw, face, width_pt):
    w = width_pt / 72.0; h = w * (ext[3] - ext[2]) / (ext[1] - ext[0])
    fig = plt.figure(figsize=(w, h)); ax = fig.add_axes([0, 0, 1, 1]); ax.set_axis_off()
    ax.add_collection(PolyCollection(P, facecolors=face, edgecolors="k", linewidths=lw))
    ax.set_xlim(ext[:2]); ax.set_ylim(ext[2:])
    fig.savefig(path, dpi=DPI, transparent=True); plt.close(fig)


def hmed(P):
    """the median element size, sqrt(area) of each element's corner quadrilateral, in km (2026-11-02, Nick: the meshes' names
    M40 .. M150 are not resolutions, so the figure states one)"""
    x, y = P[:, :, 0], P[:, :, 1]
    return float(np.median(np.sqrt(0.5 * np.abs(np.sum(x * np.roll(y, -1, 1) - np.roll(x, -1, 1) * y, 1)))))


def map_box_lines(boxes, min_km=120.0, clash_km=400.0):
    """the gallery's impulse boxes on the continent map: black, lettered; a box under min_km drawn at min_km (it marks the
    place); the letter left of its box, or right of it when an earlier box is within clash_km (as locator.py)"""
    pts = np.array([[float(b[1]), float(b[2])] for b in boxes]) if boxes else np.zeros((0, 2))
    L = []
    for k, b in enumerate(boxes):
        lt, bx, by, hb = b[0], float(b[1]), float(b[2]), max(float(b[3]), min_km / 2)
        clash = any(np.hypot(*(pts[i] - pts[k])) < clash_km for i in range(k))
        anc, dx = ("west", hb + 15) if clash else ("east", -hb - 15)
        L += [r"\draw[black, line width=0.6pt] (axis cs:%.1f,%.1f) rectangle (axis cs:%.1f,%.1f);" % (bx - hb, by - hb, bx + hb, by + hb),
              r"\node[anchor=%s, font=\footnotesize\bfseries, inner sep=1pt, fill=white, fill opacity=0.8, text opacity=1] at (axis cs:%.1f,%.1f) {%s};"
              % (anc, bx + dx, by, lt)]
    return L


def single(a):
    """Two zoom levels (2026-11-02, Nick): top right the whole production mesh M40 (small), top left a 600 km box at Pine Island
    on M40 (large), joined by zoom lines; below, the 200 km box (red in the 600 km view) on the four meshes, finest to coarsest,
    with zoom lines from the 600 km view to M40's 200 km zoom."""
    data = {lab: corners(os.path.join(a.mesh_dir, m + "_basal.npz")) for lab, m in MESHES}
    P40, n40, p40 = data["M40"]; pad = 20.0
    ext = (P40[..., 0].min() - pad, P40[..., 0].max() + pad, P40[..., 1].min() - pad, P40[..., 1].max() + pad)
    cx, cy = 0.5 * (BOX[0] + BOX[1]), 0.5 * (BOX[2] + BOX[3])
    MID = (cx - 300., cx + 300., cy - 300., cy + 300.)            # the 600 km box, centred on the 200 km one
    # the 600 km view as tall as the continent, the two filling the width (2026-11-02, Nick); as fractions of \meshfigwidth
    asp = (ext[3] - ext[2]) / (ext[1] - ext[0]); W = 390.0 - 4.0; TGAP = 12.0
    CONTW = (W - TGAP) / (1 + asp) / 390.0; MIDW = CONTW * asp
    zcol = (390.0 - 3 * GAP_PT - 4.0) / 4

    def inbox(P, B):
        return (P[:, :, 0].max(1) > B[0]) & (P[:, :, 0].min(1) < B[1]) & (P[:, :, 1].max(1) > B[2]) & (P[:, :, 1].min(1) < B[3])

    if a.map_boxes:
        # (2026-11-03, Nick: to save space) the continent as a plain map -- the mesh is invisible at this size anyway -- with
        # the impulse boxes of the gallery (M3), so the gallery's separate locator can go
        x, y, tri, _ = basalmesh.load(os.path.join(a.mesh_dir, "albmap40_basal.npz"))
        w = CONTW * W / 72.0; h = w * (ext[3] - ext[2]) / (ext[1] - ext[0])
        fig = plt.figure(figsize=(w, h)); ax = fig.add_axes([0, 0, 1, 1]); ax.set_axis_off()
        ax.tripcolor(tri, np.zeros(tri.triangles.shape[0]), cmap="Greys", vmin=-1, vmax=4, edgecolors="none")
        be = basalmesh.boundary_edges(tri)
        ax.add_collection(LineCollection(np.stack([x[be], y[be]], -1), colors="#333333", linewidths=0.45))
        ax.set_xlim(ext[:2]); ax.set_ylim(ext[2:]); ax.set_aspect("equal")
        fig.savefig(a.out + "_M40_continent.png", dpi=DPI, transparent=True); plt.close(fig)
        boxes = [l.split() for l in open(a.map_boxes) if l.strip() and not l.startswith("#")]
    else:
        png_w(a.out + "_M40_continent.png", P40, ext, 0.05, "none", CONTW * W)
        boxes = []
    png_w(a.out + "_M40_mid.png", P40[inbox(P40, MID)], MID, 0.2, "0.93", MIDW * W)
    # the 600 km box and everything tied to it red, the 200 km box blue (2026-11-02, Nick)
    red = r"\draw[meshred, line width=0.8pt] (axis cs:%.1f,%.1f) rectangle (axis cs:%.1f,%.1f);"
    blue = red.replace("meshred", "meshblue")
    L = [r"% fig_mesh_paper (single layout): generated by figures/locked/meshes/make_fig.py; do not edit by hand.",
         r"% Needs \usepackage{pgfplots} \pgfplotsset{compat=1.16} \usetikzlibrary{calc}; the PNGs " + a.out + r"_*.png in \meshfigdir.",
         r"\providecommand{\meshfigwidth}{\linewidth}\providecommand{\meshfigdir}{}",
         r"\definecolor{meshred}{HTML}{C0392B}\definecolor{meshblue}{HTML}{1F5FA6}",
         r"\pgfmathsetlengthmacro{\meshcol}{(\meshfigwidth - 3*%gpt - 4pt)/4}" % GAP_PT,
         r"\begin{tikzpicture}",
         # the 600 km view, top left
         r"\begin{axis}[name=mid, at={(0,0)}, anchor=north west, scale only axis, width=%g\meshfigwidth, height=%g\meshfigwidth, "
         r"xmin=%.1f, xmax=%.1f, ymin=%.1f, ymax=%.1f, xtick=\empty, ytick=\empty, axis line style={meshred, line width=0.8pt}, axis on top]"
         % ((MIDW, MIDW) + MID),
         r"\addplot graphics[xmin=%.1f, xmax=%.1f, ymin=%.1f, ymax=%.1f] {\meshfigdir %s};" % (MID + (a.out + "_M40_mid.png",)),
         blue % (BOX[0], BOX[2], BOX[1], BOX[3]),
         r"\coordinate (sbl) at (axis cs:%.1f,%.1f); \coordinate (sbr) at (axis cs:%.1f,%.1f);" % (BOX[0], BOX[2], BOX[1], BOX[2]),
         r"\end{axis}",
         # the continent, top right
         r"\begin{axis}[name=top, at={(\meshfigwidth - 4pt, 0)}, anchor=north east, scale only axis, width=%g\meshfigwidth, "
         r"axis equal image, hide axis, clip=false, xmin=%.1f, xmax=%.1f, ymin=%.1f, ymax=%.1f]" % ((CONTW,) + ext),
         r"\addplot graphics[xmin=%.1f, xmax=%.1f, ymin=%.1f, ymax=%.1f] {\meshfigdir %s};" % (ext + (a.out + "_M40_continent.png",)),
         red % (MID[0], MID[2], MID[1], MID[3]),
         r"\coordinate (mtl) at (axis cs:%.1f,%.1f); \coordinate (mbl) at (axis cs:%.1f,%.1f);" % (MID[0], MID[3], MID[0], MID[2]),
         (r"\node[font=\footnotesize, text=meshred, anchor=south, inner sep=1pt, fill=white, fill opacity=0.8, text opacity=1] at (axis cs:%.1f,%.1f) {Pine Island};"
          % (cx, MID[3] + 30)) if boxes else      # above the box: impulse letters sit beside it
         (r"\node[font=\footnotesize, text=meshred, anchor=west, inner sep=1pt, fill=white, fill opacity=0.8, text opacity=1] at (axis cs:%.1f,%.1f) {Pine Island};"
          % (MID[1] + 40, cy)),   # right of the box: the zoom lines leave from its left side
         ] + map_box_lines(boxes) + [
         r"\end{axis}",
         # in the frame's empty lower-left corner (2026-11-02: below it, the label hung under the shorter top row)
         ] + ([] if boxes else [r"\node[anchor=south west, font=\footnotesize, inner sep=1pt] at ($(top.south west) + (30pt,16pt)$) "
         r"{M40 (production)};"]) + [   # the name only: the counts are under the M40 zoom (2026-11-02, Nick)
         r"\draw[meshred, line width=0.4pt] (mtl) -- (mid.north east) (mbl) -- (mid.south east);"]
    for c, lab in enumerate(["M40", "M50", "M75", "M150"]):
        P, ne, npar = data[lab]
        s = inbox(P, BOX)
        f = "%s_%s_zoom.png" % (a.out, lab); png_w(f, P[s], BOX, 0.3, "0.93", zcol)
        print("%s: %d elements, %d in the 200 km box" % (lab, ne, s.sum()))
        L += [r"\begin{axis}[name=zoom%d, at={($(0,0 |- mid.south) + (%d*\meshcol + %d*%gpt, -14pt)$)}, anchor=north west, scale only axis, "
              r"width=\meshcol, height=\meshcol, xmin=%.1f, xmax=%.1f, ymin=%.1f, ymax=%.1f, xtick=\empty, ytick=\empty, "
              r"axis line style={meshblue, line width=0.8pt}, axis on top]" % (c, c, c, GAP_PT, BOX[0], BOX[1], BOX[2], BOX[3]),
              r"\addplot graphics[xmin=%.1f, xmax=%.1f, ymin=%.1f, ymax=%.1f] {\meshfigdir %s};" % (BOX + (f,)),
              r"\end{axis}",
              r"\node[anchor=north, align=center, font=\footnotesize, inner sep=1pt] at ($(zoom%d.south) + (0,-2pt)$) "
              r"{%s\\[-1pt]{\footnotesize %s parameters}\\[-2pt]{\footnotesize %s elements}\\[-2pt]{\footnotesize median element %.1f km}};"
              % (c, lab, format(npar, ","), format(ne, ","), hmed(P))]
    L += [r"\draw[meshblue, line width=0.4pt] (sbl) -- (zoom0.north west) (sbr) -- (zoom0.north east);", r"\end{tikzpicture}"]
    tikzfile.write(a.out + ".tikz", L); print("wrote", a.out + ".tikz")


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--mesh-dir", required=True); ap.add_argument("--out", default="mesh_paper")
    ap.add_argument("--layout", choices=["single", "row"], default="single",
                    help="single (2026-11-02, Nick): the production mesh M40 alone, full width, above the four zooms finest to "
                         "coarsest, zoom lines from its box to its zoom; row: the four whole meshes above their zooms")
    ap.add_argument("--map-boxes", default=None, help="the gallery's <out>_boxes.txt: the continent becomes a plain map with these "
                    "lettered impulse boxes (2026-11-03 prototype: the mesh figure's continent doubles as M3's locator)")
    a = ap.parse_args()
    if a.layout == "single":
        return single(a)
    data = [(lab,) + corners(os.path.join(a.mesh_dir, m + "_basal.npz"))[:2] for lab, m in MESHES]
    allP = np.concatenate([d[1].reshape(-1, 2) for d in data])
    pad = 20.0
    ext = (allP[:, 0].min() - pad, allP[:, 0].max() + pad, allP[:, 1].min() - pad, allP[:, 1].max() + pad)
    L = [r"% fig_mesh_paper: generated by figures/locked/meshes/make_fig.py; do not edit by hand.",
         r"% Needs \usepackage{pgfplots} \pgfplotsset{compat=1.16}; the PNGs " + a.out + r"_*.png in \meshfigdir.",
         r"\providecommand{\meshfigwidth}{\linewidth}\providecommand{\meshfigdir}{}",
         r"\definecolor{meshred}{HTML}{C0392B}",
         r"\pgfmathsetlengthmacro{\meshcol}{(\meshfigwidth - 3*%gpt - 4pt)/4}" % GAP_PT,   # 4 pt: the frames' strokes and the label
         r"\begin{tikzpicture}"]
    for c, (lab, P, ne) in enumerate(data):
        f_top, f_zoom = "%s_%s_continent.png" % (a.out, lab), "%s_%s_zoom.png" % (a.out, lab)
        png(f_top, P, ext, 0.05, "none")
        s = (P[:, :, 0].max(1) > BOX[0]) & (P[:, :, 0].min(1) < BOX[1]) & (P[:, :, 1].max(1) > BOX[2]) & (P[:, :, 1].min(1) < BOX[3])
        png(f_zoom, P[s], BOX, 0.3, "0.93")
        print("%s: %d elements, %d in the box" % (lab, ne, s.sum()))
        L += [r"\begin{axis}[name=top%d, at={(%d*\meshcol + %d*%gpt, 0)}, anchor=north west, scale only axis, width=\meshcol, "
              r"axis equal image, hide axis, clip=false, xmin=%.1f, xmax=%.1f, ymin=%.1f, ymax=%.1f, "
              r"title={%s\\[-1pt]{\tiny %s elements}}, title style={align=center, font=\scriptsize, inner sep=1pt, yshift=-2pt}]"
              % (c, c, c, GAP_PT, ext[0], ext[1], ext[2], ext[3], lab, format(ne, ",")),
              r"\addplot graphics[xmin=%.1f, xmax=%.1f, ymin=%.1f, ymax=%.1f] {\meshfigdir %s};" % (ext + (f_top,)),
              r"\draw[meshred, line width=0.8pt] (axis cs:%.1f,%.1f) rectangle (axis cs:%.1f,%.1f);" % (BOX[0], BOX[2], BOX[1], BOX[3]),
              r"\coordinate (bl%d) at (axis cs:%.1f,%.1f); \coordinate (br%d) at (axis cs:%.1f,%.1f);" % (c, BOX[0], BOX[2], c, BOX[1], BOX[2])]
        if c == 0:
            # above the box (2026-11-02: to its left it overflowed the column by 9 pt)
            L.append(r"\node[font=\tiny, text=meshred, anchor=south, inner sep=0.5pt, fill=white, fill opacity=0.8, text opacity=1] at (axis cs:%.1f,%.1f) {Pine Island};"
                     % (0.5 * (BOX[0] + BOX[1]), BOX[3] + 60))
        L += [r"\end{axis}",
              r"\begin{axis}[name=zoom%d, at={($(top%d.south west) + (0,-14pt)$)}, anchor=north west, scale only axis, width=\meshcol, "
              r"height=\meshcol, xmin=%.1f, xmax=%.1f, ymin=%.1f, ymax=%.1f, xtick=\empty, ytick=\empty, axis line style={meshred, line width=0.8pt}]"
              % (c, c, BOX[0], BOX[1], BOX[2], BOX[3]),
              r"\addplot graphics[xmin=%.1f, xmax=%.1f, ymin=%.1f, ymax=%.1f] {\meshfigdir %s};" % (BOX + (f_zoom,)),
              r"\end{axis}",
              r"\draw[meshred, line width=0.4pt] (bl%d) -- (zoom%d.north west) (br%d) -- (zoom%d.north east);" % (c, c, c, c)]
    L += [r"\end{tikzpicture}"]
    tikzfile.write(a.out + ".tikz", L); print("wrote", a.out + ".tikz")


if __name__ == "__main__":
    main()
