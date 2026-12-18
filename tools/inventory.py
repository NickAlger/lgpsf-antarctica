#!/usr/bin/env python
"""The inventory of the runs of record: reproduce/runs.tsv (which runs, their stage, what they load, what reads them) joined
with each run's own record (manifest.md: tag, commits, binary, job, nodes; env_check.txt: the start time; run.log: the end).

  tools/inventory.py                       writes reproduce/INVENTORY.md
  tools/inventory.py --closure FILE        also checks that every file in FILE (one absolute path per line, e.g. the files
                                           `make locked` opened, from strace) lies in a registered run or in results_h1exp/common,
                                           a run's inputs/ folder or a tracked file

The measured wall is the time from the job's env check (written before the launch) to run.log's last write; for a folder that
held several jobs (a launch failure, then the rerun) it is the last job's.  Node-hours = nodes x that wall.  Sizes are what
this machine holds (sync.sh brings the final bank of most runs, the whole bank of a few).
"""
import argparse, collections, datetime, fnmatch, glob, os, re, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RES = os.path.join(ROOT, "results_h1exp")
STAGE_NAME = {"1": "stage 1 -- cold starts", "2": "stage 2 -- at the anchor MAP", "3": "stage 3 -- the anchor MAP on other meshes",
              "prep": "prep -- runs whose output became an input"}


def read_registry(path):
    rows = []
    for line in open(path):
        if line.startswith("#") or not line.strip() or line.startswith("run\t"):
            continue
        f = line.rstrip("\n").split("\t")
        if len(f) != 5:
            sys.exit("%s: want 5 tab-separated fields, got %d: %r" % (path, len(f), line))
        pat, stage, needs, read_by, note = f
        dirs = sorted(d for d in glob.glob(os.path.join(RES, pat)) if os.path.isdir(d) and not re.search(r"_tag[A-Z]$", d))
        if not dirs:
            sys.exit("%s: no run folder matches %s" % (path, pat))
        for d in dirs:
            rows.append(dict(run=os.path.relpath(d, RES), pattern=pat, stage=stage, needs=needs, read_by=read_by, note=note))
    seen = collections.Counter(r["run"] for r in rows)
    dup = [k for k, v in seen.items() if v > 1]
    if dup:
        sys.exit("%s: registered twice: %s" % (path, ", ".join(dup)))
    return rows


def du(path):
    if not os.path.exists(path):
        return 0
    if os.path.isfile(path):
        return os.path.getsize(path)
    return sum(os.path.getsize(os.path.join(dp, f)) for dp, _, fs in os.walk(path) for f in fs)


def human(b):
    for u, s in (("GB", 1e9), ("MB", 1e6), ("kB", 1e3)):
        if b >= s:
            return "%.3g %s" % (b / s, u)
    return "%d B" % b


def record(row):
    d = os.path.join(RES, row["run"])
    r = dict(row)
    m = os.path.join(d, "manifest.md")
    mt = open(m, errors="replace").read() if os.path.exists(m) else ""
    tag = re.search(r"^\| ymir-uqice \| (\w+)[^|]*\| (\S+) \|", mt, re.M)
    r["tag"] = tag.group(2).replace("paper-det-", "") if tag else "?"
    r["ymir"] = tag.group(1)[:8] if tag else "?"
    sha = re.search(r"^sha256 \(submit time\): (\w+)", mt, re.M)
    r["sha"] = sha.group(1)[:8] if sha else "?"
    job = re.search(r"^job (\d+) submitted (\S+)", mt, re.M)
    r["job"] = job.group(1) if job else "?"
    nr = re.search(r"^nodes (\d+), ranks (\d+), walltime (\S+)", mt, re.M)
    r["nodes"], r["ranks"], r["wall_req"] = (int(nr.group(1)), int(nr.group(2)), nr.group(3)) if nr else (0, 0, "?")
    # measured wall: the env check's time stamp -> run.log's last write
    r["wall_h"] = None
    e = os.path.join(d, "env_check.txt"); log = os.path.join(d, "run.log")
    if os.path.exists(e) and os.path.exists(log):
        s = re.search(r"env check (\S+Z)", open(e, errors="replace").read())
        if s:
            t0 = datetime.datetime.strptime(s.group(1), "%Y-%m-%dT%H:%M:%SZ").replace(tzinfo=datetime.timezone.utc).timestamp()
            r["wall_h"] = (os.path.getmtime(log) - t0) / 3600.0
    r["node_h"] = r["nodes"] * r["wall_h"] if r["wall_h"] is not None else None
    # jobs that wrote into the folder (slurm_<job>.out), and whether the run's own log is there
    r["jobs"] = sorted(set(re.findall(r"slurm_(\d+)\.out", " ".join(os.listdir(d)))))
    r["has_log"] = os.path.exists(log)
    # what this machine holds
    bank = os.path.join(d, "beta")
    its = len(glob.glob(os.path.join(bank, "beta.petsc.it[0-9]*[0-9]")))
    r["bank"] = ("all %d iterates" % its) if its else ("final" if os.path.exists(os.path.join(bank, "beta.petsc")) else "-")
    big = [("bank", du(bank)), ("fit dump", sum(du(p) for p in glob.glob(os.path.join(d, "fitdump*")))),
           ("a-priori dump", du(os.path.join(d, "apriori"))),
           ("rank dumps", sum(os.path.getsize(p) for p in glob.glob(os.path.join(d, "*.rank[0-9]*")))),
           ("vectors", sum(os.path.getsize(p) for p in glob.glob(os.path.join(d, "*.petsc"))))]
    r["big"] = ", ".join("%s %s" % (k, human(v)) for k, v in big if v > 0) or "-"
    r["size"] = du(d)
    return r


