#!/usr/bin/env python3
"""MOCK-UP of the revised F2 layout (dev/PLAN.md F2 box, Nick 2026-09-29): a 2 x 2 figure.

    left column  = bulk components (probes, row fits, GLR build)
    right column = the GLR build's parts
    top row      = log-log strong scaling (max over ranks) with ideal lines
    bottom row   = stacked bars (mean over ranks; the parts add up)

NOT PAPER DATA.  The narrative is contingent on the paper's own R10 rerun showing the same.
Sources (filled markers / solid bars = measured, open markers / hatched bars = estimated):
  probes, fits  the OLD-configuration R10 (results/R10_strong_scaling/n*_pass1), rescaled to the
                new configuration's 8-node fit job (DEV1 fit: probes 425 s, fits 823 s; the old
                8-node run had 520 / 844)
  GLR           blocking only, ell 22000: measured at 8 and 64 nodes (DEV2 'nobal'); elsewhere
                DEV2 main's non-matvec parts + the matvec model 0.6 ns x 66,000 columns x the
                heaviest rank's nnz(B) (fitted to the two measured points)
Usage: python3 make_mock_2x2.py   (writes strong_scaling_mock_2x2.pdf / .png here)"""
import glob, os, re
import numpy as np
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))   # the repo root
R10 = os.path.join(ROOT, "results", "R10_strong_scaling")
DEV1 = os.path.join(ROOT, "results_h1exp", "DEV1_glr_scaling")
DEV2 = os.path.join(ROOT, "results_h1exp", "DEV2_glr_balance")
NODES = [4, 8, 16, 32, 64]

row_re = re.compile(r"\[PENCIL-GLRD-TIME\] iter 0 step 1 row (\S+)\s+max\s+(\S+) mean\s+(\S+)")
hdr_re = re.compile(r"\[PENCIL-GLRD-TIME\] iter 0 step 1 ell \d+: total max (\S+) mean (\S+) .*nnzB max (\S+)")
pen_re = re.compile(r"\[PENCIL\] iter 0: .* t=([0-9.]+)/([0-9.]+)/")

def glr_log(f):
    r = {}
    for line in open(f, errors="replace"):
        m = row_re.search(line)
        if m: r[m.group(1)] = (float(m.group(2)), float(m.group(3)))
        m = hdr_re.search(line)
        if m: r["TOTAL"] = (float(m.group(1)), float(m.group(2))); r["nnzmax"] = float(m.group(3))
    return r

def mean_runs(files):
    rs = [glr_log(f) for f in files]
    rs = [r for r in rs if "TOTAL" in r]
    keys = set(rs[0]) - {"nnzmax"}
    out = {k: (np.mean([r[k][0] for r in rs]), np.mean([r[k][1] for r in rs])) for k in keys}
    out["nnzmax"] = np.mean([r["nnzmax"] for r in rs])
    return out

# ---- bulk: old R10 probes / fits, rescaled to the new configuration's 8-node fit job
old = {}
for d in glob.glob(os.path.join(R10, "n??_pass1")):
    n = int(os.path.basename(d)[1:3])
    for line in open(os.path.join(d, "run.log"), errors="replace"):
        m = pen_re.search(line)
        if m: old[n] = (float(m.group(1)), float(m.group(2))); break
new8 = None
for line in open(os.path.join(DEV1, "fit", "run.log"), errors="replace"):
    m = pen_re.search(line)
    if m: new8 = (float(m.group(1)), float(m.group(2))); break
probes = {n: old[n][0] * new8[0] / old[8][0] for n in NODES}
fits = {n: old[n][1] * new8[1] / old[8][1] for n in NODES}

# ---- GLR, blocking only
GROUPS = [("Cholesky solves", ["zt_solve", "z_solve"], "tab:blue"),
          ("sparse matvec", ["matvec", "bal_exch", "bal_setup"], "tab:red"),
          ("orthogonalization", ["orth_local", "orth_red"], "tab:green"),
          ("projection T", ["t_gemm", "t_red", "t_scatter"], "tab:purple"),
          ("eigensolve", ["eig_work", "eig"], "tab:orange"),
          ("other", ["setup", "omega", "f_scale", "copy", "select", "check"], "tab:gray")]
measured = {n: mean_runs(glob.glob(os.path.join(DEV2, "n%03d_p*" % n, "run_nobal.log"))) for n in (8, 64)}
main = {n: mean_runs(glob.glob(os.path.join(DEV2, "n%03d_p*" % n, "run_main.log"))) for n in NODES}
# matvec model, fitted to the measured blocking-only points (max over ranks)
coef = np.mean([(measured[n]["matvec"][0] + measured[n]["bal_exch"][0]) / measured[n]["nnzmax"] for n in (8, 64)])
mean_frac = np.mean([(measured[n]["matvec"][1] + measured[n]["bal_exch"][1]) /
                     (measured[n]["matvec"][0] + measured[n]["bal_exch"][0]) for n in (8, 64)])
