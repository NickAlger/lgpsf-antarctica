# 7. Scaling to the continent (2026-08-13..09-30)

<!-- nav -->
[← 6. The Newton strategy, from three controllers to GN-then-full](06-newton-strategy.md) · [Contents](README.md) · [8. The paper's configuration and the row fit on albmap_40 →](08-paper-configuration-and-row-fit.md)
<!-- /nav -->

The method of chapters 3-6 ran on Pine Island meshes of up to 25,000 basal nodes on one laptop. This chapter takes it to
the whole Antarctic ice sheet on a supercomputer, in two steps: in August every stage was distributed and the pipeline
moved into a public library (part A); in September it met the continent on Stampede3 (part B).

## Part A: distribute and extract (2026-08-13..18)

By mid-August the pipeline of chapters 5 and 6 worked on the Pine Island meshes, but on one MPI rank only: the row fits
were serial and the GLR's small dense eigenproblem was replicated. Part A covers the six days, all on the laptop (at most
4 ranks), in which every stage was distributed and the result moved into the public library lgpsf-hessian.

The meshes are one Pine Island family, labelled by family number: 1504 (6557 basal nodes, the mesh of chapters 3-5),
2457 (10371) and 6179 (25295). Unless stated, runs are warm builds on the 2457 mesh near the MAP point, and the "step
gradient" is the gradient norm after one Newton step, a cheap readout of preconditioner quality.

### Tier A, then Tier B: distributing the fit (2026-08-13)

The inversion code (ymir) was always an MPI code; $n = 1$ had been enforced only around the serial fit. **Tier A** lifted
that guard and kept the fit serial: probe responses were gathered to rank 0, which ran the threaded lgpsf row fits and
scattered the assembled matrix back. Two changes made rank counts comparable: the GLR's Gaussian sketch was drawn from a
hash of (seed, global row, column), so it no longer depended on the partition, and the coarsest prior-solver level
gained a redundant dense factorization. The $n = 1$ fit was bitwise unchanged; at $n = 2, 4$ the QC and spectrum agreed
at printed precision. Across $n$ such gates are statistical (probe responses carry reduction-order noise); within one
$n$, reruns are bitwise. The 2457 build fell from 765 s to 501 s at $n = 4$: probes (3D Stokes solves) scaled by 1.83,
the GLR by 1.28, and the serial fit was the Amdahl floor by design. The production options asked algebraic multigrid to
repartition its coarse levels, which needs ParMETIS; rather than keep a second options file, we installed it.

![The basal trace of the mesh partition at n = 2 and n = 4 (2457 mesh): balanced, mostly contiguous parts with ragged interfaces and small enclaves.](figures/ch07_basal_partition.png)

**Tier B** made the fit itself distributed. Serially, the sparsity comes from a dual-tree join of the rows' ellipsoid
footprints against the points (ellipsoid_tree). Distributed, a rank needs the points in its halo, but finding the halo
is itself such a join. The adopted design separates a conservative candidate step from the exact join: each rank
publishes a cut of at most about 100 boxes from the box tree over its own footprints (tight around enclaves, a few MB
allgathered even at 1024 ranks); each rank pushes its points that fall in remote boxes to the row owners, in one sparse
exchange per rebuild with the communication graph discovered, not assumed; the row owner runs the unchanged serial join
and fit. Loose boxes cost bandwidth, never correctness. The join was written for a rectangular operator (rows own
footprints in the column domain), with the square case a specialization, so footprints far from their rows (an
advection-diffusion test case) need nothing new. Two requirements came out of it: a-priori footprints must be
conservative, and the row partition is a free load-balancing knob.

A synthetic-operator test gave a fitted matrix bitwise identical to the serial fit at $n = 1, 2, 4$, weighted
symmetrization included. The re-baseline in the inversion code (with the energy QC of chapter 5, which this work
triggered) gave qcE 0.1637 at $n = 1$ and 0.1638 at $n = 4$, identical spectra, and step gradients 3.72e-2 and
3.64e-2; about 2% became the noise band for single-step comparisons. We then **retired Tier A** (the distributed fit is
the path at every $n$) and switched off the post-processing tail of the Gaussian-PSF pipeline, which still ran after
every optimization and crashed intermittently at $n = 4$.

### Which probes to fit with (2026-08-13..14)

