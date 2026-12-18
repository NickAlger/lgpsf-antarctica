"""pgfplots output for fig_wall_convergence (2026-11-02, Nick: the figure as TikZ code \\input by the document, so its text
and style match the document).  make_fig.py draws with matplotlib through Rec, which records every primitive it draws
(lines, marker sets, annotations) in data coordinates; write() turns the two panels' records into one standalone
tikzpicture (pgfplots groupplot).  The document needs \\usepackage{pgfplots}, \\usepgfplotslibrary{groupplots} and
\\pgfplotsset{compat=1.16}; the width is \\wallfigwidth (default \\linewidth), defined before the \\input to change it."""
import re
import numpy as np

import os as _os, sys as _sys
_sys.path.insert(0, _os.path.join(_os.path.dirname(_os.path.abspath(__file__)), "..", "..", "..", "tools"))
import tikzfile   # .tikz writes without stray spaces


LABEL_ALLOWANCE = "86pt"   # PANEL_GAP + the left panel's tick and axis labels (~47 pt with \\tiny y ticks, measured): see write()
PANEL_GAP = "38pt"         # between the panels: the right panel's tick labels and its y label


class Rec:
    """A matplotlib Axes stand-in: forwards every call and records what was drawn."""
    def __init__(self, ax):
        self.ax, self.items = ax, []

    def semilogy(self, x, y, fmt="-", **kw):
        self.items.append(("line", np.atleast_1d(x), np.atleast_1d(y), fmt, kw))
        return self.ax.semilogy(x, y, fmt, **kw)

    def plot(self, x, y, fmt="-", **kw):
        kind = "marks" if fmt in ("D", "s", "o") else "line"
        self.items.append((kind, np.atleast_1d(x), np.atleast_1d(y), fmt, kw))
        return self.ax.plot(x, y, fmt, **kw)

    def text(self, x, y, s, **kw):
        self.items.append(("text", x, y, s, kw))
        return self.ax.text(x, y, s, **kw)

    def __getattr__(self, name):          # everything else (limits, labels, grid, legend) goes straight to matplotlib
        return getattr(self.ax, name)


def _color(c, names):
    if c in ("k", "black"):
        return "black"
    if c not in names:
        names[c] = "wcrun%d" % len(names)
    return names[c]


def _coords(x, y):
    pts = ["(%.6g,%.6g)" % (a, b) for a, b in zip(x, y) if np.isfinite(a) and np.isfinite(b) and b > 0]
    return " ".join(pts)


def _tex_number(s):
    """'reaching 1.2e-01' -> 'reaching $1.2\\cdot 10^{-1}$'."""
    return re.sub(r"(\d\.\d+)e([+-])0*(\d+)", lambda m: r"$%s\cdot 10^{%s%s}$" % (m.group(1), "-" if m.group(2) == "-" else "", m.group(3)), s)


def _ticks(rec, most=6):
    """Decade ticks spaced so the panel shows at most `most` labels (2026-11-02: a taller axis got one per decade)."""
    ys = np.concatenate([np.asarray(it[2], float) for it in rec.items if it[0] in ("line", "marks")])
    ys = ys[np.isfinite(ys) & (ys > 0)]
    lo, hi = int(np.floor(np.log10(ys.min()))), int(np.ceil(np.log10(ys.max())))
    step = max(1, int(np.ceil((hi - lo) / (most - 1))))
    first = lo - (lo % step)
    tens = list(range(first, hi + 1, step))
    # ylabel near ticks places the label against the WIDEST tick label: a two-digit exponent (10^-12) is ~3 pt wider than
    # the rest and pushed the label away from the others (2026-11-02, Nick: J - J* sat twice as far out as ||g||)
    shift = ", ylabel shift=-6.5pt" if any(abs(e) >= 10 for e in tens) else ""   # the global -4pt, plus ~2.5pt for the extra digit in \\tiny
    return "ytickten={%s}%s" % (",".join(str(e) for e in tens), shift)


def _panel(rec, names, legend, xmax=np.inf):
    out = []
    for kind, x, y, fmt, kw in rec.items:
        if kind == "text":
            # the matplotlib version's note on a run past the truncated axis: the paper says it in the caption
            continue
        # a marker's run colour is its fill (color=) or, for the open circles, its edge (mec=)
        c = _color(kw.get("color", kw.get("mec", "k")), names)
        pts = _coords(x, y)
        if not pts:
            continue
        if kind == "line":
            style = ["color=%s" % c, "line width=0.9pt", "dotted" if fmt == ":" else "solid"]
            style.append("mark=*, mark size=0.9pt" if kw.get("marker") == "." else "mark=none")
            lab = kw.get("label")
            if not (legend and lab):
                style.append("forget plot")
            out.append(r"\addplot[%s] coordinates {%s};" % (", ".join(style), pts))
            if legend and lab:
                out.append(r"\addlegendentry{%s}" % lab)
        else:
            keep = np.asarray(x, float) <= xmax * 1.001       # a marker past the truncated axis (REG's switch at 13 h)
            pts = _coords(np.asarray(x)[keep], np.asarray(y)[keep])
            if not pts:
                continue
            if fmt == "s":
                m = r"mark=square*, mark size=2.2pt, mark options={fill=%s, draw=black, line width=0.3pt}" % c
            elif fmt == "D":
                m = r"mark=diamond*, mark size=2.2pt, mark options={fill=%s, draw=%s}" % (c, c)
            elif kw.get("ms", 0) >= 8:          # the GN -> full-Hessian switch
                m = r"mark=o, mark size=4pt, mark options={draw=%s, line width=1pt}" % c
            else:                                # the last-iterate estimate (open, white-filled)
                m = r"mark=*, mark size=1.8pt, mark options={fill=white, draw=%s, line width=0.6pt}" % c
            out.append(r"\addplot[only marks, %s, forget plot] coordinates {%s};" % (m, pts))
    return out


