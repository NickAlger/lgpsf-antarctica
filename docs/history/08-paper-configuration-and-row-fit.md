# 8. The paper's configuration and the row fit on albmap_40 (2026-09-17..10-11)

<!-- nav -->
[← 7. Scaling to the continent](07-scaling-to-the-continent.md) · [Contents](README.md) · [9. Robustness at scale: memory, failed trials, the indefinite preconditioner →](09-robustness-at-scale.md)
<!-- /nav -->

By mid-September the preconditioner worked on the whole continent (chapter 7) and the Newton schedule was settled
(chapter 6). The question of this era was what the paper should be made from: which inverse problem, which mesh, which
binary and which row fit. It began as an exercise in freezing things and ended with the production mesh refined
threefold and the row search rewritten, because the first campaign showed that the fit on the old mesh worked for the
wrong reasons.

## Binaries of record (2026-09-17)

The paper phase started on 2026-09-17 with a results specification: per table and figure, its claim, the runs it needs,
and a prototype generated from the logs. Every run of a campaign is made from a **tag**: one commit on each of the four
repositories (the inversion code ymir, lgpsf, lgpsf-hessian, ellipsoid_tree), named `paper-det-A`, `-B`, ..., and
recorded in every run's manifest. A change to the method means a new tag and a rerun of what depends on it. Each tag
first passed a **gate** (a small Pine Island run that must reproduce the previous reference, and a short run of the new
configuration against a laptop reference), and production jobs read its verdict at start. Tag A (09-18) froze the
solver; tag B (09-22) added instrumentation with an identical solver path.

## H1EXP: the paper's inverse problem (2026-09-24..26)

Tags A and B solved the development problem: a bilaplacian prior and an arctan friction law. The paper moved to a
configuration called H1EXP, first built as tag C on 09-26:

- **An H1 (Laplacian) prior**, $R(m) = \tfrac{\gamma}{2} m^T A m$, $A = K + \delta M$: $m$ the log-friction on the basal
  surface, $K$ the Laplace-Beltrami stiffness matrix, $M$ the diagonal mass matrix, $\gamma$ the regularization weight,
  $\delta = 10^{-8}\ \mathrm{km}^{-2}$ a small shift (raised in chapter 10). Isaac et al. (2015) used it for their
  deterministic inversion (and a bi-Laplacian prior for their Bayesian one); not being trace-class, it serves the deterministic paper only.
- **An exponential friction law**, $\beta = e^m$ (the arctan law of the earlier configuration remains available).
- **CHOLMOD prior solves in the preconditioner.** The pencil needs a square-root factor of the regularization Hessian;
  with the sparse Cholesky factorization $A = P^T L L^T P$ (fill-reducing permutation $P$, forced true $LL^T$),
  $Z = P^T L P$ serves, and one factor serves every $\gamma$. The regularization-only baseline (REG) keeps its
  Krylov-multigrid solves. Timings are in chapter 7.
- **Input hygiene**: missing data (-9999) filled from the nearest valid value; the geothermal heat flux used in its
  correct units. The ALBMAP heat-flux field is in mW m$^{-2}$, and the inversion code had read it as W m$^{-2}$, a
  factor of 1000 too large; the H1EXP configuration scales it by $10^{-3}$.