lgpsf whitens internally, so the probe covariance is the user's choice. We compared $L^2$ white noise $z = M^{-1/2}w$
("A") with coordinate-i.i.d. probes $z = w$ ("B"), $w$ standard normal and $M$ the lumped mass, always scoring with
white-noise held-out probes in the mass-weighted metric. The first 2457 reading favoured B: qcE 0.305 against 0.248 at
$k = 25$, step gradient 4.11e-2 against 3.72e-2. On a toy disk mesh with a dense truth, qcE tracked the exact error
within 8%, fit A's error was mesh independent, and each family won in its own norm.

On the real Hessian the difference was one place: 83% of the A-B difference energy sat in 10 rows, all within 15 km of
an ultra-refined pocket near the domain edge, among the strongest rows of the operator. Against true rows from unit
applies, B was 2-4 times better there. Repeating the A/B on the 1504 and 6179 meshes (energy ratio A/B over 50 held-out
probes; above 1 means white noise worse):

| mesh | basal nodes | energy ratio A/B | rows tied within 2% |
|---|---|---|---|
| 1504 | 6557 | 0.945 | 6.5% |
| 2457 | 10371 | 2.05 | 8.8% |
| 6179 | 25295 | 1.068 | 78% |

![2457 mesh, k = 25: per-row error of the white-noise fit minus the coordinate-i.i.d. fit; the absolute difference is one pocket (red: white noise worse), while in relative terms the coordinate fit is worse on the coarse margins (blue).](figures/ch07_probe_errmap_2457.png)

The 2457 "pocket tax" was a non-monotone spike. The same pocket held the largest differences on all three meshes, but
only at 2457 were they one-sided. Our reading: there the pocket's point spread functions sit at the local mesh scale,
where white noise's per-node variance $1/m_i$ hurts barely resolved rows; refinement resolves them and the choice stops
mattering. (The 1504 and 6179 states were interpolated, hence rougher; a probe-count sweep also showed the ordering
flipping with $k$.)

![6179 mesh, same comparison: the pocket's differences are mixed in sign and the two fits agree on most rows.](figures/ch07_probe_errmap_6179.png)

Overall, coordinate-i.i.d. probes did marginally better, and their small advantage shrank as the mesh was refined. We
adopted **white-noise probes** with the mass-matrix scaling anyway, because they are the mathematically correct choice:
$z = M^{-1/2}w$ is the discretization of $L^2$ white noise, so the fit is mesh independent, while coordinate-i.i.d.
probes change their meaning with the mesh. The watch item: one-sided pockets in such a map flag rows resolved at or below the
mesh scale.

### The T-matrix study (2026-08-14)

The GLR's last replicated object was the projected matrix $T = Q^T F Q$ (chapter 5's notation), $\ell \times \ell$ on
every rank: 3.2 GB per rank at continental widths $\ell \sim 2\times10^4$. Could it be compressed instead of
distributed? A dump at $\ell = 2200$ said no. The spectrum had not decayed by $\ell$ ($|\lambda|$ from 8973 to 1 only at
mode 2136, so the sketch was rank-limited); rows were not diagonally dominant (median off-diagonal to diagonal ratio
16); mean $|T_{ij}|$ fell only 1.5 decades across all band offsets; an off-diagonal block had numerical rank 989 of 1100
at $10^{-2}$. $T$ is a generic dense symmetric matrix: the answer at scale is a distributed dense eigensolver.

![The projected matrix T at ell = 2200: a slow spectral tail, no band structure, full-rank off-diagonal blocks.](figures/ch07_tmatrix.png)

### The distributed GLR (2026-08-16..17)

The design (the distributed GLR note) partitions the feature space $\mathbb{R}^\ell$ by feature index, never by mesh.
Panel-blocked BCGS2 orthogonalization never forms a Gram matrix; $T$ is reduced panel by panel into a 2D block-cyclic
layout; ScaLAPACK `pdsyevd` leaves the eigenvectors $V$ in place; and $U = QV_{:,\mathcal K}$ is applied implicitly, since
forming it would need $V$ replicated. Incremental extension (hashed columns continuing past $\ell$, $T$ bordered using
the symmetry of $F$) turns the unknown rank into a stopping criterion. The $|\Lambda|$ flip stays, and one
eigendecomposition still serves every shift.

