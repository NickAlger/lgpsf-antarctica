"""23 candidate impulse points by type (PLAN M3) from the I3 dump at the anchor MAP, and the FITTED impulse
responses (the dump's row kernels) at them from the R4c fit dump at 100 probes; plus 100 random nodes.
  python3 candidates.py <outdir>      (run from the repo root; writes cands.npy, fitted_impulses_k100.png, impulse_candidates_map.png)
Record of 2026-10-06; the chosen points go to I7_impulse/points.txt."""
import sys, os, glob, re
import numpy as np
sys.path.insert(0, "tools")
import basalmesh, fitdump as fd
from scipy.spatial import cKDTree
import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
import matplotlib.tri as mtri
from matplotlib.patches import Ellipse
S = sys.argv[1]
x, y, tri, _ = basalmesh.load()
files = sorted(glob.glob("results_h1exp/I3_dump/map/surf.rank*"), key=lambda f: int(re.search(r"rank(\d+)$", f).group(1)))
s = np.vstack([np.loadtxt(f) for f in files]); idx = cKDTree(s[:, :2]).query(np.c_[x, y])[1]
sp = np.hypot(s[idx, 3], s[idx, 4]) * 1e3; mask = s[idx, 10] > 0.5
tree = cKDTree(np.c_[x, y]); h = tree.query(np.c_[x, y], k=2)[0][:, 1]
# boundary loops: outer (grounding line / margin) vs inner (nunataks)
e = basalmesh.boundary_edges(tri)
import collections
adj = collections.defaultdict(list)
for a, b in e: adj[a].append(b); adj[b].append(a)
seen = set(); loops = []
for v0 in adj:
    if v0 in seen: continue
    loop = []; st = [v0]
    while st:
        v = st.pop()
        if v in seen: continue
        seen.add(v); loop.append(v); st.extend(u for u in adj[v] if u not in seen)
    loops.append(np.array(loop))
loops.sort(key=len, reverse=True)
outer = loops[0]; inner = [l for l in loops[1:] if len(l) >= 12]
print("boundary loops: outer %d nodes; %d inner loops with >= 12 nodes (largest %s)" % (len(outer), len(inner), [len(l) for l in inner[:6]]))
d_out = cKDTree(np.c_[x[outer], y[outer]]).query(np.c_[x, y])[0]
inner_pts = np.concatenate(inner) if inner else np.array([], int)
d_in = cKDTree(np.c_[x[inner_pts], y[inner_pts]]).query(np.c_[x, y])[0] if len(inner_pts) else np.full(x.size, 1e9)
# speed gradient (shear) on the mesh: least-squares gradient over the 8 nearest neighbours
nb = tree.query(np.c_[x, y], k=9)[1][:, 1:]
gx = np.zeros(x.size); gy = np.zeros(x.size)
for k in range(x.size):
    dx = x[nb[k]] - x[k]; dy = y[nb[k]] - y[k]; ds = sp[nb[k]] - sp[k]
    A = np.c_[dx, dy]; g, *_ = np.linalg.lstsq(A, ds, rcond=None); gx[k], gy[k] = g
grad = np.hypot(gx, gy)          # m/a per km
cands = []
def add(name, i): cands.append((name, int(i)))
regions = [("Pine Island", -1610, -273), ("Thwaites", -1552, -468), ("Whillans", -484, -551), ("Byrd", 406, -966),
           ("Totten", 2253, -1096), ("Lambert", 1660, 676), ("Recovery", -448, 861), ("Slessor", -418, 1068)]
for name, cx, cy in regions:
    near = np.array([i for i in tree.query_ball_point([cx, cy], 60.0) if mask[i]])
    i_tr = near[np.argmax(sp[near])]; add(name + " trunk", i_tr)
    # shear margin: the largest speed gradient within 60 km, at least 8 km from the trunk and not on the boundary
    cand = near[(np.hypot(x[near] - x[i_tr], y[near] - y[i_tr]) > 8) & (d_out[near] > 10)]
    if len(cand): add(name + " shear margin", cand[np.argmax(grad[cand])])
# near the grounding line: fast nodes within 6 km of the outer boundary, one per region
for name, cx, cy in regions[:5]:
    near = np.array([i for i in tree.query_ball_point([cx, cy], 80.0) if mask[i] and d_out[i] < 6])
    if len(near): add(name + " grounding line", near[np.argmax(sp[near])])
