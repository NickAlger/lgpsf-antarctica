#!/usr/bin/env python3
"""DEV1 strong-scaling plots of the GLR build breakdown ([PENCIL-GLRD-TIME]).

Writes strong_scaling.pdf / .png here:
  (a) the build total and the component groups, log-log against the node count, with ideal lines
  (b) every measured region, log-log (the CHOLMOD sub-rows zs_* dotted)
  (c) the composition of the build at each node count (stacked seconds)
  (d) the parallel efficiency of each region relative to 8 nodes
Times are the max over ranks (the time the build waits for); lines are the mean of the passes,
markers the individual passes.  Usage: python3 plot_scaling.py (after sync)."""
import glob, os, re, collections
import numpy as np
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

HERE = os.path.dirname(os.path.abspath(__file__))
row_re = re.compile(r"\[PENCIL-GLRD-TIME\] iter 0 step 1 row (\S+)\s+max\s+(\S+) mean\s+(\S+)")
tot_mean_re = re.compile(r"total max \S+ mean (\S+) s")
tot_re = re.compile(r"\[PENCIL-GLRD-TIME\] iter 0 step 1 ell (\d+): total max (\S+) mean .*nnzB max (\S+) mean (\S+)")

runs = collections.defaultdict(list)     # nodes -> list of {region: max seconds, "TOTAL": ...}
nnz = {}
ell = None
for d in sorted(glob.glob(os.path.join(HERE, "n??_p?"))):
    n = int(os.path.basename(d)[1:3]); r = {}
    for line in open(os.path.join(d, "run.log"), errors="replace"):
        m = row_re.search(line)
        if m: r[m.group(1)] = float(m.group(2)); r["mean:" + m.group(1)] = float(m.group(3))
        m2 = tot_mean_re.search(line)
        if m2: r["mean:TOTAL"] = float(m2.group(1))
        m = tot_re.search(line)
        if m:
            ell = int(m.group(1)); r["TOTAL"] = float(m.group(2))
            nnz[n] = (float(m.group(3)), float(m.group(4)))
    runs[n].append(r)
N = np.array(sorted(runs)); n0 = N[0]
mean = lambda k: np.array([np.mean([r[k] for r in runs[n]]) for n in N])
passes = lambda k: [(n, r[k]) for n in N for r in runs[n]]

GROUPS = collections.OrderedDict([
    ("F: Cholesky solves", ["zt_solve", "z_solve"]),
    ("F: sparse matvec",   ["matvec"]),
    ("orthogonalization",  ["orth_local", "orth_red"]),
    ("projection T",       ["t_gemm", "t_red", "t_scatter"]),
    ("eigensolve",         ["eig_work", "eig"]),
    ("other",              ["setup", "omega", "f_scale", "copy", "select", "check"]),
])
GCOL = {"F: Cholesky solves": "tab:blue", "F: sparse matvec": "tab:red", "orthogonalization": "tab:green",
        "projection T": "tab:purple", "eigensolve": "tab:orange", "other": "tab:gray"}
REGCOL = {}
for g, rs in GROUPS.items():
    base = matplotlib.colors.to_rgb(GCOL[g])
    for i, r in enumerate(rs):
        f = 0.35 * i / max(len(rs) - 1, 1)
        REGCOL[r] = tuple(c + (1 - c) * f for c in base)
MK = {"setup": "s", "omega": "^", "f_scale": "v", "copy": "D", "select": "x", "check": "+"}
SUB = {"zs_exch": "Alltoallv exchange", "zs_copy": "pack/unpack", "zs_local": "local tri. solves"}
LABEL = {"zt_solve": "Z^-T solve", "z_solve": "Z^-1 solve", "matvec": "B matvec (66,000 SpMVs)",
         "orth_local": "orth local GEMM/QR", "orth_red": "orth allreduce", "t_gemm": "Q^T Y GEMM",
         "t_red": "T allreduce", "t_scatter": "T scatter", "eig_work": "pdsyevd workspace",
         "eig": "pdsyevd", "setup": "setup", "omega": "random Omega", "f_scale": "M^1/2 scale + copies",
         "copy": "Y->Q copy", "select": "select", "check": "check"}

def ideal(ax, t0, **kw):
    ax.plot(N, t0 * n0 / N, ls="--", lw=0.8, **kw)

fig, axs = plt.subplots(2, 2, figsize=(15.5, 10.5))
fig.suptitle("DEV1: strong scaling of the GLR build (albmap_75, gamma 1e-2, one fixed B, one-shot ell = %d, q = 1)\n"
             "time = max over ranks; lines: mean of 2 passes, markers: each pass; dashed: ideal from %d nodes"
             % (ell, n0), fontsize=11)

