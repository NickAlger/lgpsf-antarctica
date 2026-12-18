# 5. Into the inversion code: GLR-Woodbury and symmetrization (slices 40-42, 2026-07-29..08-05; QC metric 2026-08-13)

<!-- nav -->
[← 4. VarPro and the lgpsf library](04-varpro-and-lgpsf.md) · [Contents](README.md) · [6. The Newton strategy, from three controllers to GN-then-full →](06-newton-strategy.md)
<!-- /nav -->

Chapter 4 ended with a whole-operator lgpsf fit: a sparse matrix $\tilde H_d \approx H_d$ assembled from $k$ random
applies of the data-misfit Hessian. The question of this era was how to turn that matrix into a preconditioner for the
Newton system inside the inversion code (ymir), and what limits its quality once it is there. The answers: a global
low-rank (GLR) correction against the prior, applied by Woodbury, costs nothing in accuracy; the symmetrization of the
fitted matrix must respect row scale; what costs Krylov iterations is where the fit error sits, not how large it is per
row; and the metric that decides how many probes a build uses had to be replaced.

The test problem is the one of chapters 3 and 4: Pine Island Glacier, $n = 6557$ basal nodes, the rough-$\beta$ MAP point
at regularization weight $\alpha = 0.01$ ($a = \alpha^2 = 10^{-4}$), with $H_r = K M^{-1} K$ the bi-Laplacian ($K$ the
shifted-Laplacian stiffness matrix, $M$ the lumped mass). Iteration counts are written to relative residuals
$10^{-2}/10^{-4}/10^{-6}$, on a fixed white-noise right-hand side unless stated.

## The pipeline (slice 40)

The inversion code already had a GLR-Woodbury preconditioner from the earlier Gaussian-PSF work (chapter 1). Slice 40
replaced its misfit operator by the lgpsf fit. Write $Z = \alpha K$, so that the prior precision is
$R = Z M^{-1} Z = aH_r$. The fit enters through the prior-preconditioned operator

$$F = M^{1/2} Z^{-1} \tilde H_d Z^{-1} M^{1/2},$$

symmetric and never formed. A randomized range finder with $\ell$ Gaussian columns and one power pass gives an
orthonormal basis $Q$; the small projected matrix $Q^T F Q = V\Lambda_{\rm raw}V^T$ is diagonalized; modes with
$|\lambda|$ above a threshold are kept, $U = QV_{:,\mathcal K}$, and the eigenvalues are replaced by their absolute
values (the $|\Lambda|$ flip), so $F \approx U|\Lambda|U^T$. Then

$$\tilde H(c) = Z M^{-1/2}\,(cI + U\Lambda U^T)\,M^{-1/2} Z \approx \tilde H_d + cR,$$

and because $U^TU = I$ its inverse is one Woodbury identity,
$(cI + U\Lambda U^T)^{-1} = c^{-1}(I - UDU^T)$ with $D = \mathrm{diag}(\lambda_i/(\lambda_i+c))$. An apply costs two
$Z$-solves and two rank-$r$ products. Keeping $\Lambda$ rather than a precomputed $D$ means one build serves every shift
$c$ (a Levenberg-Marquardt shift later used this). Once the fit is assembled the build needs no Stokes solves at all:
only elliptic solves and sparse products. The formulas as implemented are in the GLR-Woodbury note.

Validation: the loaded matrix matched the Python one bitwise on a probe, and the in-code Ritz values at $\ell = 2000$
matched a dense eigendecomposition of $F$ in $|\mu|_{\max}$ to four digits.

**The prior square root was one V-cycle.** The cross-check exposed that the code's basal $Z^{-1}$ was a single
algebraic-multigrid V-cycle, not a solve: about **34% action error** against $(1/\alpha)K^{-1}$ on white input (98%
correlated: the smooth part right, high frequencies cut). Every earlier GLR result, including the prior-only baseline,
lived in that metric. Replacing the V-cycle by a converged Krylov solve (relative tolerance $10^{-12}$) made it exact to
$3.4\times10^{-13}$ against a sparse direct factorization. It also corrected an earlier reading: a single V-cycle is a
fixed linear operator, so those preconditioners had been inexact but not variable.

