#!/usr/bin/env python3
"""Does the paper use the figures and tables this repository generates?  Compares every generated file that paper/figures/ has
with the copy in locked/overleaf/: .png byte for byte, .tikz / .tex up to comments and white space.

  check_figures.py [GENERATED_DIR]      (default locked/overleaf; exit code 1 if anything differs)
"""
import os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
GEN = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "..", "locked", "overleaf")
PAPER = os.path.join(HERE, "figures")


def text(path):
    """the file without comments (an unescaped % to the end of the line), as a list of its nonblank pieces"""
    s = re.sub(r"(?<!\\)%.*", "", open(path, encoding="utf-8").read()).replace(r"\Jitalic", "J")   # \Jitalic prints J
    return re.findall(r"\\[A-Za-z]+|[A-Za-z0-9.+-]+|\S", s)


bad = n = 0
for f in sorted(os.listdir(GEN)):
    p, g = os.path.join(PAPER, f), os.path.join(GEN, f)
    if not os.path.exists(p):
        print("not in the paper:", f); continue
    n += 1
    if f.endswith(".png"):
        if open(p, "rb").read() != open(g, "rb").read():
            bad += 1; print("DIFFERENT:", f)
        continue
    a, b = text(p), text(g)
    if a != b:
        bad += 1
        k = next((i for i, (x, y) in enumerate(zip(a, b)) if x != y), min(len(a), len(b)))
        print("DIFFERENT: %s\n   paper:     ... %s ...\n   generated: ... %s ..." % (f, " ".join(a[max(0, k - 6):k + 10]), " ".join(b[max(0, k - 6):k + 10])))
print("%d files compared, %d different" % (n, bad))
sys.exit(bool(bad))