def check_closure(path, rows):
    runs = sorted((os.path.join(RES, r["run"]) + "/" for r in rows), key=len, reverse=True)
    tracked = set(subprocess.run(["git", "-C", ROOT, "ls-files", "results_h1exp"], capture_output=True, text=True).stdout.split())
    bad = collections.Counter()
    n = 0
    for p in open(path):
        p = p.strip()
        if not p.startswith(RES + "/"):
            continue
        n += 1
        rel = os.path.relpath(p, ROOT)
        if any(p.startswith(r) for r in runs) or rel in tracked or "/common/" in p or "/inputs/" in p:
            continue
        bad[os.path.dirname(os.path.relpath(p, RES))] += 1
    return n, bad


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--registry", default=os.path.join(ROOT, "reproduce", "runs.tsv"))
    ap.add_argument("--out", default=os.path.join(ROOT, "reproduce", "INVENTORY.md"))
    ap.add_argument("--closure", default=None)
    a = ap.parse_args()
    rows = [record(r) for r in read_registry(a.registry)]

    L = ["# Inventory of the runs of record", "",
         "Generated by `tools/inventory.py` from `reproduce/runs.tsv` and each run's `manifest.md` -- do not edit by hand.  Every run",
         "ran on TACC Stampede3 (SKX nodes: 48 cores, 192 GB) from `ant_map_solve` built at the tag shown (the four repositories'",
         "commits are in the manifest); the full command line of each run is its manifest's `command` block.  Wall and node-hours are",
         "measured (the job's start check to the log's last write).  Item codes: `reproduce/runs.tsv`'s header.", ""]
    # tags
    L += ["## Binaries", "", "| tag | ymir-uqice | binary sha256 | runs |", "|---|---|---|---|"]
    by_tag = collections.OrderedDict()
    for r in rows:
        by_tag.setdefault((r["tag"], r["ymir"], r["sha"]), []).append(r)
    for (t, y, s), rs in sorted(by_tag.items()):
        L.append("| %s | `%s` | `%s...` | %d |" % (t, y, s, len(rs)))
    # stages
    L += ["", "## Cost by stage", "", "| stage | runs | node-hours |", "|---|---|---|"]
    # the runs of record are read by an item; a stage-1..3 run read by nothing is kept for its data only (F5's)
    record_ = [r for r in rows if r["stage"] != "prep" and r["read_by"] != "-"]
    tot = 0.0
    for st in ("1", "2", "3"):
        rs = [r for r in record_ if r["stage"] == st]
        nh = sum(r["node_h"] or 0 for r in rs); tot += nh
        L.append("| %s | %d | %.0f |" % (STAGE_NAME[st], len(rs), nh))
    L.append("| **the runs of record** | **%d** | **%.0f** |" % (len(record_), tot))
    for name, rs in (("kept for their data only (read by no item)", [r for r in rows if r["stage"] != "prep" and r["read_by"] == "-"]),
                     (STAGE_NAME["prep"], [r for r in rows if r["stage"] == "prep"])):
        L.append("| %s | %d | %.0f |" % (name, len(rs), sum(r["node_h"] or 0 for r in rs)))
    # per run
    for st in ("1", "2", "3", "prep"):
        rs = [r for r in rows if r["stage"] == st]
        L += ["", "## " + STAGE_NAME[st], "",
              "| run | tag | job | nodes / ranks | wall h | node-h | needs | read by | on this machine |", "|---|---|---|---|---|---|---|---|---|"]
        for r in rs:
            extra_jobs = [j for j in r["jobs"] if j != r["job"]]
            held = "%s; bank %s; %s" % (human(r["size"]), r["bank"], r["big"])
            if extra_jobs:
                held += "; also slurm output of job(s) %s" % ", ".join(extra_jobs)
            if not r["has_log"]:
                held += "; NO run.log"
            L.append("| `%s` | %s | %s | %d / %d | %s | %s | %s | %s | %s |" % (
                r["run"], r["tag"], r["job"], r["nodes"], r["ranks"],
                "%.2f" % r["wall_h"] if r["wall_h"] is not None else "?",
                "%.1f" % r["node_h"] if r["node_h"] is not None else "?",
                r["needs"].replace(",", ", "), r["read_by"].replace(",", ", "), held))
        notes = collections.OrderedDict((r["pattern"], r["note"]) for r in rs if r["note"])   # one note per registry row
        if notes:
            L.append("")
            for pat, note in notes.items():
                L.append("- `%s`: %s" % (pat, note))
    if a.closure:
        n, bad = check_closure(a.closure, rows)
        L += ["", "## Closure check", "", "%d files under results_h1exp/ in `%s`; %s." % (
            n, os.path.basename(a.closure), "every one lies in a registered run, common/, an inputs/ folder or a tracked file"
            if not bad else "NOT COVERED: " + ", ".join("%s (%d)" % kv for kv in sorted(bad.items())))]
    open(a.out, "w").write("\n".join(L) + "\n")
    print("wrote %s: %d runs (%d of record, %.0f node-hours)" % (os.path.relpath(a.out, ROOT), len(rows), len(record_), tot))
    if a.closure:
        print("closure: %d files, %s" % (n, "all covered" if not bad else "NOT covered: %s" % dict(bad)))


if __name__ == "__main__":
    main()