The implementation, glrd, passed six gated slices (A-F): orthonormality to 1e-14, the eigensolve equal to the
replicated one to 1e-15, kept count and qcE equal end to end, and a build at $\ell = 2000$ extended by 200 equal to a
one-shot $\ell = 2200$ build to the last printed digit. The reference ScaLAPACK crashed on any 2D process grid: an empty
broadcast piece became a zero-byte BLACS datatype, and MPICH 4.2 divided zero by zero computing its density. BLACS's old
`ZeroByteTypeBug` build flag fixed it; the default grid stayed 1xP for portability.

A soak run from a cold start ($n = 4$, four builds) converged in 18 Newton iterations with no memory growth, and glrd
became the default. A reproduction at $n = 1$ on the slice-62 build schedule matched the old engine's final cost to all
seven printed digits (7.695867), in 12 Newton iterations against 14 and 631 linearized Stokes solves against 767 (18%
fewer); the deeper energy-QC ladders paid for themselves in shorter solves.

### The cross-rank-count offset (2026-08-17)

The $n = 4$ soak converged to a cost 5.9e-4 (relative) below the $n = 1$ runs, reproducibly (7.691326 against
7.695867), and the offset was present at iteration 0. Tightening the forward solves by two decades left it bitwise
unchanged. Node-wise dumps showed coordinates, $\beta$, masses and the regularization term identical across $n$, while
the synthetic observations differed at every node, not just at partition interfaces. The cause: the observations are a
forward solve at the true $\beta$, and the thin-sheet Stokes operator (condition number about $10^8$) has a
residual-flat set of states about $10^{-3}$ wide; solves at different $n$ take different multigrid paths and settle at
different points of it, all at relative residual $10^{-11}$. Each run minimizes its own consistent objective. Freezing
the observations removed about 60% of the gap; the rest is the same effect in every state solve. We closed it as
intrinsic solver-state indeterminacy, not a bug, with standing rules: compare absolute costs only at fixed $n$, freeze
observations in twin experiments, and do not terminate much below a gradient of $10^{-5}$. The cross-n solver-frame note
has the details.

### Extraction into lgpsf-hessian (2026-08-17..18)

The pipeline then moved into the public library lgpsf-hessian, redesigned around three objects: a distributed,
dimension-generic fit with caller-supplied a-priori ellipsoids (the glaciology recipe stayed in the inversion code); a
prior object for $R = ZM^{-1}Z$; and a GLR object with replicated and ScaLAPACK backends that solves, applies, samples,
and computes log-determinants and spectral functions. The superseded corrections layer of chapter 5 and the serial fit
were left behind. The library's tests run at $n = 1, 2, 4$ against dense references, in 2D and 3D. The inversion code
now calls it through a thin adapter, and the reproduction on the switched binary landed on 7.695867 at $n = 1$ and
7.691326 at $n = 4$, exact to printed digits.

## Part B: the continent on Stampede3 (2026-08-30..09-30)

By the end of August the pipeline ran under MPI and lived in lgpsf-hessian (part A). September asked whether it would
hold up on the whole Antarctic ice sheet: 3,785,889 state and 409,545 basal unknowns on the `albmap_75` mesh, the mesh
of the continental problem of Isaac et al. (2015). Most of the month went into making a pencil build affordable there:
the prior solves inside the GLR stage, the per-row fit, and the a-priori ellipsoids that size the fit's windows.
Chapter 6 covers the Newton schedule settled in the same runs (the CG-budget rebuild trigger, the switch at
$\mathrm{rel}_g=10^{-1}$, the GN pencil, saddle-free Newton).

Notation as in chapters 5-6: the *pencil* is the preconditioner; a build is probes, then the per-row LG fit, then the
GLR *engine*, whose F stage applies the prior inverse to blocks of sketch columns; qcE is the held-out energy error of
the fitted operator; $\mathrm{rel}_g=\|g\|/\|g_0\|$.

### Bring-up and the scaling sweep (2026-08-30)

On Stampede3 the golden n=4 Pine Island run reproduced the laptop reference's final cost, 7.691326, to the printed
digits. Swept over n = 1 to 32 ranks, its wall fell from 1445 s to 166 s. Probes (647 to 58 s) and the engine (265 to
34 s) scaled normally; the fit did not (114 s at n=1, 22.5 s at n=8 and 16, 34 s at n=32), and a new timer put much of it
in the "symmetrize" phase, which looked like communication.

