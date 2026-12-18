#!/usr/bin/env python
"""The paper's regularization-sweep figure (2026-11-02, Nick): the MAP basal drag at three weights side by side and the
L-curve, as a pgfplots figure.  Maps: high-resolution PNGs (the field alone), one shared vertical colour bar; the L-curve:
the cold-start runs' final (regularization term, misfit) in log-log, joined by straight lines.  The corner is the node with
the largest turning angle per unit arc length of that polyline (corner_checks.py's measure), so it
falls ON a node; boxes mark the weights shown as maps, a star the corner.

  make_fig.py --run 1=<dir> --run 0.316=<dir> ... --show 0.1,0.01,0.001 --mesh BASAL_MESH [--out reg_sweep_paper]
  -> reg_sweep_paper_g1e-1.png ... (one per shown weight), reg_sweep_paper.tikz

The .tikz needs \\usepackage{pgfplots} \\pgfplotsset{compat=1.16}; width \\regfigwidth (default \\linewidth); the PNGs in
\\regfigdir (default: the directory LaTeX runs in).
"""
import argparse, importlib.util, os, sys
import numpy as np
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools")); sys.path.insert(0, ROOT); sys.path.insert(0, os.path.join(ROOT, "figures", "locked", "reg_sweep"))
import basalmesh
from plot_beta_iterates import read_vec, stored_to_log10_si
from beta_law import add_law_args, resolve_law
import lcurve                                   # its run loader: final misfit / regularization terms, convergence status

import os as _os, sys as _sys
_sys.path.insert(0, _os.path.join(_os.path.dirname(_os.path.abspath(__file__)), "..", "..", "..", "tools"))
import tikzfile   # .tikz writes without stray spaces


def _mod(path, name):
    spec = importlib.util.spec_from_file_location(name, path); m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
    return m


mp = _mod(os.path.join(ROOT, "figures", "locked", "map", "make_fig.py"), "map_paper")   # raster / colormap / logbar, LOGB
rs = _mod(os.path.join(ROOT, "figures", "locked", "reg_sweep", "sweep_table.py"), "reg_sweep")   # T3's helpers: make_table, last_glr


def sci(v, sig=3):
    r"""$4.72{\times}10^{3}$: J_d and J_r are real numbers, not counts (2026-11-02, Nick)"""
    e = int(np.floor(np.log10(abs(v)))); m = v / 10 ** e
    if round(m, sig - 1) >= 10:
        m /= 10; e += 1
    return r"$%.*f{\times}10^{%d}$" % (sig - 1, m, e)   # {\times}: no operator spacing (the table fits 390 pt)


def write_table(runs, path):
    """T3, the sweep table (2026-11-02, Nick: here, with the paper's figures): per weight Newton and CG iterations, Stokes
    solves (in builds: two per probe apply, make_table's count), builds, the last build's GLR rank / sketch, wall, and J_d,
    J_r at the MAP as the L-curve has them.  4 pt column padding and none outside: fits JCP's 390 pt in footnotesize."""
    out = [r"{\setlength{\tabcolsep}{4pt}\begin{tabular}{@{}l r r r r r r r r@{}}",
           r"$\gamma$ & Newton & CG & \shortstack{Stokes\\(in builds)} & builds & \shortstack{GLR rank\\/ sketch size} & wall [h] & $\Jmisdisc$ & $\Jregdisc$ \\ \hline"]   # two-line headers: 390 pt
    for r in runs:
        log = os.path.join(r["dir"], "run.log")
        its, final, tot = rs.make_table.load(log)
        kept, nb = rs.last_glr(log)
        out.append(r"$%s$ & %d%s & %d & %d (%d) & %d & %s & %.1f & %s & %s \\"
                   % (glabel(r["gamma"]), tot["n"], "" if tot["converged"] else r"$^\ast$", tot["ncg"], tot["stokes"], tot["probes"],
                      nb, "%d%s / %d" % (kept[0], "" if kept[0] <= 0.7 * kept[1] else r"\textsuperscript{*}", kept[1]) if kept else "---", tot["wall_h"], sci(r["jd"][-1]), sci(r["jr"][-1])))
    out.append(r"\end{tabular}}")
    open(path, "w").write("\n".join(out) + "\n")
    print("wrote", path)
LOGB = mp.LOGB
# layout, measured at 390 pt (JCP's elsarticle preprint, 12pt)
BAR_SPACE = 40.0     # pt right of the last map: the colour bar, its tick labels, the axes' own margins


