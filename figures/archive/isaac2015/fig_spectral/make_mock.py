#!/usr/bin/env python
"""MOCK-UP of the spectral-study figure (F7) layout from PIG-scale slice-40 data.

NOT production data.  Sources (the maintainer's notes, PIG mesh, 6557 nodes, alpha^2 = 1e-2 MAP):
  slice40_regspec.npz   lam : eigenvalues of Hr^-1 H            -> the "REG" curve (real)
  slice40_pencil.npz    lam_a: eigenvalues of (Hd_k200 + a Hr) u = mu (Hd_k20 + a Hr) u for
                        a in {0.1, 0.01, 0.001, 1e-4} -> stand-ins for the LGPSF N-ladder
                        (they are one preconditioner at four reg weights, NOT four probe counts)
Type-1 curves are CG on diag(mu) with a random RHS, i.e. synthesized from the spectra.
Row 2 ("full Hessian") repeats row 1: there is no full-Hessian spectrum at PIG scale.
"""
import os, numpy as np
import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
P = os.path.join(os.path.dirname(os.path.abspath(__file__)), "mock_data")
reg = np.load(os.path.join(P, "slice40_regspec.npz"))["lam"]
pen = np.load(os.path.join(P, "slice40_pencil.npz"))
curves = [("REG", reg, "k", ":")]
for a, lab, c in [(0.1, "LGPSF10 (stand-in: a=0.1)", "#1f77b4"), (0.01, "LGPSF25 (stand-in: a=0.01)", "#2ca02c"),
                  (0.001, "LGPSF50 (stand-in: a=0.001)", "#d62728"), (0.0001, "LGPSF100 (stand-in: a=1e-4)", "#9467bd")]:
    curves.append((lab, pen["lam_%g" % a], c, "-"))

def cg_on_spectrum(mu, kmax, seed=0):
    """CG residual history for diag(mu) x = b, random b; mu must be positive (negatives clipped)"""
    mu = np.abs(mu); rng = np.random.default_rng(seed); b = rng.standard_normal(mu.size)
    x = np.zeros_like(b); r = b.copy(); p = r.copy(); rr = r @ r; hist = [1.0]
    for _ in range(kmax):
        Ap = mu * p; al = rr / (p @ Ap); x += al * p; r -= al * Ap; rn = r @ r
        hist.append(np.sqrt(rn / (b @ b)))
        if hist[-1] < 1e-12: break
        p = r + (rn / rr) * p; rr = rn
    return np.array(hist)

fig, axs = plt.subplots(2, 2, figsize=(11, 7.6))
for row, rowlab in enumerate(["Gauss-Newton Hessian", "full Hessian"]):
    ax, bx = axs[row]
    for lab, mu, c, ls in curves:
        h = cg_on_spectrum(mu, 300, seed=1)
        ax.semilogy(np.arange(h.size), h, color=c, ls=ls, lw=1.5, label=lab)
        d = mu - 1.0; order = np.argsort(-np.abs(d)); d = d[order][:500]
        k = np.arange(1, d.size + 1)
        pos = d > 0
        bx.semilogy(k[pos], np.abs(d[pos]), ls="", marker="o", ms=2.5, color=c, label=lab if row == 0 else None)
        bx.semilogy(k[~pos], np.abs(d[~pos]), ls="", marker="o", ms=3.5, mfc="none", mec=c, mew=0.8)
    ax.set_xlabel("CG iteration $j$"); ax.set_ylabel(r"$\|\mathbf{b} - \mathbf{H}\mathbf{x}_j\| / \|\mathbf{b}\|$")
    ax.set_title("(%s) CG convergence, %s" % ("ac"[row], rowlab), fontsize=10); ax.grid(True, which="both", alpha=0.25)
    ax.set_xlim(0, 300); ax.set_ylim(1e-12, 2)
    bx.set_xlabel("$k$ (sorted by $|\\mu_k - 1|$)"); bx.set_ylabel(r"$|\mu_k - 1|$")
    bx.set_title("(%s) preconditioned spectrum, %s" % ("bd"[row], rowlab), fontsize=10); bx.grid(True, which="both", alpha=0.25)
    bx.set_xlim(0, 500)
axs[0, 0].legend(fontsize=7.5, loc="lower left")
from matplotlib.lines import Line2D
axs[0, 1].legend(handles=[Line2D([], [], marker="o", ls="", color="gray", ms=3, label=r"$\mu_k > 1$"),
                          Line2D([], [], marker="o", ls="", mfc="none", mec="gray", ms=4, label=r"$\mu_k < 1$")], fontsize=8, loc="upper right")
fig.suptitle("MOCK-UP  --  PIG-scale slice-40 data, NOT continental; row 2 repeats row 1; LGPSF curves are stand-ins", color="red", fontsize=11)
fig.text(0.5, 0.5, "MOCK-UP", color="red", alpha=0.18, fontsize=80, ha="center", va="center", rotation=25)
fig.tight_layout(rect=[0, 0, 1, 0.96])
fig.savefig("spectral_mock.pdf", dpi=150); fig.savefig("spectral_mock.png", dpi=110)
