#!/usr/bin/env python
"""The paper's MAP figure (2026-11-02, Nick): three panels side by side -- observed surface speed, MAP surface speed, MAP basal
drag -- as a pgfplots figure: each field a high-resolution PNG (the field alone: no axes, no text), the titles and the colour
bars drawn by pgfplots in the document's fonts (the speed bar shared by the first two panels).  The full F4 (with the
relative speed misfit) stays in map_i3.py (the old fig_map generator, beside this file).

  make_fig.py --bank BETA.petsc --dump I3_DUMP_DIR --mesh BASAL_MESH [--out map_paper]
  -> map_paper_obs.png, map_paper_model.png, map_paper_beta.png, map_paper.tikz

The .tikz needs \\usepackage{pgfplots} \\pgfplotsset{compat=1.16}; width \\mapfigwidth (default \\linewidth); the PNGs next to it
(\\mapfigdir, default empty = the directory LaTeX runs in; set e.g. \\newcommand{\\mapfigdir}{figs/} before the \\input).
Colour scales as F4: speed 1-3000 m/a on a log scale (magma), log10 drag 8.5-13.8 (viridis).  A log colour bar is drawn as a
linear bar over log10(value) with ticks labelled 10^k -- exactly matplotlib's LogNorm.
"""
import argparse, os, sys
import numpy as np
import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.colors import LogNorm
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools")); sys.path.insert(0, ROOT); sys.path.insert(0, os.path.join(ROOT, "figures", "locked", "map"))
import basalmesh
from plot_beta_iterates import read_vec, stored_to_log10_si
from beta_law import add_law_args, resolve_law
from map_i3 import load_dump, GAP            # map_i3.py (the old fig_map generator): the I3 reader and the no-data threshold

import os as _os, sys as _sys
_sys.path.insert(0, _os.path.join(_os.path.dirname(_os.path.abspath(__file__)), "..", "..", "..", "tools"))
import tikzfile   # .tikz writes without stray spaces

SPEED = (1.0, 3000.0)        # m/a
LOGB = (8.5, 13.8)           # log10 Pa s/m
VBAR_SPACE = "30pt"          # --bars vertical: a bar and its tick labels (the units in the titles), measured at 390 pt


def raster(path, tri, field, frame, px, **kw):
    """The field alone, filling the image exactly over `frame` (x0, x1, y0, y1), transparent outside the ice."""
    x0, x1, y0, y1 = frame
    w = px / 300.0; h = w * (y1 - y0) / (x1 - x0)
    fig = plt.figure(figsize=(w, h)); ax = fig.add_axes([0, 0, 1, 1]); ax.set_axis_off()
    ax.tripcolor(tri, field, shading="gouraud", **kw)
    ax.set_xlim(x0, x1); ax.set_ylim(y0, y1); ax.set_aspect("equal")
    fig.savefig(path, dpi=300, transparent=True); plt.close(fig)


def colormap(name, cmap, n=33):
    return r"\pgfplotsset{colormap={%s}{%s}}" % (name, " ".join("rgb=(%.4f,%.4f,%.4f)" % plt.get_cmap(cmap)(t)[:3] for t in np.linspace(0, 1, n)))


