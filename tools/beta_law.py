#!/usr/bin/env python
"""The friction law of a run, from its manifest (dev/H1EXP-PLAN.md V9), so figure scripts never
assume one.  Returns (law, low_bound, up_bound, scale_bound) for plot_beta_iterates.
stored_to_log10_si.

  - A manifest with a `law:` field (results_h1exp/common/manifest.sh writes `law: exp`;
    an arctan run would write `law: atan low-bound=.. up-bound=.. scale-bound=..`) is read.
  - An OLD manifest (results/, no `law:` field) is arctan only if its recorded command line
    selects --beta-type 3, with the bounds from the same command line.
  - Anything else fails loudly: no manifest, or a manifest that does not say.  A caller can
    then pass --law explicitly (add_law_args / resolve_law).

The path may be a run directory, its manifest.md, or a bank file in it or in its beta/
(<run>/beta/beta.petsc[.itNN]).

  python tools/beta_law.py results/R2_newton_fn/rep6       -> atan 0.315 3.15e+14 1.0
"""
import argparse
import os
import re
import sys

ISAAC2015_ATAN = (3.15e-1, 3.15e14, 1.0)      # low / up bound [Pa s/m], scale (--law atan default)


class LawError(RuntimeError):
    pass


def find_manifest(path):
    """manifest.md of the run that `path` (run dir, manifest, or bank file) belongs to."""
    p = os.path.abspath(path)
    if os.path.basename(p) == "manifest.md" and os.path.isfile(p):
        return p
    d = p if os.path.isdir(p) else os.path.dirname(p)
    if os.path.basename(d) == "beta":         # <run>/beta/beta.petsc[.itNN]
        d = os.path.dirname(d)
    m = os.path.join(d, "manifest.md")
    if os.path.isfile(m):
        return m
    raise LawError("no manifest.md for %s (looked in %s); pass --law exp|atan explicitly" % (path, d))


def _flag(cmd, name):
    v = re.findall(r"--%s\s+(\S+)" % re.escape(name), cmd)
    return v[-1] if v else None                # ymir: the later flag wins


def law_from_manifest(m):
    text = open(m, errors="replace").read()
    f = re.search(r"^law:\s*(\S+)(.*)$", text, re.M)
    if f:
        law, rest = f.group(1), f.group(2)
        if law == "exp":
            return ("exp", None, None, None)
        if law == "atan":
            kv = dict(re.findall(r"([\w-]+)=(\S+)", rest))
            try:
                return ("atan", float(kv["low-bound"]), float(kv["up-bound"]), float(kv["scale-bound"]))
            except KeyError as e:
                raise LawError("%s: 'law: atan' without %s" % (m, e))
        raise LawError("%s: unknown law '%s'" % (m, law))
    c = re.search(r"^command:\s*\n\s*```\s*\n(.*?)\n```", text, re.M | re.S)
    cmd = c.group(1) if c else ""
    if _flag(cmd, "beta-type") == "3":
        b = [_flag(cmd, k) for k in ("low-bound", "up-bound", "scale-bound")]
        if None in b:
            raise LawError("%s: --beta-type 3 without all of --low-bound/--up-bound/--scale-bound "
                           "on the command line" % m)
        return ("atan",) + tuple(float(x) for x in b)
    raise LawError("%s has no 'law:' field and its command line does not select --beta-type 3: "
                   "the law cannot be told; pass --law exp|atan explicitly" % m)


def law_from_run(path):
    m = find_manifest(path)
    return law_from_manifest(m), m


def add_law_args(ap):
    ap.add_argument("--law", choices=["exp", "atan"], default=None,
                    help="the friction law; default: read from the run's manifest (fails without one)")
    ap.add_argument("--low-bound", type=float, default=None, help="--law atan: lower bound [Pa s/m] (default 3.15e-1)")
    ap.add_argument("--up-bound", type=float, default=None, help="--law atan: upper bound [Pa s/m] (default 3.15e14)")
    ap.add_argument("--scale-bound", type=float, default=None, help="--law atan: scale (default 1)")


def resolve_law(a, path):
    """(law, lo, up, sc) from an explicit --law, else from the manifest of `path`; exits with
    the reason if neither says."""
    if a.law:
        lo, up, sc = ISAAC2015_ATAN
        law = (a.law, a.low_bound or lo, a.up_bound or up, a.scale_bound or sc) if a.law == "atan" \
            else ("exp", None, None, None)
        src = "--law"
    else:
        try:
            law, src = law_from_run(path)
        except LawError as e:
            sys.exit("beta law: %s" % e)
    print("beta law: %s (from %s)" % (fmt(law), src))
    return law


def fmt(law):
    return law[0] if law[0] == "exp" else "atan %g %g %g" % law[1:]


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description="print the friction law of a run")
    ap.add_argument("path", help="run dir, manifest.md or bank file")
    a = ap.parse_args()
    try:
        law, m = law_from_run(a.path)
    except LawError as e:
        sys.exit("beta law: %s" % e)
    print(fmt(law))
