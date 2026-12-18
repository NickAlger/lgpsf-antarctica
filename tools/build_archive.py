#!/usr/bin/env python
"""Build the dataset's tarballs (the Texas Data Repository; dev/REPRODUCIBILITY.md, "The Zenodo record", the plan's name for it).

  tools/build_archive.py list                        which folder goes in which tarball, with sizes
  tools/build_archive.py build OUT_DIR [GROUP ...]   write OUT_DIR/<group>.tar.gz (default: every group)
  tools/build_archive.py sums OUT_DIR                OUT_DIR/SHA256SUMS (the tarballs) and OUT_DIR/FILES.sha256 (every file
                                                     inside them, by its path in the clone)

Every run of record (reproduce/runs.tsv) is in exactly one tarball, as a complete folder at its path under
results_h1exp/: unpacking a tarball in a clone's root changes no tracked file (the text record inside is the
scrubbed one git also holds).  A run goes in the first group whose prefixes match it; `figures` takes the rest,
which is every run whose binaries the figures and tables read plus the runs whose record is text only.
A group in SPLIT is written as several tarballs <group>-part<k>, divided by cumulative size along the sorted file list (so
that every file is under the repository's per-file limit); unpacking all its parts restores its folders.
Besides the runs: the plotting meshes (figures) and the inputs.  The two inputs that come from ymir-uqice (the
data file and the four production meshes, identical to tag paper-det-M) are copied to
results_h1exp/common/inputs/ymir-uqice/ (untracked) from the clone YMIR_REPO names (default ~/repos/ymir-uqice).
"""
import argparse, hashlib, os, shutil, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import inventory

R = "results_h1exp"
GROUPS = [   # (name, run prefixes, other folders)
    ("inputs",             ["B3_coords/"], ["common/inputs", "R4_area/inputs", "R9_mesh/inputs"]),
    ("restart-banks",      ["R2_newton_fn/", "R3_reg_baseline/"], []),
    ("fitdumps-R4-repeat", ["R4_area/albmap40_qc1100"], []),
    ("fitdumps-R9",        ["R9_mesh/"], []),
    ("fitdumps-R11",       ["R11_rowfit/"], []),
    ("impulses-I7",        ["I7_impulse/albmap40_map"], []),
    ("f5-iterates",        ["I3_dump/it"], []),
    ("figures",            [""], ["common/mesh"]),
]


SPLIT = {"impulses-I7": 2}     # the Texas Data Repository takes files under 4 GB (2026-12-18)


def files_in(dirs):
    """every file under the folders (paths relative to the repository root), sorted"""
    out = []
    for d in dirs:
        for dp, dns, fns in os.walk(os.path.join(ROOT, d)):
            dns[:] = sorted(x for x in dns if x != "__pycache__")
            out += [os.path.relpath(os.path.join(dp, f), ROOT) for f in sorted(fns)]
    return sorted(out)


def tarballs(g, folders):
    """[(tarball name, explicit file list or None for whole folders)] of group g"""
    if g not in SPLIT:
        return [(g, None)]
    files = files_in([os.path.join(R, d) for d in folders]); n = SPLIT[g]
    total = sum(os.path.getsize(os.path.join(ROOT, f)) for f in files)
    parts, acc = [[] for _ in range(n)], 0
    for f in files:
        k = min(n - 1, int(acc * n / total)); parts[k].append(f); acc += os.path.getsize(os.path.join(ROOT, f))
    return [("%s-part%d" % (g, k + 1), parts[k]) for k in range(n)]


def assignment():
    runs = [r["run"] for r in inventory.read_registry(os.path.join(ROOT, "reproduce", "runs.tsv"))]
    out = {g: list(extra) for g, _, extra in GROUPS}
    for run in runs:
        g = next(g for g, prefixes, _ in GROUPS if any(run.startswith(p) for p in prefixes))
        out[g].append(run)
    return out


def du(path):
    return sum(os.path.getsize(os.path.join(dp, f)) for dp, _, fns in os.walk(path) for f in fns
               if not os.path.islink(os.path.join(dp, f)))


