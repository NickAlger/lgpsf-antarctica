"""Write a generated .tikz file so that \\input-ing it adds no stray space (2026-11-02).

In a paragraph, every line outside a tikzpicture that does not end in % becomes a space: the \\providecommand /
\\definecolor / \\pgfmathsetlengthmacro lines before \\begin{tikzpicture} and the newline after \\end{tikzpicture} pushed
centred figures sideways by ~4 pt each (up to 60 pt in fig_lg_modes).  write() ends every such line with %; lines
inside a picture are left as they are (TikZ ignores the spaces there)."""


def protect(lines):
    out, depth = [], 0
    for l in lines:
        s = l.rstrip()
        depth += s.count(r"\begin{tikzpicture}")
        inside = depth > 0
        depth -= s.count(r"\end{tikzpicture}")
        bare = s and not s.lstrip().startswith("%") and not s.endswith("%")
        if bare and (not inside or s.endswith(r"\end{tikzpicture}")):
            s += "%"
        out.append(s)
    return out


def write(path, lines):
    """the lines joined by newlines, each line outside a picture ended with %"""
    with open(path, "w") as f:
        f.write("\n".join(protect(lines)) + "\n")


def ellipse_plot(style, cx, cy, a, b, theta_deg, samples=73):
    """An ellipse inside a pgfplots axis as a parametric \\addplot in DATA coordinates: centre (cx, cy), semi-axes a, b,
    the a-axis at theta_deg.  (2026-11-03: drawing it in a scope with x={(axis direction cs:1,0)} broke in Overleaf's
    pgfplots 1.18 -- lines, then nothing -- while 1.16 drew it; data coordinates are computed by pgfplots itself and are
    safe in any version.  The area figure's circles were always drawn this way.)"""
    import math
    c, s = math.cos(math.radians(theta_deg)), math.sin(math.radians(theta_deg))
    return (r"\addplot[%s, domain=0:360, samples=%d, forget plot] ({%.4f + %.5f*cos(x) - %.5f*sin(x)}, {%.4f + %.5f*cos(x) + %.5f*sin(x)});"
            % (style, samples, cx, a * c, b * s, cy, a * s, b * c))
