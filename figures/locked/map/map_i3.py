#!/usr/bin/env python
"""Prototype of F4 (the MAP: beta, observed speed, modelled speed, misfit) and the Amundsen
sector zoom with a quiver.

Inputs (all on the continental basal node set, in --save-beta order):
  --bank BETA.petsc                MAP beta (the law from the run's manifest, or --law)
  --dump FIELDDUMP_PREFIX          basal coords (+ the surface dump with uobs, matched by xy)
  --mesh BASAL_MESH_PREFIX         exact basal mesh for plotting
  --umodel UX.petsc UY.petsc       modelled surface velocity at the MAP [km/a] (from I3); if
                                   absent, the panel shows a labelled stand-in or nothing
PROTOTYPE stand-in: --umodel-standin UX UY (e.g. the a-priori dump's BASAL-trace velocity).
"""
import argparse, glob, os, re, sys
import numpy as np
import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.colors import LogNorm
from scipy.spatial import cKDTree
import os, sys
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools")); sys.path.insert(0, ROOT)
import stamp; stamp.install()   # LGA_STAMP banner (Makefile), no-op when unset
import basalmesh
from plot_beta_iterates import read_vec, stored_to_log10_si
from beta_law import add_law_args, resolve_law

GAP = 5e-4          # km/a: the ini's obs-min-speed, below which the mosaic has no data
ZOOM = (-1850, -1050, -750, 150)   # Amundsen sector [km]

def vec(p): return np.fromfile(p, dtype=">f8", offset=8)

def load_uobs(prefix, bx, by):
    files = sorted(glob.glob(prefix + "_surf.rank*"), key=lambda f: int(re.search(r"rank(\d+)$", f).group(1)))
    s = np.vstack([np.loadtxt(f) for f in files])
    dist, idx = cKDTree(s[:, :2]).query(np.c_[bx, by])       # nearest surface node to each basal node
    return s[idx, 3], s[idx, 4]

def load_dump(d, bx, by):
    """PRODUCTION (I3, ymir --spectral dump): <d>/surf.rank* with x y z uobs3 umodel3 mass mask;
    returns uobs (x, y), umodel (x, y), mask at the nearest surface node of each basal node"""
    files = sorted(glob.glob(os.path.join(d, "surf.rank*")), key=lambda f: int(re.search(r"rank(\d+)$", f).group(1)))
    if not files:
        sys.exit("no surf.rank* files in " + d)
    s = np.vstack([np.loadtxt(f) for f in files])
    dist, idx = cKDTree(s[:, :2]).query(np.c_[bx, by])
    return (s[idx, 3], s[idx, 4]), (s[idx, 6], s[idx, 7]), s[idx, 10] > 0.5

def speed_panel(ax, tri, ux, uy, title, vmin=1.0, vmax=3000.0):
    sp = np.hypot(ux, uy) * 1e3                               # m/a
    sp = np.where(sp < GAP * 1e3, np.nan, sp)
    pc = ax.tripcolor(tri, np.clip(sp, vmin, vmax), norm=LogNorm(vmin, vmax), cmap="magma", shading="gouraud", rasterized=True)
    ax.set_title(title, fontsize=9)
    return pc