# (a) total and groups
ax = axs[0, 0]
tt = mean("TOTAL")
ax.loglog(N, tt, "k-o", lw=2.2, label="build total")
ax.plot(*zip(*passes("TOTAL")), "k.", ms=4); ideal(ax, tt[0], color="k")
for g, rs in GROUPS.items():
    t = sum(mean(r) for r in rs)
    if t.max() < 0.05: continue
    ax.loglog(N, t, "-o", color=GCOL[g], label=g, ms=4)
    ideal(ax, t[0], color=GCOL[g], alpha=0.5)
ax.set_title("(a) build total and component groups")
ax.set_xlabel("nodes (48 ranks each)"); ax.set_ylabel("seconds")
ax.legend(fontsize=8, loc="lower left")

# (b) every region
ax = axs[0, 1]
for g, rs in GROUPS.items():
    for r in rs:
        t = mean(r)
        if t.max() < 0.05: continue
        ax.loglog(N, t, "-" + MK.get(r, "o"), color=REGCOL[r], ms=3.5, lw=1.4, label=LABEL[r])
        ax.plot(*zip(*passes(r)), ".", color=REGCOL[r], ms=3)
for r, ls in zip(SUB, ["-.", ":", (0, (1, 1))]):
    ax.loglog(N, mean(r), ls=ls, color="tab:blue", lw=1.2, label="  solves: " + SUB[r])
ideal(ax, mean("matvec")[0], color="tab:red", alpha=0.6)
ax.set_title("(b) every measured region (blue dash-dot / dotted: the solves' sub-parts)")
ax.set_xlabel("nodes"); ax.set_ylabel("seconds")
h, l = ax.get_legend_handles_labels()
ax.legend(h, l, fontsize=7.5, loc="upper left", bbox_to_anchor=(1.01, 1.0), title="regions (b, d)", title_fontsize=8)

# (c) composition: MEANS over ranks, which partition the build (the maxima do not add up)
ax = axs[1, 0]
x = np.arange(len(N)); bottom = np.zeros(len(N)); ttm = mean("mean:TOTAL")
for g, rs in GROUPS.items():
    t = sum(mean("mean:" + r) for r in rs)
    ax.bar(x, t, bottom=bottom, color=GCOL[g], label=g, width=0.6)
    for i in range(len(N)):
        if t[i] / ttm[i] > 0.05:
            ax.text(x[i], bottom[i] + t[i] / 2, "%.0f%%" % (100 * t[i] / ttm[i]), ha="center", va="center",
                    fontsize=8, color="white")
    bottom += t
ax.set_xticks(x); ax.set_xticklabels(["%d\n(nnz(B) max/mean %.0f)" % (n, nnz[n][0] / nnz[n][1]) for n in N], fontsize=8)
ax.set_xlabel("nodes"); ax.set_ylabel("seconds")
ax.plot(x, ttm, "k_", ms=40, mew=2, label="build total (mean over ranks)")
ax.set_title("(c) composition of the build (mean over ranks; the parts add up to the total)")
ax.legend(fontsize=8)

# (d) efficiency
ax = axs[1, 1]
for g, rs in GROUPS.items():
    for r in rs:
        t = mean(r)
        if t.max() < 0.5: continue
        ax.semilogx(N, (t[0] * n0) / (t * N), "-" + MK.get(r, "o"), color=REGCOL[r], ms=3.5, label=LABEL[r])
ax.semilogx(N, (tt[0] * n0) / (tt * N), "k-o", lw=2.2, label="build total")
ax.axhline(1, color="k", lw=0.6, ls="--")
ax.set_xticks(N); ax.set_xticklabels([str(n) for n in N]); ax.minorticks_off()
ax.set_title("(d) parallel efficiency relative to %d nodes (regions > 0.5 s)" % n0)
ax.set_xlabel("nodes"); ax.set_ylabel("efficiency  t(8)*8 / (t(N)*N)")
ax.set_ylim(0, 2.0)
for a in axs.flat[:2]:
    a.xaxis.set_minor_formatter(matplotlib.ticker.NullFormatter())
    a.set_xticks(N); a.set_xticklabels([str(n) for n in N])
    a.grid(True, which="both", alpha=0.25)
axs[1, 1].grid(True, alpha=0.25)

fig.tight_layout(rect=(0, 0, 1, 0.95))
for ext in ("pdf", "png"):
    fig.savefig(os.path.join(HERE, "strong_scaling." + ext), dpi=150)
print("wrote strong_scaling.pdf / .png")