# near nunataks: the fastest nodes within 5 km of an inner loop, well inland
cand = np.where((d_in < 5) & mask & (d_out > 40))[0]
order = cand[np.argsort(-sp[cand])]
taken = []
for i in order:
    if all(np.hypot(x[i] - x[j], y[i] - y[j]) > 150 for j in taken): taken.append(i)
    if len(taken) == 3: break
for n, i in enumerate(taken): add("near a nunatak %d" % (n + 1), i)
# slow interior
for name, cx, cy in (("slow interior A", 1187, -847), ("slow interior B", 595, 369), ("slow interior C", -600, 200)):
    near = np.array([i for i in tree.query_ball_point([cx, cy], 40.0) if mask[i]])
    add(name, near[np.argmin(np.abs(sp[near] - np.median(sp[near])))])
# 100 more at random NODES (Nick, 2026-10-06): uniform over the node index, without replacement, so the sample
# follows the mesh density (the margins and the fast outlets, where the mesh is fine).  Spatially uniform darts
# were tried first and landed almost all on the coarse interior.  Seeded, so the set is reproducible.
rng = np.random.default_rng(20261006)
darts = [int(i) for i in rng.choice(x.size, size=100, replace=False)]
print("random nodes: 100 drawn uniformly over the %d node indices without replacement (seed 20261006)" % x.size)
n_typed = len(cands)
for n, i in enumerate(darts): add("random %03d" % (n + 1), i)
print("%-26s %8s %8s %9s %8s %9s %9s" % ("candidate", "x km", "y km", "obs m/a", "grad", "to margin", "to nunatak"))
for name, i in cands:
    print("%-26s %8.0f %8.0f %9.0f %8.1f %9.0f %9.0f" % (name, x[i], y[i], sp[i], grad[i], d_out[i], min(d_in[i], 9999)))
# fitted impulses at the candidates from the R4c dump at 100 probes, AS ASSEMBLED: the row's kernel at the
# mesh nodes of its deployed support (the window, an a-priori ellipsoid at 3.5 sigma, intersected with the
# fitted ellipsoid at tau_assemble = 6 sigma; lgpsf assemble_sparse), zero elsewhere; drawn on the mesh.
# Dashed: the window; dotted: the 6-sigma fitted ellipse; solid: the 1-sigma fitted ellipse.
tag, d, modes = fd.load("results_h1exp/R4_area/albmap75_qc1100/fitdump/fit", k=100)
tau = d["hdr"]["tau_assemble"]
gid2row = {g: r for r, g in enumerate(d["gid"])}
T = tri.triangles
def ell_patch(S, c, nsig, **kw):
    w_, v_ = np.linalg.eigh(S); ang = np.degrees(np.arctan2(v_[1, 1], v_[0, 1]))
    return Ellipse((c[0], c[1]), 2 * nsig * np.sqrt(w_[1]), 2 * nsig * np.sqrt(w_[0]), angle=ang, fill=False, **kw)