def quiver(ax, x, y, ux, uy, box, step=35.0, vmin=0.0):
    """direction-only arrows on a regular grid of spacing `step` km inside box"""
    x0, x1, y0, y1 = box
    gx = np.arange(x0 + step / 2, x1, step); gy = np.arange(y0 + step / 2, y1, step)
    GX, GY = np.meshgrid(gx, gy)
    d, i = cKDTree(np.c_[x, y]).query(np.c_[GX.ravel(), GY.ravel()])
    ok = (d < step) & (np.hypot(ux[i], uy[i]) > GAP)
    sp = np.hypot(ux[i], uy[i]); ok &= sp > vmin                  # arrows only on moving ice (> vmin km/a)
    ax.quiver(GX.ravel()[ok], GY.ravel()[ok], (ux[i] / sp)[ok], (uy[i] / sp)[ok], color="white",
              scale=40, width=0.003, headwidth=3.5, headlength=4, pivot="mid", alpha=0.95)

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--bank", required=True); ap.add_argument("--uobs", default=None, help="PROTOTYPE: field-dump prefix whose _surf.rank* files carry uobs")
    ap.add_argument("--dump", default=None, help="PRODUCTION: an I3 dump directory (surf.rank* with uobs, umodel, mask) -- replaces --uobs / --umodel")
    ap.add_argument("--mesh", default=basalmesh.DEFAULT)
    ap.add_argument("--umodel", nargs=2, default=None); ap.add_argument("--umodel-standin", nargs=2, default=None)
    ap.add_argument("--out", default="map"); ap.add_argument("--quiver-min", type=float, default=0.0, help="km/a; arrows only above this speed"); ap.add_argument("--log-range", type=float, nargs=2, default=(8.5, 13.8))
    add_law_args(ap)
    a = ap.parse_args()
    law = resolve_law(a, a.bank)
    x, y, tri, _ = basalmesh.load(a.mesh)
    beta = stored_to_log10_si(read_vec(a.bank, x.size), *law)
    um = None; um_title = None
    if a.dump:
        (uox, uoy), um, mask = load_dump(a.dump, x, y)
        uox = np.where(mask, uox, 0.0); uoy = np.where(mask, uoy, 0.0)    # no data -> blank (the GAP rule)
        um_title = "MAP surface speed [m/a]"; a.umodel = True
    elif a.uobs:
        uox, uoy = load_uobs(a.uobs, x, y)
    else:
        sys.exit("give --dump (production) or --uobs (prototype)")
    if a.dump:
        pass
    elif a.umodel:
        um = (vec(a.umodel[0]), vec(a.umodel[1])); um_title = "MAP surface speed [m/a]"
    elif a.umodel_standin:
        um = (vec(a.umodel_standin[0]), vec(a.umodel_standin[1])); um_title = "STAND-IN: modelled BASAL speed at k=37 [m/a]"
    # ---- F4: 2 x 2
    fig, axs = plt.subplots(2, 2, figsize=(9.6, 8.6))
    pcb = axs[0, 0].tripcolor(tri, beta, vmin=a.log_range[0], vmax=a.log_range[1], cmap="viridis", shading="gouraud", rasterized=True)
    axs[0, 0].set_title(r"MAP $\log_{10}$ basal drag coefficient [Pa s/m]", fontsize=9)
    fig.colorbar(pcb, ax=axs[0, 0], fraction=0.035, pad=0.02).ax.tick_params(labelsize=7)
    pcs = speed_panel(axs[0, 1], tri, uox, uoy, "observed surface speed [m/a]  (Rignot mosaic; gaps blank)")
    fig.colorbar(pcs, ax=axs[0, 1], fraction=0.035, pad=0.02).ax.tick_params(labelsize=7)
    if um is not None:
        pcs = speed_panel(axs[1, 0], tri, um[0], um[1], um_title)
        fig.colorbar(pcs, ax=axs[1, 0], fraction=0.035, pad=0.02).ax.tick_params(labelsize=7)
    else:
        axs[1, 0].text(0.5, 0.5, "MAP surface speed\n(needs I3)", ha="center", va="center", transform=axs[1, 0].transAxes)
    if a.umodel:
        rel = (np.hypot(*um) - np.hypot(uox, uoy)) / np.maximum(np.hypot(uox, uoy), GAP)
        rel = np.where(np.hypot(uox, uoy) < GAP, np.nan, rel)
        pcm = axs[1, 1].tripcolor(tri, rel, vmin=-0.5, vmax=0.5, cmap="RdBu_r", shading="gouraud", rasterized=True)
        axs[1, 1].set_title(r"relative speed misfit $(|u_{\rm MAP}| - |u_{\rm obs}|)/|u_{\rm obs}|$", fontsize=9)
        fig.colorbar(pcm, ax=axs[1, 1], fraction=0.035, pad=0.02).ax.tick_params(labelsize=7)
    else:
        axs[1, 1].text(0.5, 0.5, "relative speed misfit\n(needs I3: modelled surface speed at the MAP)", ha="center", va="center", transform=axs[1, 1].transAxes)
    for ax in axs.ravel():
        ax.set_aspect("equal"); ax.set_xticks([]); ax.set_yticks([])
        for s in ax.spines.values(): s.set_visible(False)
        ax.set_xlim(-2700, 2700); ax.set_ylim(-2400, 2400)
    fig.subplots_adjust(left=0.01, right=0.97, top=0.96, bottom=0.01, wspace=0.05, hspace=0.08)
    fig.savefig(a.out + "_f4.pdf", dpi=150); fig.savefig(a.out + "_f4.png", dpi=110)
    # ---- Amundsen zoom: beta | observed speed + quiver
    x0, x1, y0, y1 = ZOOM
    fig, axs = plt.subplots(1, 2, figsize=(10.5, 5.2))
    pcb = axs[0].tripcolor(tri, beta, vmin=a.log_range[0], vmax=a.log_range[1], cmap="viridis", shading="gouraud", rasterized=True)
    axs[0].set_title(r"MAP $\log_{10}$ basal drag coefficient [Pa s/m]", fontsize=9)
    fig.colorbar(pcb, ax=axs[0], fraction=0.04, pad=0.02).ax.tick_params(labelsize=7)
    pcs = speed_panel(axs[1], tri, uox, uoy, "observed surface speed [m/a]; arrows: flow direction")
    quiver(axs[1], x, y, uox, uoy, ZOOM, vmin=a.quiver_min)
    fig.colorbar(pcs, ax=axs[1], fraction=0.04, pad=0.02).ax.tick_params(labelsize=7)
    for ax in axs:
        ax.set_aspect("equal"); ax.set_xlim(x0, x1); ax.set_ylim(y0, y1)
        ax.set_xlabel("x [km]", fontsize=8); ax.tick_params(labelsize=7)
    axs[0].set_ylabel("y [km]", fontsize=8)
    fig.tight_layout()
    fig.savefig(a.out + "_zoom.pdf", dpi=150); fig.savefig(a.out + "_zoom.png", dpi=110)

if __name__ == "__main__":
    main()
