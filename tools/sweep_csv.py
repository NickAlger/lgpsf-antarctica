#!/usr/bin/env python
"""The F3 csv from the R4 area-sweep logs (ymir --pencil-fit-sweep, [PENCIL-SWEEP] lines).

  sweep_csv.py results/R4_area --out results/R4_area/sweep_results.csv [--runs r300 r500 ...]

--runs names the rung folders under the root (the paper's: its runs of record, reproduce/runs.tsv); without it, every folder.

One row per (rung, fit count): region, area_Mkm2, cut, rows, job, N, qcE, qcM, fit, fallback,
held_out_base -- the columns figures/locked/area_scaling/make_fig.py reads, plus the held-out
set's base (1000 = the standard set, 1100 = the disjoint repeat of the continental rung).
Areas are the disc areas of the 2026-09-15 study (region_stats.py); rows = the log's
"beta dofs"; job = the manifest's.
"""
import argparse, glob, os, re
AREA = {"r300": 0.279, "r500": 0.703, "r1000": 1.781, "r2000": 4.328, "albmap75": 11.949, "albmap40": 11.949}   # the albmap_40 discs (2026-10-30) have the albmap_75 discs' areas


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("root"); ap.add_argument("--out", default=None)
    ap.add_argument("--runs", nargs="+", default=None, help="the rung folders under root to read (default: all)")
    a = ap.parse_args()
    lines = ["# F3 area-scaling sweep at the paper's MAP (R2 rep6), the paper's pencil flags (surrogate a-priori),",
             "# one probe pool (hashed 0..99) per rung against 100 held-out probes; from results/R4_area/*/run.log",
             "region,area_Mkm2,cut,rows,job,N,qcE,qcM,fit,fallback,held_out_base"]
    dirs = [os.path.join(a.root, r) for r in a.runs] if a.runs else glob.glob(os.path.join(a.root, "*"))
    for d in sorted(dirs):
        log = os.path.join(d, "run.log")
        if not os.path.isdir(d) or not os.path.exists(log):
            continue
        tag = os.path.basename(d)
        region = tag.split("_")[0]; cut = "clamped" if "clamped" in tag else "free"
        rows = job = None; base = 1000
        for line in open(log, errors="replace"):
            m = re.search(r"beta dofs: (\d+)", line)
            if m: rows = int(m.group(1))
            m = re.search(r"held out \(hashed (\d+)\.\.", line)
            if m: base = int(m.group(1))
        mf = os.path.join(d, "manifest.md")
        if os.path.exists(mf):
            m = re.search(r"^job (\d+)", open(mf).read(), re.M)
            if m: job = int(m.group(1))
        for line in open(log, errors="replace"):
            m = re.search(r"\[PENCIL-SWEEP\] k=(\d+) \(\+\d+ held out\): qcE=([\d.]+) qcM=([\d.]+) nnz=\d+ fit=(\d+) fallback=(\d+)", line)
            if m:
                lines.append("%s,%.3f,%s,%d,%s,%s,%s,%s,%s,%s,%d" % (region if base == 1000 else region + "_qc%d" % base, AREA.get(region, float("nan")), cut, rows or 0, job or "", m.group(1), m.group(2), m.group(3), m.group(4), m.group(5), base))
    text = "\n".join(lines) + "\n"
    if a.out:
        open(a.out, "w").write(text); print("wrote", a.out, len(lines) - 3, "rows")
    else:
        print(text)


if __name__ == "__main__":
    main()