degenerate = []      # rows whose support holds no node, or whose fitted sigma exceeds the window
def gallery(sel, out, ncol, panel, fs):
    n = len(sel); nrow = -(-n // ncol)
    fig, axs = plt.subplots(nrow, ncol, figsize=(panel * ncol, (panel + 0.35) * nrow), squeeze=False)
    for k, (name, i) in enumerate(sel):
        ax = axs.flat[k]; r = gid2row.get(i); ax.set_xticks([]); ax.set_yticks([])
        if r is None or not d["has_model"][r]:
            ax.text(0.5, 0.5, "baseline row" if r is not None else "no row", ha="center", va="center", fontsize=fs, transform=ax.transAxes)
            ax.set_title("%s (%.0f, %.0f) km, %.0f m/a" % (name, x[i], y[i], sp[i]), fontsize=fs); continue
        W = d["W"][r]; wc = d["wc"][r]; Sf = d["Sf"][r][[0, 1, 1, 2]].reshape(2, 2); smax = np.sqrt(np.linalg.eigvalsh(Sf).max())
        half = 1.08 * max(np.sqrt(W[0, 0]), np.sqrt(W[1, 1]), 1.0)              # the window's bounding box
        box = (np.abs(x - wc[0]) < half + 15) & (np.abs(y - wc[1]) < half + 15)
        keep = box[T].all(axis=1)
        val = np.zeros(x.size); val[box] = fd.impulse(d, modes, r, x[box], y[box])
        nsup = int((val != 0).sum()); vmax = np.abs(val[box]).max()
        if nsup == 0:
            degenerate.append((name, i, smax, half)); vmax = 1.0
            ax.text(0.5, 0.5, "support holds\nno node", ha="center", va="center", fontsize=fs + 1, color="#c0392b", transform=ax.transAxes)
        elif smax > half:
            degenerate.append((name, i, smax, half))
        ax.tripcolor(mtri.Triangulation(x, y, T[keep]), val, cmap="RdBu_r", vmin=-vmax, vmax=vmax, shading="gouraud", rasterized=True)
        ax.add_patch(ell_patch(W, wc, 1.0, ec="k", ls="--", lw=0.7))
        ax.add_patch(ell_patch(Sf, d["mu"][r], tau, ec="k", ls=":", lw=0.7))
        ax.add_patch(ell_patch(Sf, d["mu"][r], 1.0, ec="k", lw=0.7))
        ax.plot(x[i], y[i], "k+", ms=5); ax.set_aspect("equal"); ax.set_xlim(wc[0] - half, wc[0] + half); ax.set_ylim(wc[1] - half, wc[1] + half)
        ax.set_title("%s\n(%.0f, %.0f) km, %.0f m/a\n%d modes, sigma %.1f km, %d nodes, half %.0f km" % (name, x[i], y[i], sp[i], len(modes[d["mode_set"][r]]), smax, nsup, half), fontsize=fs)
    for k in range(n, nrow * ncol): axs.flat[k].set_visible(False)
    fig.suptitle("Fitted impulse responses as assembled (row kernel at the mesh nodes of the deployed support), R4c dump at 100 probes, anchor MAP.\n"
                 "dashed: the window (a-priori ellipsoid, 3.5 sigma); dotted: the fitted ellipsoid at tau = %g; solid: the fitted 1-sigma ellipse; the title's count = nodes in the row" % tau, fontsize=9)
    fig.tight_layout(); fig.savefig(out, dpi=110); plt.close(fig)
gallery(cands[:n_typed], os.path.join(S, "fitted_impulses_k100.png"), 5, 3.2, 6.5)
gallery(cands[n_typed:], os.path.join(S, "fitted_impulses_random_k100.png"), 10, 2.0, 5)
for name, i, smax, half in degenerate:
    r = gid2row[i]
    print("degenerate fit: %s at (%.0f, %.0f) km, %.0f m/a: fitted sigma %.1f km against a window half-width of %.0f km, fitted centre %.1f km from the node, %d modes"
          % (name, x[i], y[i], sp[i], smax, half, np.hypot(d["mu"][r][0] - x[i], d["mu"][r][1] - y[i]), len(modes[d["mode_set"][r]])))
# locator (typed: green with names; random: blue numbers) and the record of the random points
fig2, ax = plt.subplots(figsize=(11, 9.5)); ax.scatter(x[::8], y[::8], c=np.log10(np.maximum(sp[::8], 1)), s=0.3, cmap="magma", lw=0)
for name, i in cands[:n_typed]: ax.plot(x[i], y[i], "o", mfc="none", mec="#00c853", ms=7); ax.annotate(name, (x[i], y[i]), fontsize=6, color="#00c853", xytext=(4, 3), textcoords="offset points")
for name, i in cands[n_typed:]: ax.plot(x[i], y[i], "s", mfc="none", mec="#1e88e5", ms=5); ax.annotate(name.split()[1].lstrip("0"), (x[i], y[i]), fontsize=5, color="#1e88e5", xytext=(3, 2), textcoords="offset points")
ax.set_aspect("equal"); ax.set_title("candidate impulse points on the observed speed (log10 m/a): 23 typed (green), 100 random nodes (blue)"); fig2.savefig(os.path.join(S, "impulse_candidates_map.png"), dpi=110)
with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "random_points.txt"), "w") as f:
    f.write("# 100 impulse candidates at random NODES of the albmap_75 basal mesh (uniform over the node index, without replacement,\n"
            "# numpy default_rng seed 20261006; the sample follows the mesh density).  columns: index, node (gid), x km, y km, observed speed m/a\n")
    for name, i in cands[n_typed:]: f.write("%s %d %.3f %.3f %.1f\n" % (name.split()[1], i, x[i], y[i], sp[i]))
np.save(os.path.join(S, "cands.npy"), np.array([(name, i, x[i], y[i], sp[i]) for name, i in cands], dtype=object), allow_pickle=True)
print("wrote", os.path.join(S, "fitted_impulses_k100.png"), "and the random gallery / map / random_points.txt")