It was not. The weighted symmetrization is owner-computes, each entry's one remote contribution goes point-to-point to a
neighbour, and its true cost at the continent is about a second. The timer ran from the end of rank 0's own fit to the
end of the symmetrize's first collective, so it measured *waiting* for the slowest rank's fit. Thread oversubscription
was suspected first and proved at most a modest effect. With a barrier before the timer, symmetrize fell to 0.2-0.4 s
and the real quantity appeared: on the continent the slowest rank's fit took 2.55x the mean, coastal ranks against
interior ones.

### CG, and L-BFGS off (2026-09-03)

Two settings had been true of every run on record without being chosen: the outer Newton solve was right-preconditioned
FGMRES(100), not CG, and an L-BFGS update of the prior preconditioner was on by default, so the early iterations and
chapter 6's August baseline were L-BFGS-aided. We switched to CG, the natural method for an SPD pencil, and turned
L-BFGS off. On the golden problem the final cost was identical to every digit, Newton iterations fell from 13 to 12, and
outer Krylov iterations rose 22%: CG costs more per solve, but its iterate is optimal in the energy norm, which is what
a Newton step needs. CG's condition estimate is a Lanczos eigenvalue ratio, so every earlier $\kappa$ (in FGMRES units)
had to be re-measured. Later tests in the original solver found L-BFGS mildly harmful early and worth about 10% of CG
iterations late; that solver's large iteration counts came from a condition number near $10^7$, not from L-BFGS.

### Smoke test, build tolerances, a first long run (2026-09-03/04)

The first continental run (192 ranks, synthetic data, regularization weight 0.1) needed one runtime fix: the system's
METIS 5.2 module shadowed the version PETSc's ParMETIS was built against, whose options enum differs by one entry, and
crashed the Stokes multigrid's repartitioning; the job scripts now put PETSc's libraries first. The pencil cut the first
preconditioned solve from 30 CG iterations (1148 s) to 10 (379 s) for a 1204 s build; 64% of rows fell back to the
a-priori baseline, against 30% on Pine Island.

Two build tolerances had been pinned tight. Probe solves ran at $10^{-10}$, though their error only perturbs the fit's
data (itself 10-30% in error), unlike CG matvecs, which feed the recurrence. A Pine Island sweep found $10^{-4}$ safe
(same fit, kept modes and CG counts) and $10^{-2}$ too loose ($\lambda_{\max}$ 4352 against 6062: the top of the spectrum
lost). The prior solves' Chebyshev target could be loosened almost freely, since a fixed-count Chebyshev is an exact
linear operator. With both at $10^{-4}$, now the defaults, the continental build fell from 1204 s to 459 s with the same
pencil.

A first long run (GN only) then reached $\mathrm{rel}_g=8\times10^{-4}$ in 12 Newton iterations and 107 minutes, every
CG solve converged, and the pencil built at iteration 4 lasted to the end; builds took 34% of the wall, solves 58%.

### The prior solve (2026-09-04/05)

The runs then adopted the prior of Isaac et al. (2015), a bilaplacian with mass term $10^{-5}$, and the F stage became
expensive. Its blocked prior solves are Chebyshev iterations around a V-cycle harvested from GAMG, and the preconditioned
interval fell from $[0.41, 1]$ to $[0.066, 1]$: 51 Chebyshev iterations, 2050 s per build.

**Deflation?** Exact spectra of the V-cycle-preconditioned operator on two sub-meshes showed a smooth continuum of
about 9% of the eigenvalues below the mass-dominated floor of 0.72. Deflating 1000-4000 modes would buy 35-40% of the F
stage; reaching the floor would cost more to apply than it saves.

**Which multigrid?** The same exact spectra per AMG configuration found the culprit: aggressive (square-graph)
coarsening on the finest level. Turning it off raised GAMG's bottom from 0.11 to 0.27; adding one aggressive level to
hypre's BoomerAMG dropped it from 0.75 to 0.21. BoomerAMG without it reached 0.64-0.75. With the hierarchy fixed, the
smoother moved the bottom by about 5%; with the smoother fixed, the hierarchy moved it 2.4x. hypre could not apply its
cycle to a block of vectors on CPUs, so lgpsf-hessian gained an optional hypre hierarchy: BoomerAMG builds the levels
once, and the library's own blocked V-cycle runs on them.