def logbar(lo, hi, minors=True, ax="x"):
    """Ticks of a linear bar over log10: majors at the integers, minors at log10(2..9) x 10^k."""
    major = [k for k in range(int(np.ceil(lo)), int(np.floor(hi)) + 1)]
    minor = [k + np.log10(m) for k in range(int(np.floor(lo)), int(np.ceil(hi)) + 1) for m in range(2, 10)]
    minor = [v for v in minor if lo < v < hi] if minors else []
    return ("{0}tick={{%s}}, {0}ticklabels={{%s}}, minor {0}tick={{%s}}".format(ax)
            % (",".join(map(str, major)), ",".join("$10^{%d}$" % k for k in major), ",".join("%.5f" % v for v in minor) if minor else ""))


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--bank", required=True); ap.add_argument("--dump", required=True); ap.add_argument("--mesh", default=basalmesh.DEFAULT)
    ap.add_argument("--bars", choices=("horizontal", "vertical"), default="vertical",
                    help="right of the panel each belongs to, units in the titles (default; Nick, 2026-11-02), or under the panels")
    ap.add_argument("--out", default="map_paper"); ap.add_argument("--px", type=int, default=1800, help="raster width in pixels")
    add_law_args(ap)
    a = ap.parse_args()
    law = resolve_law(a, a.bank)
    x, y, tri, _ = basalmesh.load(a.mesh)
    beta = stored_to_log10_si(read_vec(a.bank, x.size), *law)
    (uox, uoy), (umx, umy), mask = load_dump(a.dump, x, y)
    obs = np.where(mask, np.hypot(uox, uoy), np.nan) * 1e3                    # m/a; no data -> blank (as F4)
    obs = np.where(obs < GAP * 1e3, np.nan, obs)
    mod = np.hypot(umx, umy) * 1e3
    pad = 30.0
    frame = (x.min() - pad, x.max() + pad, y.min() - pad, y.max() + pad)
    base = os.path.basename(a.out)
    norm = LogNorm(*SPEED)
    raster(a.out + "_obs.png", tri, np.clip(obs, *SPEED), frame, a.px, norm=norm, cmap="magma")
    raster(a.out + "_model.png", tri, np.clip(mod, *SPEED), frame, a.px, norm=norm, cmap="magma")
    raster(a.out + "_beta.png", tri, beta, frame, a.px, vmin=LOGB[0], vmax=LOGB[1], cmap="viridis")
    x0, x1, y0, y1 = frame
    gfx = lambda tag: r"\addplot graphics[xmin=%.1f, xmax=%.1f, ymin=%.1f, ymax=%.1f] {\mapfigdir %s_%s.png};" % (x0, x1, y0, y1, base, tag)
    panel = (r"scale only axis, width=\mapfigpanel, axis equal image, hide axis, xmin=%.1f, xmax=%.1f, ymin=%.1f, ymax=%.1f, "
             r"title style={font=\footnotesize, yshift=-4pt}" % (x0, x1, y0, y1))
    bar = (r"scale only axis, hide axis, height=1pt, xmin=0, xmax=1, ymin=0, ymax=1, colorbar horizontal, "
           r"colorbar style={height=0.12cm, at={(0,-0.5ex)}, anchor=north west, tick label style={font=\scriptsize}, "
           r"label style={font=\scriptsize}, xlabel style={yshift=2pt}, %s, xlabel={%s}}")
    if a.bars == "horizontal":
        L = [r"% fig_map_paper: generated by figures/locked/map/make_fig.py; do not edit by hand.",
             r"% Needs \usepackage{pgfplots} \pgfplotsset{compat=1.16}; the three PNGs in \mapfigdir.",
             r"\providecommand{\mapfigwidth}{\linewidth}\providecommand{\mapfigdir}{}",
             r"\begin{tikzpicture}",
             colormap("lgaspeed", "magma"), colormap("lgadrag", "viridis"),
             r"\pgfmathsetlengthmacro{\mapfiggap}{0.025*\mapfigwidth}",
             r"\pgfmathsetlengthmacro{\mapfigpanel}{(\mapfigwidth - 2*\mapfiggap - 19pt) / 3}",   # 19 pt, measured at 390 pt: the bars' end tick labels and the axes' own margins
             r"\begin{axis}[name=obs, %s, title={Observed surface speed}]" % panel, gfx("obs"), r"\end{axis}",
             r"\begin{axis}[name=model, at={(obs.south east)}, anchor=south west, xshift=\mapfiggap, %s, title={MAP surface speed}]" % panel,
             gfx("model"), r"\end{axis}",
             r"\begin{axis}[name=friction, at={(model.south east)}, anchor=south west, xshift=\mapfiggap, %s, title={MAP basal friction}]" % panel,
             gfx("beta"), r"\end{axis}",
             r"\begin{axis}[at={(obs.south west)}, anchor=north west, width=2*\mapfigpanel+\mapfiggap, colormap name=lgaspeed, "
             r"point meta min=%.6f, point meta max=%.6f, %s]" % (np.log10(SPEED[0]), np.log10(SPEED[1]),
                                                                 bar % (logbar(*np.log10(SPEED)), "surface speed [m/a]")),
             r"\end{axis}",
             r"\begin{axis}[at={(friction.south west)}, anchor=north west, width=\mapfigpanel, colormap name=lgadrag, "
             r"point meta min=%.4f, point meta max=%.4f, %s]" % (LOGB[0], LOGB[1], bar % (logbar(*LOGB, minors=False), "basal friction [Pa s/m]")),
             r"\end{axis}",
             r"\end{tikzpicture}"]
    else:
        # vertical bars (2026-11-02): the speed bar right of the MAP-speed panel (serving both speed panels), the drag bar right
        # of the drag panel; each the panel's height; the space for a bar and its labels (\mapfigbar) taken from the panels
        vpanel = panel.replace(r"title style={font=\footnotesize", r"title style={font=\footnotesize, align=center")   # two-line titles: the units on line 2
        vbar = (r"colorbar, colorbar style={width=0.12cm, xshift=-0.15cm, tick label style={font=\scriptsize}, "
                r"%s}")   # no bar label: the units are in the titles (2026-11-02, Nick)
        L = [r"% fig_map_paper (vertical colour bars): generated by figures/locked/map/make_fig.py --bars vertical; do not edit by hand.",
             r"% Needs \usepackage{pgfplots} \pgfplotsset{compat=1.16}; the three PNGs in \mapfigdir.",
             r"\providecommand{\mapfigwidth}{\linewidth}\providecommand{\mapfigdir}{}",
             r"\begin{tikzpicture}",
             colormap("lgaspeed", "magma"), colormap("lgadrag", "viridis"),
             r"\pgfmathsetlengthmacro{\mapfiggap}{0.02*\mapfigwidth}",
             r"\pgfmathsetlengthmacro{\mapfigbar}{%s}" % VBAR_SPACE,
             r"\pgfmathsetlengthmacro{\mapfigpanel}{(\mapfigwidth - \mapfiggap - 2*\mapfigbar - 15pt) / 3}",   # 15 pt measured: the axes\' own margins
             r"\begin{axis}[name=obs, %s, title={Observed surface speed\\ {[m/a]}}]" % vpanel, gfx("obs"), r"\end{axis}",
             r"\begin{axis}[name=model, at={(obs.south east)}, anchor=south west, xshift=\mapfiggap, %s, title={MAP surface speed\\ {[m/a]}}, "
             r"colormap name=lgaspeed, point meta min=%.6f, point meta max=%.6f, %s]"
             % (vpanel, np.log10(SPEED[0]), np.log10(SPEED[1]), vbar % logbar(*np.log10(SPEED), ax="y")),
             gfx("model"), r"\end{axis}",
             r"\begin{axis}[name=friction, at={(model.south east)}, anchor=south west, xshift=\mapfigbar, %s, title={MAP basal friction\\ {[Pa s/m]}}, "
             r"colormap name=lgadrag, point meta min=%.4f, point meta max=%.4f, %s]"
             % (vpanel, LOGB[0], LOGB[1], vbar % logbar(*LOGB, minors=False, ax="y")),
             gfx("beta"), r"\end{axis}",
             r"\end{tikzpicture}"]
    tikzfile.write(a.out + ".tikz", L)
    print("wrote", a.out + ".tikz and the three PNGs; frame", frame)


if __name__ == "__main__":
    main()