It was validated on the laptop on a test mesh that from here on serves every laptop gate: the **ninth mesh**, a
6,279-node sub-mesh of albmap_75 (production resolution, about 4.4 km spacing, 1% of the continent's area) on the coast
of West Antarctica, richer in fast flow than the continent. The checks: the factor against the assembled operator
($3\times10^{-16}$), finite-difference tests of gradient and Hessian, short Newton runs. The qcE target of a build (the
held-out energy error, chapter 5) was set to 0.25 in both Newton phases.

![The ninth mesh: its location (left) and its 6,279 basal nodes over the observed surface speed (right).](figures/ch08_ninth_mesh.png)

## Tags C to F and the albmap_75 campaign

Queue waits on Stampede3 averaged 12-15 hours, so runs went in **waves**, each submitted at once and read out together:
A (gate and a smoke run), B (the regularization sweep), C (repeats), D (everything that needs the MAP). Production was
on albmap_75 (about 410,000 basal nodes). Wave A led to the tags of chapter 7: the GLR sketch had saturated at 8,200
columns where the rank at $\gamma = 10^{-2}$ is about 15,000, hence the adaptive sketch and CHOLMOD column tiling (tag D,
09-28) and the blocked sparse matvec (tag E, 09-29); tag F (09-30) fixed the adjoint tolerance.

The sweep ran nine cold starts on the half-decade grid $10^0 \dots 10^{-4}$, 8 nodes each, on tag G (next section). Six
converged; at $10^{-2}$ in 30 Newton and 229 CG iterations (5.8 h); $10^{-3}$ and $3.16\times10^{-4}$ stopped at the
iteration cap. The L-curve has no sharp corner: the turning per unit arc length peaks at $3.16\times10^{-2}$ and
$10^{-2}$ (about 20 degrees each), and the maximum curvature of an interpolating spline, which can only land on a grid
point, lands on $10^{-2}$, as it had on a ninth-mesh L-curve a week earlier (run before the adjoint-tolerance fix of chapter 7). The discrepancy principle under a 10% noise
model selects nothing: the misfit floor is 10-20 times the noise level. After inspecting the fields, **we adopted
$\gamma = 10^{-2}$ on 2026-10-05**, and the sweep's own run at that value became the MAP of record.

![The albmap_75 L-curve under tag G (preliminary read-out of 2026-10-05; hollow points did not converge): no sharp corner, maximum spline curvature at $\gamma=10^{-2}$.](figures/ch08_lcurve_albmap75.png)

## Tag G: the a-priori ellipsoids simplified (2026-10-02..03)

The a-priori ellipsoid of each row comes from the screened-Poisson surrogate (chapter 7). Through tag F it carried three
corrections: the covariance divided by 4, a stretch of 1.67 in variance along the basal flow, and an older local recipe
for rows the surrogate flags. Two old fit dumps did show the fitted ellipsoids elongated along the flow (median variance
ratio about 2), the stretched prior the closer one on 70-75% of fast rows. But an A/B on the ninth mesh at loaded MAPs
($\gamma = 10^{-2}, 10^{-3}, 10^{-4}$) showed the stretch did not change the preconditioner: identical rung counts,
kept GLR ranks and CG counts, qcE within $\pm0.01$ per rung, 10% fewer nonzeros without it. The other simplifications
behaved the same. Tag G (2026-10-03) uses:

- the surrogate's second moment **as is**, with coefficient $a = 2H\eta$ (thickness $H$, viscosity $\eta$), the
  geometric mean of the membrane's longitudinal $4H\eta$ and lateral $H\eta$ couplings (it gives the surrogate's blob the
  true blob's area in the uniform case);
- **no flow stretch**, an **isotropic fallback**, and a window of 3.5 a-priori sigma (tag F's window, to 1%);
- the LG ladder **without the angular cap** (tags C-F kept angular order $\le 2$): 3-10% worse in qcE at 25 probes,
  20-25% better at 100, and a model class that converges with the probe count;
- one-sided Jacobi SVD in lgpsf, after Eigen's divide-and-conquer SVD aborted on rank-deficient folds of the uncapped
  ladder.

A cold Newton run on the ninth mesh reached the same MAP in 15 Newton and 145 CG iterations (tag F's configuration: 16
and 148). On 10-04 a blown-up first rung (qcE $4\times10^8$) was traced to one row whose fitted frame had overflowed,
its coefficient cancelling the spike; at 10 probes about 0.3-0.4% of rows shipped exploded frames and as many collapsed
ones, in every dump back to tag A. Tag G kept the fit (a change meant redoing every run); a guard went into lgpsf, off
for the paper.

## The undermeshing finding (2026-10-07)

On 2026-10-07 galleries of fitted impulse responses on albmap_75 (23 rows chosen by type: trunks, shear margins,
grounding lines, slow interior; 100 probes, drawn as assembled) showed the mesh too coarse for the LG fit. The fitted
"impulses" carried mesh artifacts; many fits placed negative lobes between nodes, where the fit never evaluates them, to
match values at the nodes; and the true response's centre often sat away from the ellipsoid centre (pinned at the
node), so modes were spent shifting it. The method worked, but not by its intended mechanism, as on the coarse Pine
Island meshes before. **The campaign was put on hold** and the queue emptied.

The test was the finer albmap_40 mesh (1,190,403 basal nodes): 31 true impulses at the interpolated MAP and a dump of
the a-priori stage with the **surrogate mean** (the first moment of the surrogate row), fitted on the laptop through
lgpsf's Python bindings:

- The fast rows are resolved on albmap_40 (minor axis 3-8 spacings); the slow interior is not (3 nodes inside one sigma).
- The albmap_75 production fit, evaluated at albmap_40 nodes, was off by 0.14-0.22 on resolved trunks but 0.9-3.4 on
  margins and slow rows at 100 probes (0.2-0.6 at 25): the misuse of modes grows with the probe count.
- The true impulse's centroid sits 15-55 km from the node on trunk and grounding-line rows (one to three sigma); the
  surrogate mean sits within 2-6 km of it, except on two-lobed or needle-shaped truths (Whillans, Totten).
- The centre is a modest lever: the surrogate mean beat the node by 8% at 50-100 probes, not at all at 25.
- Refined fitting quadrature made the kernels honest but no more accurate at the nodes on one-cell-wide rows.

![Pine Island shear margin: the albmap_75 production fit at 100 probes evaluated on albmap_40 (top right, error 3.0, a large negative lobe), against two albmap_40 fits and the truth (right column).](figures/ch08_undermeshed_pig_margin.png)

A production Newton run on albmap_40 (tag G, $\gamma = 10^{-2}$, 24 nodes; 8 do not fit in memory) converged in 15.2 h
with 51% of the wall in the row fits: windows about three times larger (the window is a physical ellipse), coarsening
that rarely triggered, and ladders refitting every row at each step of 5 probes. The production mesh moved to
albmap_40, and the fit had to get cheaper.

## The row-fit redesign (2026-10-08..09)

Measured on the albmap_40 impulses:

1. **Per-guess cold ladders.** Tag G's shared ladder refit every guess at every rung; its warm start was one extra
   candidate (neutral, 14-20% more evaluations), and its global patience let a circle that won with one Gaussian end
   the a-priori guess at the first rung. Each guess now climbs its own ladder, the a-priori one centred at the surrogate
   mean: mean error 0.498 to 0.464 at 25 probes and 0.290 to 0.254 at 100, with fewer evaluations.
2. **Coarsening** above 250 points at tolerance 0.3 (was 3,000 / 0.1): no accuracy cost, 2.4 times faster.
3. **Probe rungs in steps of 15** instead of 5: the refit work to 40 probes (the sum of rung counts) 75 instead of 175.
4. Freezing converged rows: never implemented.
5. **Window and assembly cut both at 4 sigma** (were 3.5 a-priori and 6 fitted): 0.1% of a row's energy dropped at
   production counts, a third fewer stored entries.
6. Scoring and assembling at the column owners, to balance giant windows: parked.
7. **Admissibility as rules.** On the ninth mesh the mean-centred guess alone shipped a 31 km by 8 m needle with a
   coefficient of $-2\times10^{125}$ (qcE up to $10^{10}$ at 10 probes). A floor on the frame's minor axis, containment
   counting the centre's displacement, and the baseline for rows with nothing admissible removed the blow-up, but
   bounded cancelling pairs ($|c|$ up to $2.6\times10^9$) still formed at the floor.

## The table (change 8, 2026-10-09..11)

Checking a written-down model of how the row fit should work against the code found five differences (among them one
baseline per row rather than per guess, and an early-exit certificate that stopped every ladder). We made the method
what the model says, the simplest version that still performed well. For a row at node $x$:

- **window**: the ball of radius $4\sigma_{\max}$ about $x$ ($\sigma_{\max}$ the a-priori largest semi-axis),
  coarsened above 250 points; the coarsened batch is all the fit sees;
- **guesses**: the a-priori ellipsoid at the surrogate mean, and circles of radius $h$ (local spacing), $\sigma_{\max}$
  and $3\sigma_{\max}$ at $x$, a backup for an a-priori guess that goes wrong;
- **entries**: for every admissible guess and LG level, a *fixed-frame* entry (the linear fit at the guess's frame) and
  a *fitted* one (VarPro, cold from the guess), each with the spike, scored by 5-fold cross-validation;
- **admissible**: largest semi-axis plus the centre's displacement within the window radius, smallest semi-axis at
  least 0.3 quadrature spacings at the entry's own centre; a guess failing these is not climbed;
- **ship** the admissible entry with the lowest score, ties to fewer fitted parameters; no certificate, separate
  baseline, clamp or full-window re-score.

On the ninth mesh the table's first rung was the best of all variants (qcE 0.296, change 7 0.309, tag G 0.327), the
operator 26% sparser than tag G's and the cancelling pairs gone (largest coefficient 1.4). With the floor at 0.1 the
pairs returned and rung 1 got worse.

**R11** (2026-10-10), the one validation run at the albmap_40 MAP, against that run's own tag G ladder:

| probes | 10 | 25 | 40 |
|---|---|---|---|
| the table (50 held-out probes) | 0.448 | 0.286 | 0.210 |
| tag G ladder (its own 5 held-out per rung) | 0.479 | 0.291 | 0.223 |

The held-out sets differ, so a few percent is this comparison's resolution. No rung blew up, every frame obeyed the
rules, no row dominated the error, 19% of rows shipped a fixed-frame entry, and nonzeros fell 26%. 51 rows (0.004%)
failed: their a-priori width is under a quarter spacing, so the window holds only their own node. The 40-probe fit cost
a quarter of the rank-seconds of tag G's average rung, although a work proxy says the table does more kernel
arithmetic; the mechanism was not pinned down. Projected per build, the fits fall from 72% to about 20%, and the GLR
becomes the largest component.

The finer check (10-11) fitted 531 true impulses at that MAP (23 chosen by type, 508 random nodes) through lgpsf's own
operator layer with production probes, scoring each assembled row against the truth over the whole mesh (mass-weighted
relative error, node excluded). Median errors at 10/25/50/100 probes were **0.42 / 0.28 / 0.19 / 0.13** on the random
rows and 0.68 / 0.48 / 0.35 / 0.24 on the typed ones; the fast rows converge with the count. 4% of the impulses were
zero (velocity-fixed nodes). About 30% of rows have windows under 30 nodes because their surrogate width is below the
spacing; their error stays near 0.4-0.6 at any count, the window excluding most of the impulse. Totten's three typed
rows were worst (0.88-0.95 at 100 probes): shapes the model does not have.

![The table on the Pine Island trunk at 10/25/50/100 probes, then the truth: the a-priori guess at the surrogate mean (+) wins from 50 probes on; error 0.50 to 0.10.](figures/ch08_table_pig_trunk.png)

![A resolved random row: error 0.31 to 0.09, a fixed-frame circle winning at 100 probes.](figures/ch08_table_random_row.png)

![A window-bound row: the surrogate width (0.37 km) is below the spacing, the window holds 23 nodes, and the error stays near 0.6 at every count.](figures/ch08_table_window_bound.png)

An end-to-end Newton run with the table on the ninth mesh followed tag G's path exactly (15 iterations, the same
builds, the same converged cost), with lower held-out error at every rebuild and 25-30% sparser builds. **The table was
adopted on 2026-10-11 as tag H**, and the campaign restarted on albmap_40 on 24 nodes, with seven gammas from $10^0$ to
$10^{-3}$ and the REG baseline on the same node count. Its first sweep opens chapter 9.

## What we kept

- Tags of record with a gate before production; waves of self-gating jobs; the ninth mesh for every laptop gate.
- H1EXP: H1 prior, exponential law, CHOLMOD prior factor in the preconditioner, qcE target 0.25.
- $\gamma = 10^{-2}$, from an L-curve without a sharp corner and from the fields.
- The surrogate's second moment as is ($a = 2H\eta$), no stretch, isotropic fallback; the uncapped LG ladder.
- albmap_40 as the production mesh.
- The table: four guesses, fixed and fitted entries at every level, admissibility rules, the best cross-validated
  entry ships; window and cut at 4 sigma, coarsening at 250 / 0.3, probe rungs in steps of 15.

## What we dropped, and why

- **The flow stretch, the divided covariance, the old fallback recipe**: no measurable effect on the preconditioner.
- **The angular cap**: it bounded the model class (cost 3-10% at 25 probes, gain 20-25% at 100).
- **albmap_75 for production**: undermeshed; fits worked by placing lobes between nodes.
- **Refined fitting quadrature**: honest kernels, no gain at the nodes on one-cell rows.
- **The shared ladder** (node-centred guesses, warm starts, global patience): replaced by per-guess cold ladders.
- **Steps of 5 probes, coarsening above 3,000 points, a 6-sigma cut**: work without accuracy.
- **Change 7's floor at 0.1 spacings and baseline fallback**: still produced cancelling pairs.
- **Row freezing** (never implemented), **column-owner assembly** (parked); a cap on window size was rejected because
  the window's size is physics.

## References

- T. Isaac, N. Petra, G. Stadler, O. Ghattas, Scalable and efficient algorithms for the propagation of uncertainty from
  data through inference to prediction for large-scale problems, with application to flow of the Antarctic ice sheet,
  *J. Comput. Phys.* 296 (2015) 348-368.

## Sources

- The paper's results specification and its history (2026-09-16..10-08); the tag records (tags A-H).
- The H1EXP configuration plan (2026-09-24) and the wave plan (2026-09-26..10-05).
- The campaign's day-by-day record, 2026-09-26..10-11 (waves A and B, tags C-G, the sweep and the adopted gamma, the
  degenerate-frame diagnosis, the undermeshing hold, the albmap_40 MAP run).
- The a-priori stretch check and its A/B record on the ninth mesh (2026-10-02..11), including the change 7 and table
  smokes and the first end-to-end run with the table.
- The ninth-mesh description and L-curve (2026-09-29/30).
- The albmap_40 impulse investigation (2026-10-07..11) and its 531-impulse summary.
- The row-fit redesign (2026-10-08..10), the albmap_40 campaign plan (2026-10-10/11), the R11 read-out (2026-10-10/11).
- `docs/pencil/mode_ladder.tex` (the table as implemented; tag G's ladder for the record).

<!-- nav -->
[← 7. Scaling to the continent](07-scaling-to-the-continent.md) · [Contents](README.md) · [9. Robustness at scale: memory, failed trials, the indefinite preconditioner →](09-robustness-at-scale.md)
<!-- /nav -->
