#!/usr/bin/env python
"""Remove the TACC account details from the run records before they are published.

Three kinds of detail, LEARNED from the records themselves (this file names none of them):
  - account paths  /<fs>/<project>/<user>[/stampede3]  ->  $WORK (work2 + stampede3), $STOCKYARD (work, work2), $HOME (home1),
                   $SCRATCH (scratch)
  - the user name  (the <user> of those paths), wherever else it occurs (e.g. "written ... by <user>", PETSc's "by <user> on")
                   ->  <user>
  - the allocation (#SBATCH -A <name>, --account=<name>, SBATCH_ACCOUNT=<name>), wherever it occurs  ->  <allocation>
The project number is replaced only inside an account path (as a bare number it also occurs in data).
Once the records are scrubbed there is nothing left to learn: set LGA_SCRUB_DETAILS to a private file (kept outside the
repository) of lines "user|project|allocation <value>", and its values are added to the learned ones; lines
"text <value>" add strings that scan looks for but apply does not replace (e.g. a laptop path).

  tools/scrub.py learn                     what the records hold (masked); the sources are every manifest*.md and job.slurm
                                           under results_h1exp/ and results/
  tools/scrub.py scan PATH...              every file under PATH (binary files too) that still holds a learned detail; exit 1 if any
  tools/scrub.py mirror --out DIR          DIR/results_h1exp: a mirror of results_h1exp/ in which every file of the runs of record
                                           (reproduce/runs.tsv) that holds a detail is a scrubbed copy and everything else a
                                           symlink (small files beside the runs are copies, so that a make run into the mirror
                                           never writes through a link into this tree); for `make locked-check RES=DIR/results_h1exp`
  tools/scrub.py apply FILE...             scrub text files in place

A binary file that holds a detail cannot be scrubbed: scan and mirror report it, and mirror fails.
"""
import argparse, glob, mmap, os, re, shutil, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RES = os.path.join(ROOT, "results_h1exp")
PATH_RE = re.compile(rb"/(home1|work2|work|scratch\d*)/(\d{4,6})/([A-Za-z][A-Za-z0-9_]{3,})")
ALLOC_RE = re.compile(rb"(?:#SBATCH\s+(?:-A\s*|--account[= ])|SBATCH_ACCOUNT=|\bidev\b[^\n]*?\s-A\s+)([A-Za-z][A-Za-z0-9_-]{3,})")
PLACEHOLDERS = {b"$WORK", b"<allocation>", b"<user>"}


EXTRA_TEXT = set()


def learn():
    users, projects, allocs = set(), set(), set()
    global EXTRA_TEXT
    for base in (RES, os.path.join(ROOT, "results")):
        for p in glob.glob(os.path.join(base, "**", "manifest*.md"), recursive=True) + \
                 glob.glob(os.path.join(base, "**", "job.slurm"), recursive=True):
            b = open(p, "rb").read()
            for m in PATH_RE.finditer(b):
                projects.add(m.group(2)); users.add(m.group(3))
            for m in ALLOC_RE.finditer(b):
                if m.group(1) not in PLACEHOLDERS and not m.group(1).startswith(b"$"):
                    allocs.add(m.group(1))
    extra = os.environ.get("LGA_SCRUB_DETAILS")
    if extra:
        sets = {b"user": users, b"project": projects, b"allocation": allocs, b"text": EXTRA_TEXT}
        for line in open(extra, "rb").read().split(b"\n"):
            if line.strip():
                kind, value = line.split(None, 1)
                sets[kind].add(value.strip())
    return users, projects, allocs


class Scrubber:
    def __init__(self):
        self.users, self.projects, self.allocs = learn()
        if not self.users:
            sys.exit("scrub: no account path found in the records -- nothing to learn (already scrubbed?)")
        alt = lambda xs: b"|".join(re.escape(x) for x in sorted(xs, key=len, reverse=True))
        self.path = re.compile(rb"/(home1|work2|work|scratch\d*)/(?:" + alt(self.projects) + rb")/(?:" + alt(self.users) +
                               rb")(/stampede3)?")
        lits = self.users | self.allocs
        self.any = re.compile(alt(lits | EXTRA_TEXT) + rb"|/(?:" + alt(self.projects) + rb")/(?:" + alt(self.users) + rb")")
        self.user = re.compile(alt(self.users))
        self.alloc = re.compile(alt(self.allocs)) if self.allocs else None

    def describe(self):
        mask = lambda x: x[:2].decode() + "*" * (len(x) - 4) + x[-2:].decode()
        return "users %s, projects %s, allocations %s" % (
            [mask(x) for x in sorted(self.users)], [mask(x) for x in sorted(self.projects)], [mask(x) for x in sorted(self.allocs)])

    def text(self, b):
        def path(m):
            fs, stampede = m.group(1), m.group(2)
            if fs == b"work2" and stampede:
                return b"$WORK"
            base = {b"home1": b"$HOME", b"work2": b"$STOCKYARD", b"work": b"$STOCKYARD"}.get(fs, b"$SCRATCH")
            return base + (stampede or b"")
        b = self.path.sub(path, b)
        b = self.user.sub(b"<user>", b)
        if self.alloc:
            b = self.alloc.sub(b"<allocation>", b)
        return b

    def holds(self, p):
        """True if the file holds a learned detail (read through mmap: works for multi-GB binaries)."""
        if os.path.getsize(p) == 0:
            return False
        if p.endswith(".gz"):                                  # compressed: search the decompressed text
            import gzip
            with gzip.open(p, "rb") as f:
                return self.any.search(f.read()) is not None
        with open(p, "rb") as f, mmap.mmap(f.fileno(), 0, access=mmap.ACCESS_READ) as m:
            return self.any.search(m) is not None


