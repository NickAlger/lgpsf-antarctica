#!/usr/bin/env python3
"""DEV2 read-out against DEV1: tables (stdout) and dev2_scaling.pdf / .png.

Configurations: DEV1 = plain column loop, home layout, 1D eigensolve grid; DEV2 main = balance +
block + 2D grid; DEV2 noblk / nobal at 8 and 64 nodes.  Times: max over ranks (what the build
waits for), mean of the two passes.  Composition: means over ranks (they partition the build).
Usage: python3 readout.py (after sync)."""
import glob, os, re, collections
import numpy as np
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

HERE = os.path.dirname(os.path.abspath(__file__))
RES = os.path.dirname(HERE)
row_re = re.compile(r"\[PENCIL-GLRD-TIME\] iter 0 step 1 row (\S+)\s+max\s+(\S+) mean\s+(\S+) bytes (\S+) calls (\S+)")
tot_re = re.compile(r"\[PENCIL-GLRD-TIME\] iter 0 step 1 ell \d+: total max (\S+) mean (\S+) s \| mem MB range (\S+) T (\S+) eig (\S+)")
bal_re = re.compile(r"\[PENCIL-GLRD-BAL\] iter 0 step 1: .*home (\S+) matvec layout (\S+)")
mem_re = re.compile(r"Maximum \(over computational time\) process memory:\s+total (\S+) max (\S+)")

def load(f):
    r = {}
    for line in open(f, errors="replace"):
        m = row_re.search(line)
        if m: r[m.group(1)] = [float(x) for x in m.groups()[1:]]
        m = tot_re.search(line)
        if m: r["TOTAL"] = [float(m.group(1)), float(m.group(2)), 0, 0]; r["mem_eig"] = float(m.group(5))
        m = bal_re.search(line)
        if m: r["imb"] = (float(m.group(1)), float(m.group(2)))
        m = mem_re.search(line)
        if m and "rss_total" not in r: r["rss_total"] = float(m.group(1)); r["rss_max"] = float(m.group(2))
    return r if "TOTAL" in r else None

runs = collections.defaultdict(list)          # (config, nodes) -> [run dicts]
for f in glob.glob(os.path.join(RES, "DEV1_glr_scaling", "n??_p?", "run.log")):
    r = load(f)
    if r: runs[("DEV1", int(f.split(os.sep)[-2][1:3]))].append(r)
for f in glob.glob(os.path.join(HERE, "n*_p*", "run_*.log")):
    r = load(f)
    if r: runs[(os.path.basename(f)[4:-4], int(f.split(os.sep)[-2][1:4]))].append(r)

def val(cfg, n, key, i=0):
    rs = runs.get((cfg, n))
    if not rs or key not in rs[0]: return np.nan
    return np.mean([r[key][i] for r in rs])
nodes = lambda cfg: sorted(n for c, n in runs if c == cfg)

TOP = ["setup", "omega", "f_scale", "zt_solve", "matvec", "z_solve", "orth_local", "orth_red", "copy",
       "t_gemm", "t_red", "t_scatter", "eig_work", "eig", "select", "bal_setup", "bal_exch", "check"]
GROUPS = collections.OrderedDict([
    ("F: Cholesky solves", ["zt_solve", "z_solve"]),
    ("F: sparse matvec (incl. layout moves)", ["matvec", "bal_exch", "bal_setup"]),
    ("orthogonalization", ["orth_local", "orth_red"]),
    ("projection T", ["t_gemm", "t_red", "t_scatter"]),
    ("eigensolve", ["eig_work", "eig"]),
    ("other", ["setup", "omega", "f_scale", "copy", "select", "check"]),
])
GCOL = dict(zip(GROUPS, ["tab:blue", "tab:red", "tab:green", "tab:purple", "tab:orange", "tab:gray"]))

# ---------------- tables
print("BUILD TOTAL (s, max over ranks, mean of passes)")
allN = sorted(set(nodes("DEV1")) | set(nodes("main")))
print("%-8s" % "nodes" + "".join("%9d" % n for n in allN))
for cfg in ("DEV1", "main", "noblk", "nobal"):
    print("%-8s" % cfg + "".join("%9.1f" % val(cfg, n, "TOTAL") if (cfg, n) in runs else "%9s" % "-" for n in allN))
print("\nDEV2 main, per region (s, max over ranks)")
Nm = nodes("main")
print("%-11s" % "region" + "".join("%8d" % n for n in Nm))
for r in TOP + ["TOTAL"]:
    t = [val("main", n, r) for n in Nm]
    if np.nanmax(t) >= 0.05: print("%-11s" % r + "".join("%8.1f" % x for x in t))
print("\nEFFECTS at 8 and 64 nodes (s, max over ranks; matvec+exch = the matvec phase, max and mean)")
for n in (8, 64):
    for cfg in ("DEV1", "nobal", "noblk", "main"):
        if (cfg, n) not in runs: continue
        mv = val(cfg, n, "matvec") + (0 if cfg == "DEV1" else val(cfg, n, "bal_exch"))
        mvm = val(cfg, n, "matvec", 1) + (0 if cfg == "DEV1" else val(cfg, n, "bal_exch", 1))
        imb = runs[(cfg, n)][0].get("imb", (np.nan, np.nan))
        print("  n%-3d %-6s total %6.1f | matvec+exch max %6.1f mean %6.1f | eig %5.1f | nnz max/mean in matvec layout %5.2f"
              % (n, cfg, val(cfg, n, "TOTAL"), mv, mvm, val(cfg, n, "eig"), imb[1] if cfg != "DEV1" else float("nan")))