**The spectrum at the rough MAP** ($k = 20$ fit, exact metric): $|\mu|_{\max} = 9557$, **1311 eigenvalues with
$|\mu| > 1$** (about three times the count at the smooth state of July), and 1874 negative eigenvalues (minimum
$-169$). The true Gauss-Newton $H_d$ is positive semidefinite, so the negatives are fit artefacts and the flip is
load-bearing. The count above 1 was stable across $k$ (1311-1325). We adopted rank $\ell = 2000$; builds kept 1970-1997
of the 2000 columns.

## Compression is free; fit quality is the bottleneck

An offline rank study (the $k = 100$ fit standing in for the truth, full GMRES) compared GLR builds with the exact dense
Cholesky factor of the same fit. At $k = 100$ the rank-2000 GLR took 21/42/45 iterations and the dense factor
19/39/42; the regularization-only preconditioner took 125/161/179. Two further lessons:

- **Low rank is actively harmful.** Truncating at $r = 400$ took **247** iterations at $k = 10$, worse than
  regularization alone (125). Directions identified wrongly by a poor fit, once damped by $1/(1+\mu)$, become
  near-zero outliers *below* the bulk. Bad directions are worse than no directions.
- Every $k$ still gained from $r = 1300$ to 2000.

Run in the inversion code against the true Hessian (slice 40, "run L"), the probe ladder behaved the same way:

| preconditioner | to $10^{-2}$ | $10^{-3}$ | $10^{-4}$ |
|---|---|---|---|
| regularization only | 37 | 49 | — |
| GLR, $k = 10$ | 37 | 60 | 80 |
| GLR, $k = 20$ | 22 | 32 | 43 |
| GLR, $k = 100$ | 14 | 24 | 33 |
| GLR, $k = 200$ | 14 | 20 | 27 |

Each GLR curve sat on its dense-factor twin, and the ladder saturated near $k = 100$-$200$ at about 2.6 times fewer
iterations than regularization at $10^{-2}$. Since the build adds nothing to the fit's error, the only way to a better
preconditioner is a better fit.

![Slice 40: (a) the probe ladder with the GLR-Woodbury preconditioner at rank 2000 against the true Hessian; (b) each GLR curve follows the exact dense factor of the same fit.](figures/ch05_glr_ladder.png)

## Weighted symmetrization (slice 40, continued)

Each row is fitted independently, so the assembled matrix $A$ is not symmetric, and deployment had used
$\tfrac12(A + A^T)$. At $k = 200$ a cluster of rows in the fast-flow bay kept 200-1000% error in the symmetrized
operator while the field median fell to 9%. Twelve measured impulse responses showed that the row models themselves were
fine (13-24% error). The bay rows have norms of order $10^{-3}$-$10^{-2}$ and sit at the foot of the two strongest rows
in the domain (norms near 10). An entry $(i,j)$ with $i$ weak and $j$ strong is core mass for row $i$ but far-tail
detail for row $j$; the plain average charges half of row $j$'s tail error to row $i$.

The fix lets the row that resolves an entry own it:

$$\tilde H_{ij} = \frac{w_i^2 A_{ij} + w_j^2 A_{ji}}{w_i^2 + w_j^2}, \qquad w_i = \left(\|A_{i,:}\|^2 + \delta^2\right)^{-1/2},$$

with $\delta$ a floor ($10^{-2}$ times the median live row norm). It is exactly symmetric, equals the plain average for
equal weights, is the closest symmetric matrix to $A$ in the sum of the rows' squared relative errors, and costs one
sparse pass. At $k = 200$ (5076 live rows):

| deployment | held-out error | per-row p50 | p99 | rows above 50% |
|---|---|---|---|---|
| unsymmetrized $A$ | 0.063 | 0.056 | 0.156 | 0 |
| plain average | 0.046 | 0.089 | 1.911 | 213 |
| weighted | **0.036** | **0.048** | **0.146** | **0** |