def write(path, ra, rb, xmax, ylabels, marker_entries, titles=("", "")):
    """ra, rb: the two panels' Rec; marker_entries: [(kind, text)], kind in build / switch / full / estimate / floor."""
    names = {}
    a = _panel(ra, names, legend=True, xmax=xmax); b = _panel(rb, names, legend=False, xmax=xmax)
    L = [r"% fig_wall_convergence: generated by figures/locked/wall_convergence/make_fig.py --tikz; do not edit by hand.",
         r"% Needs \usepackage{pgfplots} \usepgfplotslibrary{groupplots} \pgfplotsset{compat=1.16}.",
         r"\providecommand{\wallfigwidth}{\linewidth}",
         r"\begin{tikzpicture}"]
    for hexc, n in names.items():
        if hexc.startswith("#"):
            L.append(r"\definecolor{%s}{HTML}{%s}" % (n, hexc[1:].upper()))
    # sizes (2026-11-02, Nick: tuned for JCP's elsarticle preprint, 12pt, 390 pt): each plot box is (width - a FIXED allowance
    # for the tick and axis labels) / 2 and the gap is fixed, so the label spacing is the same at any width and only the
    # boxes scale (a wider re-typeset column just widens the boxes); aspect ~1.13 as the matplotlib version
    L += [r"\pgfmathsetlengthmacro{\wallfigbox}{(\wallfigwidth - %s) / 2}" % LABEL_ALLOWANCE,
          r"\begin{groupplot}[group style={group size=2 by 1, horizontal sep=%s}," % PANEL_GAP,
          r"  scale only axis, width=\wallfigbox, height=0.885*\wallfigbox, ylabel near ticks, ylabel shift=-4pt, ymode=log, xmin=0, xmax=%.4g," % xmax,
          r"  xlabel={wall time [h]}, grid=both, major grid style={black!15}, minor grid style={black!6},",
          r"  x tick label style={font=\scriptsize}, y tick label style={font=\tiny}, label style={font=\footnotesize}, title style={font=\footnotesize, yshift=-3pt}, unbounded coords=jump, clip bounding box=upper bound,",
          r"  legend style={font=\scriptsize, at={(0.02,0.02)}, anchor=south west, cells={anchor=west}, inner sep=1.5pt}]",
          r"\nextgroupplot[ylabel={%s}, title={%s}, %s]" % (ylabels[0], titles[0], _ticks(ra))]
    L += a + [r"\nextgroupplot[ylabel={%s}, title={%s}, %s]" % (ylabels[1], titles[1], _ticks(rb))] + b
    L.append(r"\end{groupplot}")
    sym = dict(build=r"\tikz\node[draw=black, fill=black!45, line width=0.3pt, inner sep=2pt]{};",
               switch=r"\tikz\draw[black!60, line width=1pt] (0,0) circle (4pt);",
               full=r"\tikz{\draw[black!60, line width=0.9pt] (-6pt,0)--(6pt,0); \fill[black!60] (0,2.4pt)--(1.7pt,0)--(0,-2.4pt)--(-1.7pt,0)--cycle;}",   # a path: no shapes library needed
               estimate=r"\tikz{\draw[black!60, line width=0.9pt, dotted] (-6pt,0)--(6pt,0); \draw[black!60, fill=white, line width=0.6pt] (0,0) circle (1.8pt);}",
               floor=r"\tikz{\draw[black!60, line width=0.9pt, dotted] (-6pt,0)--(6pt,0); \draw[black!60, line width=0.6pt] (0,0) circle (1.8pt);}")
    # the marker legend in rows of two (2026-11-02: one line does not fit 390 pt)
    legend = r"\hspace{1.2em}".join(r"%s\,%s" % (sym[k], t) for k, t in marker_entries)   # one line (2026-11-02, Nick)
    L += [r"\path (group c1r1.south west) -- (group c2r1.south east) node[midway, below=2.2em, font=\scriptsize] {%s};" % legend,
          r"\end{tikzpicture}"]
    tikzfile.write(path, L)