print("\nMEMORY (DEV2 main): per node = sum of rank peaks / nodes; max rank peak")
for n in Nm:
    rs = runs[("main", n)]
    print("  n%-3d %6.1f GB/node   max rank %.2f GB" % (n, np.mean([r["rss_total"] for r in rs]) / n / 1e9, np.mean([r["rss_max"] for r in rs]) / 1e9))

# ---------------- plots
fig, axs = plt.subplots(2, 2, figsize=(15.5, 10.5))
fig.suptitle("DEV2 vs DEV1: the GLR build with the nnz-balanced + blocked matvec and the 2D eigensolve grid\n"
             "(albmap_75, gamma 1e-2, DEV1's B, one-shot ell = 22000; time = max over ranks, mean of 2 passes; dashed: ideal)",
             fontsize=11)
ax = axs[0, 0]
for cfg, sty, lab in (("DEV1", "k-o", "DEV1: plain (column loop, home layout, 1D grid)"),
                      ("main", "r-o", "DEV2 main: balance + block + 2D grid")):
    N = np.array(nodes(cfg)); t = np.array([val(cfg, n, "TOTAL") for n in N])
    ax.loglog(N, t, sty, lw=2, label=lab)
    ax.loglog(N, t[list(N).index(8)] * 8 / N, sty[0] + "--", lw=0.8)
for cfg, mk, lab in (("noblk", "s", "DEV2 balance only (no block)"), ("nobal", "^", "DEV2 block only (no balance)")):
    N = nodes(cfg); ax.loglog(N, [val(cfg, n, "TOTAL") for n in N], mk, color="tab:blue" if cfg == "noblk" else "tab:green", ms=8, label=lab)
ax.set_title("(a) build total"); ax.set_xlabel("nodes (48 ranks each)"); ax.set_ylabel("seconds"); ax.legend(fontsize=8)

ax = axs[0, 1]
N = np.array(Nm)
for g, rs in GROUPS.items():   # MEANS over ranks: a max of matvec plus a max of the exchange
    t = sum(np.array([val("main", n, r, 1) for n in N]) for r in rs)   # would count the waiting twice
    ax.loglog(N, t, "-o", color=GCOL[g], label=g, ms=4)
    ax.loglog(N, t[list(N).index(8)] * 8 / N, "--", color=GCOL[g], lw=0.7, alpha=0.6)
N1 = np.array(nodes("DEV1"))
ax.loglog(N1, [val("DEV1", n, "matvec", 1) for n in N1], ":", color="tab:red", lw=1.5, label="DEV1 matvec (for reference)")
ax.loglog(N1, [val("DEV1", n, "eig", 1) for n in N1], ":", color="tab:orange", lw=1.5, label="DEV1 eigensolve, 1D grid")
ax.set_title("(b) DEV2 main by component group (mean over ranks)"); ax.set_xlabel("nodes"); ax.set_ylabel("seconds")
ax.legend(fontsize=7.5)

ax = axs[1, 0]
x = np.arange(len(N)); bottom = np.zeros(len(N)); ttm = np.array([val("main", n, "TOTAL", 1) for n in N])
for g, rs in GROUPS.items():
    t = sum(np.array([val("main", n, r, 1) for n in N]) for r in rs)
    ax.bar(x, t, bottom=bottom, color=GCOL[g], label=g, width=0.6)
    for i in range(len(N)):
        if t[i] / ttm[i] > 0.05:
            ax.text(x[i], bottom[i] + t[i] / 2, "%.0f%%" % (100 * t[i] / ttm[i]), ha="center", va="center", fontsize=8, color="white")
    bottom += t
imb = [runs[("main", n)][0]["imb"][1] for n in N]
ax.set_xticks(x); ax.set_xticklabels(["%d\nnnz %.2f" % (n, b) for n, b in zip(N, imb)], fontsize=8)
ax.set_title("(c) DEV2 main: composition (mean over ranks; the parts add up)"); ax.set_xlabel("nodes (below: nnz max/mean in the matvec layout)"); ax.set_ylabel("seconds")
ax.legend(fontsize=7.5)

ax = axs[1, 1]
for g, rs in GROUPS.items():
    t = sum(np.array([val("main", n, r, 1) for n in N]) for r in rs)   # means, as (b)
    i8 = list(N).index(8)
    ax.semilogx(N, t[i8] * 8 / (t * N), "-o", color=GCOL[g], ms=4, label=g)
tt = np.array([val("main", n, "TOTAL") for n in N]); i8 = list(N).index(8)
ax.semilogx(N, tt[i8] * 8 / (tt * N), "k-o", lw=2.2, label="DEV2 build total")
t1 = np.array([val("DEV1", n, "TOTAL") for n in N1])
ax.semilogx(N1, t1[0] * 8 / (t1 * N1), "k:o", lw=1.2, label="DEV1 build total")
ax.axhline(1, color="k", lw=0.6, ls="--"); ax.set_ylim(0, 2.6)
ax.set_title("(d) parallel efficiency relative to 8 nodes (groups: means; totals: max)"); ax.set_xlabel("nodes"); ax.set_ylabel("t(8)*8 / (t(N)*N)")
ax.legend(fontsize=7.5)
for a in axs.flat:
    if a is not axs[1, 0]:
        a.xaxis.set_minor_formatter(matplotlib.ticker.NullFormatter())
        a.set_xticks(N); a.set_xticklabels([str(n) for n in N]); a.grid(True, which="both", alpha=0.25)
fig.tight_layout(rect=(0, 0, 1, 0.94))
for ext in ("pdf", "png"):
    fig.savefig(os.path.join(HERE, "dev2_scaling." + ext), dpi=150)
print("\nwrote dev2_scaling.pdf / .png")