The bay columns improved from 2-9 to 0.12-0.19 and the strong controls improved too (0.055 to 0.010 at one of them).
$\delta$ mattered only in the fourth digit over two decades. The QC ladder became 0.469/0.170/0.074/0.045/0.041 at
$k$ = 10/20/50/100/200. In the Krylov A/B the weighted form was uniformly better at $k = 100$ and 200 ($10^{-4}$ in 27
against 33 and 23 against 27 iterations); at $k = 20$ it tied to $10^{-2}$ and trailed in the tail. We adopted it as the
standard; it later became `Symmetrize::Weighted` in lgpsf.

![Slice 40: at weak bay rows (top two) the fitted row model matches the measured impulse response, while the plain-symmetrized column carries a checkerboard of a strong neighbour's tail error; at the strong control (bottom) symmetrization is harmless.](figures/ch05_bay_psfs.png)

![Slice 40: weighted against plain symmetrization in the GLR-Woodbury preconditioner; better at k = 100 and 200, a tie to 1e-2 at k = 20.](figures/ch05_wsym_vs_plain.png)

## The iteration gap: placement, not magnitude

Weighted symmetrization did not close the main gap. A diagonal model built from the fit's measured row norms and
per-row errors predicted 6-7 iterations to $10^{-6}$ at every $a$ over seven decades; the measured $k = 200$
preconditioner needed about 34. The causes were eliminated one at a time. The build was innocent (dense Cholesky equalled
GLR within one iteration); unstructured error at the measured magnitudes in the real regularization metric gave 2-6
iterations; realistic right-hand sides (gradient-like or smooth) behaved like white noise at depth. The conviction came
from placing the real fit-error field $E = \tilde H_{k=20} - \tilde H_{k=200}$ into a preconditioner: **63 iterations**,
also 63 with its signs scrambled (same row norms and support), and **6** with the same norms put on the diagonal. The
first number reproduced the in-code $k = 20$ count (66).

The mechanism: off-diagonal error mass in directions where the regularized system has little energy gives large
Rayleigh quotients, hence outliers. **Per-row relative error is the wrong currency for preconditioner quality.** The
tail modes were few-node structures on the fast-flow channel trunk, on the strongest rows, where a few percent of
relative error is the largest absolute error.

![Slice 40: (a) the diagonal model predicts 6-7 PCG iterations at every regularization level, while the measured k = 200 solve needs about 34; (b) the model's preconditioned spectrum.](figures/ch05_diag_model.png)

**Deflating the gap.** A randomized Rayleigh-Ritz pass against the true Hessian ($2\times250$ tightly converged
applies, in the metric $B + a_0H_r$ with $B$ the flipped $k = 200$ fit and $a_0 = 10^{-4}$) found **110 modes** with
$|\theta - 1|$ up to 3.10, all on the channel trunk. (A first pass reported "nothing to deflate"; that came from a bug
in the sketch, and the result was voided.) Adding them gave a deflated surrogate $H_{\rm surr}$, which, on the true
Hessian, took **3/6/8/11** iterations to $10^{-2}/10^{-4}/10^{-6}/10^{-8}$: the diagonal-model rate. The 110 directions
were the entire gap. Rectifying the negatives ($\lambda \to \max(\lambda,0)$) instead of flipping tied the flip at
depth, so the flip stayed: the lever was removing the noise subspace, not the sign policy.

![Slice 40: on the true Hessian, the flipped fit (blue) and its rectified variant (green) converge alike, while adding the 110 deflated modes (orange) reaches 1e-6 in 8 iterations.](figures/ch05_certification.png)

Two solver lessons came out of the same slice. A plateau of the regularization-only solve near $10^{-5}$, first read as
fine structure of the true Hessian, was FGMRES with classical Gram-Schmidt losing orthogonality; with
reorthogonalization the standing true-Hessian baseline became regularization 37/55/71, GLR $k = 20$ 22/48/66, GLR
$k = 100$ 13/27/39, so a budget fit's advantage is front-loaded. And a linearized-solve tolerance of $10^{-8}$ was the
sweet spot: looser applies shorten the reachable depth, tighter ones only deepen the floor.

## Cheaper deflation, and the corrections layer (slices 40-41)

The certified correction cost 500 applies. Could the fit's own probe pairs supply it? The residuals
$r_l = H_dz_l - Bz_l$ are free samples of the error. Every free method found the right *subspace* (principal cosines
0.94-0.96 against the certified 110), but the *values* could not be priced from in-sample data. On $H_{\rm surr}$
(baseline 34 iterations to $10^{-6}$, exact-value ceiling 7 at rank 50): regularized one-pass Rayleigh-Ritz reached 24,
damped Nyström 27; held-out values, unregularized least squares on the fixed-rank manifold and interpolatory
Nyström/SR-1 all did worse than no deflation (32-56), the last digging eigenvalue holes to $-222$. The ordering followed
the amount of shrinkage: damp, do not delete. Spending about 50 new applies on exact values over the free directions
gave the large step: in the inversion code, $k = 100$ plus a 50-apply value pass took **5/12/18** against 12/26/36
undeflated.

Slice 41 (2026-08-03) moved these methods into lgpsf as an operator-blind "pencil corrections layer" (weighted
symmetrization, a flip made in the pencil, GLR-Woodbury, free deflation, value pass, re-anchoring at a new shift) and
reproduced the slice-40 record within one iteration. Its headline: flipping in the pencil metric touched 14 modes where
the Euclidean flip touched 1438, at identical PCG cost. The layer was later superseded: the GLR engine applies the flip to
its computed eigenvalues, so positive definiteness moved from the operator to the assembled preconditioner, and the flip
correction disappeared.

Deflation survives as an optional stage of lgpsf-hessian (2026-08-18), between the GLR build and its downstream use. A
smooth heat-equation test there showed when it pays: when the fit leaves dominant outlier modes in its error, as on Pine
Island (extremes near 3 even at $k = 200$). Without such outliers, extra probes win at equal budget, and grafting modes
priced at noise level made a held-out QC slightly worse (0.026 to 0.028). The paper's configuration does not use it.

## The staleness matrix (slice 42)

A Newton solve reuses one preconditioner over several iterations, so slice 42 measured how a frozen build degrades as
$\beta$ moves: four system states along the $\alpha = 0.01$ leg (a warm start "it0" from the $\alpha = 0.5$ MAP, two
intermediate iterates "it2" and "it5", and the MAP) against nine preconditioners. Iterations to $10^{-2}$ (true
residual):

| build \ system | it0 | it2 | it5 | MAP |
|---|---|---|---|---|
| regularization | 32 | 38 | 37 | 37 |
| it0, $k = 20$ | 12 | 21 | 20 | 21 |
| it2, $k = 20$ | 29 | 27 | 30 | 31 |
| MAP, $k = 20$ | 29 | 24 | 23 | 22 |
| MAP, $k = 10$ | 45 | 36 | 36 | 36 |
| MAP, $k = 100$ | 23 | 20 | 15 | 13 |

Among $k = 20$ builds on the rough states, fresh against stale differed by at most 4 iterations; the build at the smooth
warm start transferred badly backwards (29 iterations on it0 for the MAP build against 12 fresh). Held-out probe error
of a build on another state correlated only weakly with iterations (Spearman 0.32). We drew no conclusions: $10^{-2}$
is too loose a tolerance, and the deeper columns were limited by the apply tolerance of the run ($10^{-6}$). The study is
recorded as data. When to rebuild remained an open question through the Newton-strategy work (chapter 6) and was
settled by an economic rule in tag K (chapter 10).

## The energy QC metric (2026-08-13)

A build adds probes in a ladder until a held-out QC meets a target. That QC had been the mean over $n_{\rm qc}$
held-out probes of per-probe ratios,
$\mathrm{qcM} = n_{\rm qc}^{-1}\sum_l \|Bz_l - y_l\|/\|y_l\|$ with $y_l = H_dz_l$. When the probe generator was
replaced, a build printed 0.264 against 0.188, though every structural indicator (nonzeros, spectrum, the Newton step)
said the fit was unchanged. The ratio held across three seeds (1.36-1.40), and both generators were clean i.i.d.
normal. Per-probe decomposition found the cause: the numerators were similar, but the denominators $\|y_l\|$ were
heavy-tailed (5.7 to 36.8, depending on a probe's overlap with the Hessian's outlier directions), and the mean of ratios
was dominated by small-denominator probes. The energy ratio

$$\mathrm{qcE} = \Big(\sum_l \|Bz_l - y_l\|^2 \Big/ \sum_l \|y_l\|^2\Big)^{1/2} \approx \|B - H_d\|_F/\|H_d\|_F$$

gave 0.1635 and 0.1640 for the two generators: the discrepancy vanished. With 5 held-out probes the mean of ratios swung
from 0.092 to 0.263 across seeds at a fixed fit quality near 0.164, while qcE concentrates because numerator and
denominator share each probe. Across mesh partitions qcE agreed to 0.06%.

We separated two levels. Each row's model selection keeps its per-row relative cross-validation. The operator-level
ladder decides on **qcE**, with both values printed. Targets set against the old metric needed recalibration (qcE near
0.16 where the mean had printed 0.19-0.26), and rung counts in earlier runs may have been decided partly by the luck of
the draw; no conclusion of the fits themselves changed.

The same day, qcE measured in mass-weighted norms with $L^2$-white-noise probes ($z = M^{-1/2}w$) read 0.305, about
twice the raw-coordinate value: the error concentrates on fine-mesh, fast-flow rows that raw coordinates under-weight.
Which probe covariance to fit with was settled on three meshes (chapter 7).

## What we kept

- The sparse lgpsf fit as the misfit operator of a GLR-Woodbury preconditioner: randomized eigendecomposition of
  $F = M^{1/2}Z^{-1}\tilde H_dZ^{-1}M^{1/2}$, the $|\Lambda|$ flip, and the Woodbury inverse of $\tilde H(c)$, one build
  serving every shift $c$.
- Generous rank: compression is free, fit quality is the bottleneck.
- Exact prior solves in the build, not a single V-cycle.
- Scale-aware weighted symmetrization.
- Iteration counts on the true Hessian as the referee; per-row relative error is not a proxy for preconditioner
  quality.
- The energy ratio qcE as the operator-level QC that decides the probe ladder.

## What we dropped, and why

- **Plain symmetrization**: weak rows inherit strong neighbours' tail error.
- **Low GLR truncation rank** ($r = 400$): misidentified directions create outliers below the bulk; 247 iterations
  against 125 for regularization alone.
- **The single-V-cycle prior square root**: 34% action error.
- **Rectified (ReLU) negatives in place of the flip**: no better at depth.
- **Free deflation from the fit residuals** (one-pass Rayleigh-Ritz, Nyström, SR-1, fixed-rank least squares): an
  informational wall at 24-27 iterations; unregularized variants get worse with rank.
- **The pencil corrections layer** as a production step: superseded by the flip on the GLR's eigenvalues; deflation
  kept only as an optional library stage.
- **The mean-of-ratios QC**: heavy-tailed denominators make it a noisy estimator of a stable quantity.

## Sources

- The slice record, slices 40-42 (2026-07-29..08-05), and its sections on the ladder-QC investigation, the energy QC
  re-baseline and the first natural-norm (M-scaled probe) reading (2026-08-13).
- Method notes: scale-aware symmetrization (2026-07-29), deflation of the residual spectrum (2026-07-30) with its
  tables, and the GLR formulas as implemented; to be published under `docs/history/notes/`.
- The project history written 2026-08-24 (the slice-40 paragraph and the era-3 sections on the preconditioner, probing
  and QC, and dead ends) and the digest of the slice record for August, used for cross-checks.
- lgpsf-hessian: README, `docs/architecture.md` (stage 2.5) and the heat example's deflation section.
- Figures from the slice record's figure folder (slice 40).

<!-- nav -->
[← 4. VarPro and the lgpsf library](04-varpro-and-lgpsf.md) · [Contents](README.md) · [6. The Newton strategy, from three controllers to GN-then-full →](06-newton-strategy.md)
<!-- /nav -->