glr = {}          # n -> {group: (max, mean)}, plus "TOTAL"
is_meas = {}
for n in NODES:
    g = {}
    if n in measured:
        src = measured[n]
        for name, regs, _ in GROUPS:
            g[name] = (sum(src.get(r, (0, 0))[0] for r in regs), sum(src.get(r, (0, 0))[1] for r in regs))
        g["TOTAL"] = src["TOTAL"]
        is_meas[n] = True
    else:
        src = main[n]
        for name, regs, _ in GROUPS:
            if name == "sparse matvec":
                mx = coef * src["nnzmax"]            # home-layout heaviest rank (DEV2 logs it)
                g[name] = (mx, mean_frac * mx)
            else:
                g[name] = (sum(src.get(r, (0, 0))[0] for r in regs), sum(src.get(r, (0, 0))[1] for r in regs))
        # total: DEV2 main minus its matvec phase (max) plus the model
        g["TOTAL"] = (src["TOTAL"][0] - src["matvec"][0] + g["sparse matvec"][0],
                      src["TOTAL"][1] - src["matvec"][1] - src["bal_exch"][1] - src["bal_setup"][1] + g["sparse matvec"][1])
        is_meas[n] = False
    glr[n] = g

# ---- the figure
N = np.array(NODES)
fig, axs = plt.subplots(2, 2, figsize=(14.5, 10.5))
fig.suptitle("MOCK-UP of the revised F2 layout -- NOT paper data; the narrative is contingent on the R10 rerun\n"
             "probes / fits: old-configuration R10 rescaled to the new configuration's 8-node fit job; "
             "GLR (blocking only, ell 22000): measured at 8 and 64 nodes, estimated elsewhere (open markers, hatched bars)",
             color="red", fontsize=10)
fig.text(0.5, 0.5, "MOCK-UP", color="red", alpha=0.15, fontsize=90, ha="center", va="center", rotation=25)

def loglog(ax, series, title):
    for lab, t, col, meas in series:
        t = np.array([t[n] for n in N])
        ax.loglog(N, t, "-", color=col, lw=1.8, label=lab)
        for n, v in zip(N, t):
            ax.plot(n, v, "o", color=col, mfc=col if meas(n) else "white", ms=6)
        i8 = list(N).index(8)
        ax.loglog(N, t[i8] * 8 / N, "--", color=col, lw=0.8, alpha=0.6)
    ax.set_title(title); ax.set_xlabel("nodes (48 ranks each)"); ax.set_ylabel("seconds (max over ranks)")
    ax.xaxis.set_minor_formatter(matplotlib.ticker.NullFormatter())
    ax.set_xticks(N); ax.set_xticklabels([str(n) for n in N]); ax.grid(True, which="both", alpha=0.25)
    ax.legend(fontsize=8)

def bars(ax, parts, title, meas):
    x = np.arange(len(N)); bottom = np.zeros(len(N))
    tot = np.array([sum(p[n] for _, p, _ in parts) for n in N])
    for lab, p, col in parts:
        v = np.array([p[n] for n in N])
        for i, n in enumerate(N):
            ax.bar(x[i], v[i], bottom=bottom[i], color=col, width=0.62, hatch=None if meas(n) else "//",
                   edgecolor="white" if meas(n) else "k", linewidth=0.4, label=lab if i == 0 else None)
            if v[i] / tot[i] > 0.06:
                ax.text(x[i], bottom[i] + v[i] / 2, "%.0f%%" % (100 * v[i] / tot[i]), ha="center", va="center",
                        fontsize=8, color="white", fontweight="bold")
        bottom += v
    for i in range(len(N)):
        ax.text(x[i], bottom[i] * 1.01, "%.0f s" % bottom[i], ha="center", va="bottom", fontsize=8)
    ax.set_xticks(x); ax.set_xticklabels([str(n) for n in N]); ax.set_xlabel("nodes")
    ax.set_ylabel("seconds (mean over ranks)"); ax.set_title(title); ax.legend(fontsize=8)

glr_tot_max = {n: glr[n]["TOTAL"][0] for n in N}
loglog(axs[0, 0], [("probes (50 Hessian applies = Stokes solves)", probes, "tab:cyan", lambda n: n == 8),
                   ("LG-PSF row fits", fits, "tab:olive", lambda n: n == 8),
                   ("GLR build (blocking only)", glr_tot_max, "k", lambda n: is_meas[n])],
       "(a) the preconditioner build, by bulk component")
loglog(axs[0, 1], [(name, {n: glr[n][name][0] for n in N}, col, lambda n: is_meas[n]) for name, _, col in GROUPS],
       "(b) the GLR build, by part")
# bottom-left: bulk bars (probes and fits are single numbers; their mean ~ max under the fit's balancing)
bars(axs[1, 0], [("probes", probes, "tab:cyan"), ("row fits", fits, "tab:olive"),
                 ("GLR build", {n: glr[n]["TOTAL"][1] for n in N}, "0.25")],
     "(c) the build's composition", lambda n: n == 8)
bars(axs[1, 1], [(name, {n: glr[n][name][1] for n in N}, col) for name, _, col in GROUPS],
     "(d) the GLR build's composition", lambda n: is_meas[n])
fig.tight_layout(rect=(0, 0, 1, 0.93))
for ext in ("pdf", "png"):
    fig.savefig(os.path.join(HERE, "strong_scaling_mock_2x2." + ext), dpi=150)
print("matvec model: %.3f ns per nnz per column (x 66,000 columns)" % (coef / 66000 * 1e9))
for n in N:
    print("n%-3d probes %6.0f fits %6.0f GLR %6.0f (%s) matvec %5.0f" % (n, probes[n], fits[n], glr[n]["TOTAL"][0],
          "measured" if is_meas[n] else "estimated", glr[n]["sparse matvec"][0]))
print("wrote strong_scaling_mock_2x2.pdf / .png")