def turning(jd, jr):
    """The turning angle per unit arc length at each interior node of the log-log polyline (corner_checks.py)."""
    P = np.c_[np.log10(jr), np.log10(jd)]; seg = np.diff(P, axis=0)
    ang = np.degrees(np.arctan2(seg[:, 1], seg[:, 0])); ln = np.hypot(seg[:, 0], seg[:, 1])
    return np.array([(ang[i] - ang[i - 1]) / (0.5 * (ln[i] + ln[i - 1])) for i in range(1, len(P) - 1)])


def glabel(g):
    """10^k for whole decades, 10^{k.5} for the sweep's half-decades (given as 0.316, 0.0316, ...)."""
    return "10^{%g}" % (round(2 * np.log10(g)) / 2)


def gtag(g):
    return ("%.0e" % g).replace("e-0", "e-").replace("e+0", "e")      # 0.001 -> 1e-3: one dot in a file name


def sci_tick(v):
    """a tick label as a{\cdot}10^k, trailing zeros dropped (1.5{\cdot}10^3, 2{\cdot}10^3): as the table (2026-11-02, Nick)"""
    e = int(np.floor(np.log10(v) + 1e-9)); m = ("%.2f" % (v / 10 ** e)).rstrip("0").rstrip(".")
    return r"$%s{\cdot}10^{%d}$" % (m, e)