def copy_ymir_inputs():
    ymir = os.environ.get("YMIR_REPO", os.path.expanduser("~/repos/ymir-uqice"))
    dst = os.path.join(ROOT, R, "common", "inputs", "ymir-uqice")
    os.makedirs(os.path.join(dst, "meshes"), exist_ok=True)
    shutil.copy2(os.path.join(ymir, "example/antarctica/velocitydata/ymir_albmap.nc"), dst)
    for m in (40, 50, 75, 150):
        shutil.copy2(os.path.join(ymir, "example/antarctica/meshes/ymir_albmap_%d_noshelves.p8c" % m), os.path.join(dst, "meshes"))


def build(out, groups):
    copy_ymir_inputs()
    a = assignment()
    os.makedirs(out, exist_ok=True)
    for g in groups:
        dirs = [os.path.join(R, d) for d in a[g]]
        missing = [d for d in dirs if not os.path.isdir(os.path.join(ROOT, d))]
        if missing:
            sys.exit("missing: %s" % missing)
        for name, flist in tarballs(g, a[g]):
            print("== %s: %d folders%s, %.2f GB" % (name, len(dirs), "" if flist is None else ", %d files" % len(flist),
                  (sum(du(os.path.join(ROOT, d)) for d in dirs) if flist is None else
                   sum(os.path.getsize(os.path.join(ROOT, f)) for f in flist)) / 1e9), flush=True)
            part = os.path.join(out, name + ".tar.gz.part")
            what = dirs
            if flist is not None:          # the list as a file: a pipe would deadlock against tar's output
                lst = part + ".files"
                open(lst, "wb").write(b"\0".join(x.encode() for x in flist) + b"\0")
                what = ["--null", "--files-from=" + lst]
            with open(part, "wb") as f:
                tar = subprocess.Popen(["tar", "--create", "--sort=name", "--owner=0", "--group=0", "--numeric-owner",
                                        "--exclude=__pycache__", "-C", ROOT] + what, stdout=subprocess.PIPE)
                subprocess.run(["pigz", "-6"], stdin=tar.stdout, stdout=f, check=True)
                if tar.wait():
                    sys.exit("tar failed for %s" % name)
            if flist is not None:
                os.remove(lst)
            os.replace(part, os.path.join(out, name + ".tar.gz"))
            print("   %.2f GB written" % (os.path.getsize(os.path.join(out, name + ".tar.gz")) / 1e9), flush=True)


def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for b in iter(lambda: f.read(1 << 22), b""):
            h.update(b)
    return h.hexdigest()


def sums(out):
    a = assignment()
    lines = []
    for g, _, _ in GROUPS:
        for name, flist in tarballs(g, a[g]):
            for p in (flist if flist is not None else files_in([os.path.join(R, d) for d in a[g]])):
                lines.append("%s  %s  %s" % (sha256(os.path.join(ROOT, p)), p, name))
    open(os.path.join(out, "FILES.sha256"), "w").write("\n".join(lines) + "\n")
    tars = sorted(f for f in os.listdir(out) if f.endswith(".tar.gz"))
    open(os.path.join(out, "SHA256SUMS"), "w").write("".join("%s  %s\n" % (sha256(os.path.join(out, t)), t) for t in tars))
    print("FILES.sha256: %d files; SHA256SUMS: %d tarballs" % (len(lines), len(tars)))


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    sub.add_parser("list")
    p = sub.add_parser("build"); p.add_argument("out"); p.add_argument("groups", nargs="*")
    p = sub.add_parser("sums"); p.add_argument("out")
    a = ap.parse_args()
    if a.cmd == "list":
        for g, folders in assignment().items():
            sizes = [du(os.path.join(ROOT, R, d)) for d in folders]
            print("%-20s %3d folders %7.2f GB  %s" % (g, len(folders), sum(sizes) / 1e9, " ".join(folders) if len(folders) < 8 else
                                                     " ".join(folders[:6]) + " ..."))
    elif a.cmd == "build":
        build(a.out, a.groups or [g for g, _, _ in GROUPS])
    else:
        sums(a.out)


if __name__ == "__main__":
    main()