![Exact spectra of the V-cycle-preconditioned prior on a sub-mesh: aggressive coarsening leaves a tail of small eigenvalues in GAMG (blue, purple); hypre's classical hierarchies (red) have none.](figures/ch07b_prior_amg.png)

At the continent the bottom was 0.36, not the sub-mesh's 0.65. A dumped copy of the operator reproduced 0.36 on one
laptop core, so the cause was the mesh (43% positive off-diagonals from the high-order elements, which classical
strength-of-connection ignores), not the partition. Measured at equal delivered accuracy, a strength threshold of 0.1
was the best knob (20% less work per column); with it and a Chebyshev target of $10^{-2}$ the count fell to 4 and the F
stage to 281 s. Over four runs of one problem, with the Newton path identical to six digits, the wall went from 115 to
53 minutes.

![Four runs of one continental problem with successively cheaper prior solves (tolerance 1e-10; 1e-3; the hypre hierarchy; threshold 0.1 at 1e-2): the optimization is unchanged, and the GLR F stage (blue) shrinks from 68 to 9 minutes.](figures/ch07b_prior_solve_wall.png)

Two postscripts. The first hypre run at the continent crashed: PETSc 3.21's conversion from hypre's ParCSR format
mishandles ranks that own no rows of a coarse level, shifting every later rank's range by one; lgpsf-hessian now
converts the levels itself. And when the paper's configuration replaced the bilaplacian by an H1 prior $K+\delta M$
(chapter 8), a sparse Cholesky factor made the prior solves exact. A planning measurement (2026-09-24) on `albmap_75`:
CHOLMOD factored it in 1.3 s into 0.1 GB, with half-solves of about 15 ms per column and residual $6\times10^{-13}$; on
`albmap_40` (1.19 million nodes) 4.8 s and 0.35 GB. The factor fits on every node.

### Real data: the a-priori widths fail (2026-09-06/07)

With real velocities one build took 6913 s, 5905 s of it one rank's fit (79x the mean). The cause was the a-priori
width, the coupling length $\ell=\sqrt{4H\eta/b}$ (chapter 2; $H$ thickness, $\eta$ viscosity, $b$ basal drag
coefficient) of the constant-coefficient membrane balance, which diverges as $b\to0$. In the streams $b$ fell to about
$10^6$ Pa s/m, and 364-529 rows had $\ell$ above 200 km (up to 3609 km, longer than the ice sheet); their windows held
about 90,000 nodes each, all on one rank. The formula assumes a homogeneous $b$ around the node, which fails exactly
there: in a stream the lateral drag of the margins, not the $b$ under the node, bounds the coupling. A 50-km cap was the
stopgap.

**The screened-Poisson surrogate** keeps the physics and drops the homogeneity. On the basal mesh solve
$$-\nabla\cdot(a\nabla u)+b\,u=Mp,\qquad a=4H\eta,$$
with natural boundary conditions for $p\in\{1,x,y,x^2,xy,y^2\}$ ($M$ the lumped mass); the moments of each node's
discrete Green's function give a centre and a covariance $\Sigma_s$. For constant coefficients $\Sigma_s=2\ell^2 I$, so
after calibration the surrogate reproduces the local formula where $b$ is smooth and changes only what it gets wrong.
The operator is an M-matrix, so the Green's function is positive and the moments are proper widths; the Stokes Hessian's
negative lobes had defeated polynomial moment probing in the GPSF era (chapter 1). Six sparse 2D solves cost seconds for
the continent.

With nominal $H$ and $\eta$, the stream rows' widths fell from thousands of km (raw) or 31 km (capped) to a median of
10 km, interior rows unchanged. The fitted stream kernels were in fact 30-75 km wide, so nominal fields made it too
narrow there; with the real fields in the inversion code its stream windows matched those widths. On a real-data
sub-mesh its median error against the fitted ellipsoids was 0.10 decades of width against the shipped recipe's 0.18,
equal to the fit's own rung-to-rung noise, and it did not grow with the width as the recipe's did; the recipe's 15-km
smoothing of $\log b$ had been compensating that bias by hand. The fit itself barely changed (the prior seeds the search
and sets the window), so the gain is work. A Hessian-like two-hop variant was no better. Chapter 8 tells how the surrogate
was simplified in October.

![Continental a-priori widths, local formula (top left) against the surrogate (top right), with nominal H and eta and a real-data b: the difference (bottom left) is confined to the streams, where the surrogate is narrower (blue).](figures/ch07b_surrogate.png)

**Bounding a row's work** (2026-09-07). Even an exact 75-km kernel on the fine coastal mesh is a $10^4$-node window.
lgpsf's window coarsening bounds the cost: above a point-count trigger the fit (only the fit) replaces the window by
cells graded with distance from the node (size at most $\varepsilon$ times the distance), each reduced to its centroid,
summed mass and mean probe values; the two finalists are re-scored on the full window, which stays the deployed
support. At $\varepsilon=0.1$ prototype rows kept every accept/reject decision and their axes to $10^{-4}$ decades, at
9x less wall (11-54x on $10^5$-point windows). At the continent, with a trigger of 3000 and the same prior, the slowest
rank's fit fell from 2015 s to 588 s and the build from 3278 s to 1704 s.

### The full Hessian is indefinite on the continent (2026-09-07/08)

Gauss-Newton on real data stalled, every step at $\alpha=0.5$ and the gradient flat; along the GN step the dropped
second-order term was 0.3-3.8 times the GN curvature. A restart forcing the full Hessian at $\mathrm{rel}_g\approx0.05$
met negative curvature at CG iteration 23. But those runs used incremental solves at $10^{-6}$ (state and adjoint
$10^{-8}$), and an inexact, slightly unsymmetric operator could produce spurious negative curvature. With every
tolerance at the Pine Island value, $10^{-10}$, Gauss-Newton moved again (gradient down 10x in eight iterations, CG
iterations per solve halved, wall per solve unchanged despite 3x the Krylov work per matvec). The full-Hessian restart
at that tolerance again diverged, at iteration 7: the preconditioned inner product stayed positive, the smallest Ritz
value fell steadily to zero (0.98, 0.28, 0.12, 0.034, 0.008), and $p^T H p$ was 1.5% of the GN value. The full Hessian
does have negative curvature far from the basin, patchily (the next solve converged normally). A diverged CG now returns
its best-residual iterate, and a diverged solve no longer sets the reference rate of the rebuild trigger.

### Row redistribution (2026-09-08/09)

The fit's imbalance was spatial: the busiest rank had the mean row count but 17.5x the mean fit points, and 1% of rows
took a third of the fit's seconds. lgpsf's fitting-only row redistribution sends a row's search to an idle rank. A laptop
replay predicted a sixfold faster fit; the field gave 2.0x on the fit (984 to 488 s) and 1.27x on the build. The search
balanced as planned, but half the fit lies outside the row loop (window resolution, halo exchange, sparse assembly),
scales with window nodes, whose imbalance was 48x, and cannot migrate under this design. The feature stayed on.

### Area scalability (2026-09-12..15)

Is the probe count for a given accuracy set by local structure? Until then that rested on Pine Island (0.275 Mkm²) and
the continent (11.95 Mkm²). Nested discs around Pine Island (radius 300-2000 km), meshed like production and linearized
about the continental MAP, filled the gap, with the same 100 held-out probes on every rung. qcE at a fixed probe count
was flat to 14-24% over the 43x range and non-monotonic in area, and fell as $N^{-0.55}$ to $N^{-0.65}$ on every rung ($N$
fit probes); a repeated run agreed to 0.6%, so the spread is regional. What trended was the fallback fraction, rows that
ship the a-priori baseline because the LG fit does not beat it: 20-32% at $N=100$, from 19.7% (Pine Island) to 31.7%
(continent). More probes detect those rows rather than fix them.

![Area scalability: qcE falls at the same rate on every rung (left) and is flat across a 43x area range (centre); the fallback fraction (right) grows with the probe count and with area.](figures/ch07b_area_scaling.png)

### Spectral estimators validated (2026-09-25)

The paper's condition numbers come from short Lanczos runs, so they were checked against exact spectra: on a Pine
Island mesh with 6557 basal unknowns, in the paper's configuration, every column of the GN and full Hessians, the
regularization operator and the pencil's inverse was computed and the generalized eigenproblems solved densely. All 12
certified extreme eigenvalue estimates lay within their residuals of the exact values, and the pencil's condition
numbers matched to $3\times10^{-6}$ (exact $\kappa$: $2.7\times10^7$ with regularization preconditioning, 15.3 with the
pencil). A trap surfaced: the synthetic Pine Island problems draw observation noise per MPI rank, so their Hessian
changes with the rank count. The continental real-data runs draw none.

### The adjoint tolerance (2026-09-30)

A warm-started adjoint solve had effectively loosened its tolerance: it rescaled the request by
$\|b\|/\|r_{\rm warm}\|$, assuming convergence relative to the initial residual, while PETSc measures relative to
$\|b\|$, so such solves stopped at up to $3.8\times10^{-7}\|b\|$ instead of $10^{-10}\|b\|$. Every MAP before the fix (tag
F) converged only an inexact gradient. Hessian applications were unaffected, except that the full Hessian's
second-order terms take the adjoint as a coefficient.

## What we kept

- The distributed fit (cut-forest halo exchange), bitwise equal to the serial fit at any rank count; hashed,
  partition-independent probes and sketches.
- $L^2$ white-noise probes; their coarse-mesh disadvantage vanished under refinement.
- The distributed GLR (BCGS2, block-cyclic $T$, distributed dense eigensolve, implicit $U$, incremental extension). Its
  eigensolver, ScaLAPACK `pdsyevd` on a $1\times P$ grid, was replaced by ELPA in October (chapter 9).
- The pipeline as the public lgpsf-hessian library.
- Fixed-$n$ cost comparisons; frozen observations in twin experiments.
- CG for the outer solve, L-BFGS off.
- Probes at $10^{-4}$ and a loose fixed-count Chebyshev in the build; the hypre hierarchy for the prior solve, until the
  H1 prior's CHOLMOD factor replaced it (chapter 8).
- The screened-Poisson surrogate for the a-priori ellipsoids (simplified in chapter 8); window coarsening; row
  redistribution.
- Stokes tolerances of $10^{-10}$ or tighter; the best-residual return from a diverged CG (replaced in chapter 10).

## What we dropped, and why

- **Tier A** (the fit gathered to rank 0), and the Gaussian-PSF post-processing tail.
- **Compressing $T$**: it has no structure to exploit.
- **Coordinate-i.i.d. probes as the default** (kept as a test switch).
- **"Symmetrize is communication"**: the time was load imbalance (rank 0 waiting for the slowest rank's fit).
- **Deflating the prior solve**: its spectrum is a continuum, not a few outliers; **aggressive coarsening**, the cause of
  its tail.
- **The local $\ell$ formula** with its cap and 15-km smoothing: replaced by the surrogate.
- **$10^{-6}$ incremental solves**; **full Newton far from the basin**.

## References

- R. C. A. Hindmarsh, The role of membrane-like stresses in determining the stability and sensitivity of the Antarctic
  ice sheets: back pressure and grounding line motion, *Phil. Trans. R. Soc. A* 364 (2006) 1733-1767.
- T. Isaac, N. Petra, G. Stadler, O. Ghattas, Scalable and efficient algorithms for the propagation of uncertainty from
  data through inference to prediction for large-scale problems, with application to flow of the Antarctic ice sheet,
  *J. Comput. Phys.* 296 (2015) 348-368.

## Sources

- The slice record, entries of 2026-08-13..18 (Tier A and B, the probe-covariance study, the T-matrix study, the
  distributed GLR, the cross-rank-count offset, the extraction), and the Tier-B plan with its gate ledger.
- The distributed GLR design note (2026-08-16) and the cross-n solver-frame note (2026-08-17), to be published under
  `docs/history/notes/`.
- The Stampede3 run record, 2026-08-30..09-09 (scaling sweep, CG/L-BFGS comparison, smoke test, build tolerances, long
  run, prior-solve studies, the hypre hierarchy and the empty-rank crash, real-data runs, the surrogate, window
  coarsening, the indefiniteness runs, row redistribution) and its per-run tables.
- The solver-default findings of 2026-09-03; the a-priori ellipsoid note of 2026-09-06; the row-balance measurements of
  2026-09-08; the area-scalability study, 2026-09-12..15; the sparse-Cholesky measurement, 2026-09-24; the
  spectral-estimator validation, 2026-09-25.
- The project history written 2026-08-24, for cross-checks.
- Public: lgpsf, lgpsf-hessian (README); the continental model notes in `docs/model/` (solver tolerances, the adjoint fix).
- Figures from the slice record's figure folder (part A) and the Stampede3 run record (part B).

<!-- nav -->
[← 6. The Newton strategy, from three controllers to GN-then-full](06-newton-strategy.md) · [Contents](README.md) · [8. The paper's configuration and the row fit on albmap_40 →](08-paper-configuration-and-row-fit.md)
<!-- /nav -->