def yticks(jd):
    """1-1.5-2-3-4-5-7 x 10^k ticks inside the misfit's range (it spans less than a decade)."""
    c = [m * 10 ** k for k in range(int(np.floor(np.log10(jd.min()))), int(np.ceil(np.log10(jd.max()))) + 1) for m in (1, 1.5, 2, 3, 4, 5, 7)]
    return ",".join("%g" % v for v in c if jd.min() * 0.85 <= v <= jd.max() * 1.15)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--run", action="append", required=True, help="GAMMA=<run dir>")
    ap.add_argument("--show", default="1,0.1,0.01,0.001"); ap.add_argument("--mesh", default=basalmesh.DEFAULT)
    ap.add_argument("--rtol", type=float, default=1e-5); ap.add_argument("--px", type=int, default=1400)
    ap.add_argument("--out", default="reg_sweep_paper")
    ap.add_argument("--table", default=None, help="also write T3's body here (default <out>_body.tex)")
    add_law_args(ap)
    a = ap.parse_args()
    runs = sorted((lcurve.load(float(s.split("=")[0]), s.split("=", 1)[1], a.rtol) for s in a.run), key=lambda r: -r["gamma"])
    for r in runs:
        if r["status"] != "converged":
            sys.exit("gamma %g is %s: the paper's L-curve takes converged runs only" % (r["gamma"], r["status"]))
    G = np.array([r["gamma"] for r in runs]); JD = np.array([r["jd"][-1] for r in runs]); JR = np.array([r["jr"][-1] for r in runs])
    t = turning(JD, JR); ic = int(np.argmax(t)) + 1
    print("turning per unit arc length:", ", ".join("%g: %.1f" % (G[i + 1], v) for i, v in enumerate(t)), "-> corner gamma %g" % G[ic])
    show = [float(v) for v in a.show.split(",")]
    x, y, tri, _ = basalmesh.load(a.mesh)
    pad = 30.0; frame = (x.min() - pad, x.max() + pad, y.min() - pad, y.max() + pad)
    base = os.path.basename(a.out)
    for g in show:
        r = runs[int(np.argmin(np.abs(np.log(G / g))))]
        b = os.path.join(r["dir"], "beta", "beta.petsc")
        f = stored_to_log10_si(read_vec(b, x.size), *resolve_law(a, b))
        mp.raster("%s_g%s.png" % (a.out, gtag(g)), tri, f, frame, a.px, vmin=LOGB[0], vmax=LOGB[1], cmap="viridis")
    x0, x1, y0, y1 = frame
    # --- figure 1: the maps side by side, one vertical drag bar at the right (2026-11-02, Nick: split from the L-curve)
    panel = (r"scale only axis, width=\regfigpanel, axis equal image, hide axis, xmin=%.1f, xmax=%.1f, ymin=%.1f, ymax=%.1f, "
             r"title style={font=\footnotesize}" % (x0, x1, y0, y1))
    n = len(show)
    L = [r"% fig_reg_sweep_paper (maps): generated by figures/locked/reg_sweep/make_fig.py; do not edit by hand.",
         r"% Needs \usepackage{pgfplots} \pgfplotsset{compat=1.16}; the PNGs in \regfigdir.",
         r"\providecommand{\regfigwidth}{\linewidth}\providecommand{\regfigdir}{}",
         r"\begin{tikzpicture}", mp.colormap("lgadrag", "viridis"),
         r"\pgfmathsetlengthmacro{\regfiggap}{0.012*\regfigwidth}",
         r"\pgfmathsetlengthmacro{\regfigpanel}{(\regfigwidth - %d*\regfiggap - %.1fpt) / %d}" % (n - 1, BAR_SPACE, n)]
    prev = None
    for k, g in enumerate(show):
        name = "m%d" % k
        at = "" if prev is None else r"at={(%s.south east)}, anchor=south west, xshift=\regfiggap, " % prev
        bar = ""
        if k == n - 1:
            bar = (r", colormap name=lgadrag, point meta min=%.4f, point meta max=%.4f, colorbar, colorbar style={width=0.12cm, "
                   r"xshift=-0.15cm, tick label style={font=\scriptsize}, title={\scriptsize [Pa s/m]}, title style={yshift=-1ex}, %s}"
                   % (LOGB[0], LOGB[1], mp.logbar(*LOGB, minors=False, ax="y")))
        L += [r"\begin{axis}[name=%s, %s%s, title={$\gamma = %s$}%s]" % (name, at, panel, glabel(g), bar),
              r"\addplot graphics[xmin=%.1f, xmax=%.1f, ymin=%.1f, ymax=%.1f] {\regfigdir %s_g%s.png};" % (x0, x1, y0, y1, base, gtag(g)),
              r"\end{axis}"]
        prev = name
    L.append(r"\end{tikzpicture}")
    tikzfile.write(a.out + "_maps.tikz", L)
    # --- figure 2: the L-curve alone, every weight labelled
    pts = " ".join("(%.6g,%.6g)" % (jr, jd) for jr, jd in zip(JR, JD))
    shown = [i for i in range(len(G)) if any(abs(np.log(G[i] / g)) < 1e-6 for g in show)]
    boxes = " ".join("(%.6g,%.6g)" % (JR[i], JD[i]) for i in shown)
    # labels up and right of their nodes; the rightmost below and left (it would leave the box), the corner below its star
    anchor = lambda i: ("north, yshift=-5pt" if i == ic else "north east, yshift=-3pt" if i == len(G) - 1 else "south west, xshift=1pt")
    labels = [r"\node[font=\scriptsize, anchor=%s, inner sep=2pt] at (axis cs:%.6g,%.6g) {$%s$};" % (anchor(i), JR[i], JD[i], glabel(G[i]))
              for i in range(len(G))]
    L = [r"% fig_reg_sweep_paper (L-curve): generated by figures/locked/reg_sweep/make_fig.py; do not edit by hand.",
         r"% Needs \usepackage{pgfplots} \pgfplotsset{compat=1.16}.",
         r"\providecommand{\lcfigwidth}{0.5\linewidth}",
         r"\begin{tikzpicture}",
         r"\begin{axis}[scale only axis, width=\lcfigwidth, height=0.72*\lcfigwidth, xmode=log, ymode=log, "
         r"xlabel={regularization term $\Jregdisc$}, ylabel={misfit $\Jmisdisc$}, ylabel near ticks, xlabel near ticks, "
         r"every axis label/.append style={font=\footnotesize}, tick label style={font=\scriptsize}, "
         r"ytick={%s}, yticklabels={%s}, title style={font=\footnotesize}, "
         r"grid=major, major grid style={black!12}, "
         r"enlarge x limits=0.06, ymin=%.6g, ymax=%.6g, legend style={font=\scriptsize, draw=none, at={(0.98,0.98)}, anchor=north east, "
         r"cells={anchor=west}}]" % (yticks(JD), ",".join(sci_tick(float(v)) for v in yticks(JD).split(",")), JD.min() / 1.25, JD.max() * 1.1),
         r"\addplot[black, line width=0.8pt, mark=*, mark size=1.4pt] coordinates {%s};" % pts,
         r"\addlegendentry{the seven weights $\gamma$}",
         r"\addplot[only marks, mark=square, mark size=3.4pt, mark options={draw=black, line width=0.7pt}] coordinates {%s};" % boxes,
         r"\addlegendentry{shown as maps}",
         r"\addplot[only marks, mark=star, mark size=5pt, mark options={draw=red!80!black, line width=1pt}] coordinates {(%.6g,%.6g)};" % (JR[ic], JD[ic]),
         r"\addlegendentry{maximum turning angle}"] + labels + [r"\end{axis}", r"\end{tikzpicture}"]
    tikzfile.write(a.out + "_lcurve.tikz", L)
    print("wrote", a.out + "_maps.tikz and", a.out + "_lcurve.tikz; maps at gamma", show)
    write_table(runs, a.table or a.out + "_body.tex")


if __name__ == "__main__":
    main()