def is_text(p):
    with open(p, "rb") as f:
        return b"\0" not in f.read(65536)


def walk_files(paths):
    for p in paths:
        if os.path.isfile(p):
            yield p
        else:
            for dp, dns, fns in os.walk(p):
                dns.sort()
                for f in sorted(fns):
                    yield os.path.join(dp, f)


def cmd_scan(s, paths):
    bad = [p for p in walk_files(paths) if not os.path.islink(p) and s.holds(p)]
    for p in bad:
        print("%s %s" % ("TEXT  " if is_text(p) else "BINARY", os.path.relpath(p)))
    print("scan: %d file(s) hold an account detail" % len(bad), file=sys.stderr)
    return 1 if bad else 0


def registered_runs():
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import inventory
    return {os.path.join(RES, r["run"]) for r in inventory.read_registry(os.path.join(ROOT, "reproduce", "runs.tsv"))}


def cmd_mirror(s, out):
    runs = registered_runs()
    ancestors = {os.path.dirname(r) for r in runs}
    for r in runs:
        d = os.path.dirname(r)
        while d.startswith(RES) and d != RES:
            d = os.path.dirname(d); ancestors.add(d)
    ancestors.add(RES)
    dst_root = os.path.join(out, "results_h1exp")
    if os.path.exists(dst_root):
        sys.exit("mirror: %s exists; remove it first" % dst_root)
    stats = {"scrubbed": 0, "linked": 0, "copied": 0, "binary_with_detail": []}

    def run_dir(src, dst):          # a run of record: every file checked; clean ones and clean subtrees linked
        os.makedirs(dst)
        for e in sorted(os.listdir(src)):
            sp, dp = os.path.join(src, e), os.path.join(dst, e)
            if os.path.isdir(sp) and not os.path.islink(sp):
                files = list(walk_files([sp]))
                if any(s.holds(f) for f in files):
                    run_dir(sp, dp)
                else:
                    os.symlink(sp, dp); stats["linked"] += 1
            elif s.holds(sp):
                if not is_text(sp):
                    stats["binary_with_detail"].append(sp); os.symlink(sp, dp)
                else:
                    open(dp, "wb").write(s.text(open(sp, "rb").read())); shutil.copystat(sp, dp); stats["scrubbed"] += 1
            else:
                os.symlink(sp, dp); stats["linked"] += 1

    def other_dir(src, dst):        # an ancestor of runs: descend; anything else is linked, small files copied
        os.makedirs(dst, exist_ok=True)
        for e in sorted(os.listdir(src)):
            sp, dp = os.path.join(src, e), os.path.join(dst, e)
            if sp in runs:
                run_dir(sp, dp)
            elif sp in ancestors:
                other_dir(sp, dp)
            elif os.path.isfile(sp) and os.path.getsize(sp) < 50e6:
                shutil.copy2(sp, dp); stats["copied"] += 1
            else:
                os.symlink(sp, dp); stats["linked"] += 1

    other_dir(RES, dst_root)
    print("mirror %s: %d files scrubbed, %d links, %d small files copied" % (
        dst_root, stats["scrubbed"], stats["linked"], stats["copied"]))
    if stats["binary_with_detail"]:
        print("BINARY FILES WITH AN ACCOUNT DETAIL (not scrubbable):\n  " + "\n  ".join(stats["binary_with_detail"]))
        return 1
    return 0


def cmd_apply(s, files):
    n = 0
    for p in files:
        if not s.holds(p):
            continue
        if not is_text(p):
            print("BINARY, not scrubbed: %s" % p); continue
        b = open(p, "rb").read(); open(p, "wb").write(s.text(b)); n += 1
    print("apply: %d file(s) scrubbed" % n)
    return 0


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    sub.add_parser("learn")
    p = sub.add_parser("scan"); p.add_argument("paths", nargs="+")
    p = sub.add_parser("mirror"); p.add_argument("--out", required=True)
    p = sub.add_parser("apply"); p.add_argument("files", nargs="+")
    a = ap.parse_args()
    s = Scrubber()
    print("learned: " + s.describe(), file=sys.stderr)
    if a.cmd == "learn":
        return 0
    if a.cmd == "scan":
        return cmd_scan(s, a.paths)
    if a.cmd == "mirror":
        return cmd_mirror(s, a.out)
    return cmd_apply(s, a.files)


if __name__ == "__main__":
    sys.exit(main())
