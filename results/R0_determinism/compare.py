#!/usr/bin/env python
"""R0: compare the builds' summary lines and the fit dumps bitwise.  Run on the laptop after
results/common/sync.sh R0_determinism --big."""
import glob, hashlib, os, re, sys
here = os.path.dirname(os.path.abspath(__file__))
logs = sorted(glob.glob(os.path.join(here, "job*", "build*.log")))
for L in logs:
    t = open(L, errors="replace").read()
    p = re.search(r"\[PENCIL\] iter \d+: (.*)", t); g = re.search(r"\[PENCIL-GLRD\] iter \d+: (.*)", t)
    print(os.path.relpath(L, here)); print("   ", p.group(1) if p else "NO [PENCIL]"); print("   ", g.group(1)[:110] if g else "NO [PENCIL-GLRD]")
dumps = sorted(glob.glob(os.path.join(here, "job*", "fitdump*")))
def digest(d):
    h = hashlib.sha256()
    for f in sorted(glob.glob(os.path.join(d, "*"))): h.update(open(f, "rb").read())
    return h.hexdigest()[:16]
for d in dumps: print(os.path.relpath(d, here), digest(d) if os.listdir(d) else "(empty)")
