# Tried and abandoned

<!-- nav -->
[← 10. The tag K Newton loop](10-tag-k-newton-loop.md) · [Contents](README.md) · [Future directions →](future-directions.md)
<!-- /nav -->

Ideas we implemented or tested and then dropped, grouped by topic, each with the reason and the chapter that has the
evidence. Read this before re-proposing one of them: most were dropped on a measurement, not on taste, and the
measurement is the place to start if circumstances have changed. Ideas that were parked rather than dropped are in
`future-directions.md`.

## Probing and sampling the Hessian

| idea | why it was dropped | ch. |
|---|---|---|
| Moment extraction from polynomial or sinusoid probes | breaks down where friction is rough (negative lobes, vanishing volume), which is where the preconditioner is needed; repairs helped only at smooth friction | 1 |
| Comb probing with interpolation of impulse responses | a comb informs one batch, a random probe every row; the diagonal does not interpolate well; random probing reached the oracle at a quarter of the applies | 3 |
| Whitened-affine interpolation | deforms each response by the error in the a-priori covariance | 3 |
| Worst-first (error-adaptive) batch picking | lost at every budget even with oracle error information; crowds samples where interpolation is ill-conditioned | 3 |
| Coordinate-i.i.d. probes as the default | marginally better on coarse meshes, an advantage that shrank under refinement; white noise with mass scaling is the mesh-independent discretization (kept as a test switch) | 7 |
| The exhaustive probed surrogate as truth | a fast test bed, but it has a truncation floor that fits to real probes do not | 3 |

## The per-row model and its fit

| idea | why it was dropped | ch. |
|---|---|---|
| A Gaussian kernel shape alone | cannot carry the sub-mesh spike on the diagonal | 1, 3 |
| Discrete ring enrichment; hand-tuned Gaussian widths | dominated by, or absorbed into, the Laguerre-Gaussian radial ladder | 3 |
| The support-ridge continuum (per-entry recovery on the support) | reaches the floor against a truncated surrogate, but cross-validation declined it on real probes at every budget | 3 |
| A free or released ellipsoid centre | redundant with the dipole modes; on the whole operator it chased noise, and single centres ran 50 to 3000 km away | 4 |
| Two-stage estimation (moments, then coefficients) | the moment ellipsoid is not the fit-optimal one | 4 |
| A single starting ellipsoid | every choice fails somewhere; the table (ch. 8) climbs from several | 4, 8 |
| MarginGreedy adaptive mode selection | trailed the wedge twofold at 40+ probes; its score rewards ill-conditioned additions (parked in lgpsf) | 4 |
| The angular cap on the mode ladder | bounded the model class: cost 3-10% at 25 probes against a gain of 20-25% at 100 | 8 |
| The shared ladder with warm starts and global patience | replaced by per-guess cold ladders (the table) | 8 |
| Probe steps of 5, coarsening above 3000 points, a 6-sigma assembly cut | work without accuracy | 8 |
| A frame floor of 0.1 spacings with a baseline fallback | still produced cancelling coefficient pairs | 8 |
| Refined fitting quadrature | honest kernels, no gain at the nodes on one-cell rows | 8 |
| Row freezing; a cap on window size | freezing never implemented; the window's size is physics, so capping it was rejected | 8 |

## The a-priori ellipsoids

| idea | why it was dropped | ch. |
|---|---|---|
| The $\sqrt2$ anisotropy ratio | a transcription error; the ratio is 2 | 2 |
| "Advective elongation" to explain a measured ratio of 1.67 | there was no excess to explain | 2 |
| Linear-thickness and mesh-floored width predictors | wrong exponent; the mesh sets no physical width | 2 |
| The pointwise-friction length formula | 3-6 times too wide in low-drag channels at rough friction; smoothed, then replaced by the screened-Poisson surrogate | 2, 4, 7 |
| Calibration constants and the flow stretch | no measurable effect on the preconditioner | 2, 8 |
| Fixed a-priori ellipsoids in the fit | the LG basis repairs a wrong width slowly; the fit now estimates the ellipsoid itself | 4 |

## Assembly, the low-rank stage and the prior solve

| idea | why it was dropped | ch. |
|---|---|---|
| Block low-rank compression with ACA | under-converged silently on these blocks | 1 |
| Plain (unweighted) symmetrization | weak rows inherit strong neighbours' tail error | 5 |
| Randomized deflation of the local model's residual, in either metric | no low-rank gap where it matters | 3, 5 |
| Free deflation from the fit residuals (Rayleigh-Ritz, Nyström, SR-1, fixed-rank least squares) | an informational wall at 24-27 iterations; unregularized variants worsen with rank | 5 |
| A low GLR truncation rank ($r = 400$) | misidentified directions create outliers below the bulk: 247 iterations against 125 for regularization alone | 5 |
| Rectified (ReLU) negatives instead of the absolute-value flip | no better at depth | 5 |
| The pencil corrections layer in production | superseded by the flip on the GLR eigenvalues; deflation survives as an optional library stage | 5 |
| A single V-cycle as the prior square root | 34% action error | 5 |
| A Krylov solve (GMRES + AMG to $10^{-12}$) for REG's preconditioner | correct but inconsistent: every other regularization solve used the exact CHOLMOD factor; replaced in tag L so the comparison does not depend on it | 10 |
| Deflating the prior solve; aggressive coarsening in its multigrid | its spectrum is a continuum; aggressive coarsening caused the tail | 7 |
| Compressing the projected matrix $T$ | it is dense, with no structure to exploit | 7 |
| A warm-started sketch width | the one-shot build at the ceiling it produced ran out of memory | 9 |
| ScaLAPACK `pdsyevd` (oneMKL 2024.0) on a $1\times P$ grid | non-orthonormal eigenvectors from $n = 32{,}000$ on 1152 ranks made the preconditioner indefinite; ELPA does not have the defect | 9 |
| Fix 1, the deflated sketch extension | its diagnosis was refuted at scale (an option, off by default) | 9 |
| The two-projection filter | positive for any basis but, with an orthonormal basis, equal to the production formula up to rounding (not implemented; recorded as a guard to add if a basis defect returns) | 9 |
| The mean-of-ratios QC metric | heavy-tailed denominators; replaced by the energy ratio qcE | 5 |

## The Newton loop

| idea | why it was dropped | ch. |
|---|---|---|
| One frozen preconditioner across a regularization drop | 57 Newton iterations against 10 for regularization alone | 4 |
| The full Hessian from a cold start; full Newton far from the basin | the quadratic model is untrustworthy far from the basin | 6, 7 |
| Gauss-Newton only | twice the cost at $10^{-5}$ on Pine Island; stalls near $2\times10^{-3}$ on the continent | 6 |
| Ratio-based (Eisenstat-Walker) forcing | whipsaws on the non-monotone gradient | 6 |
| $\eta = \mathrm{rel}_g^2$; a forcing cap of $10^{-1}$ | over-solving; the costliest converging arm | 6 |
| Drift-triggered refits | blind in the tail by construction | 6 |
| Krylov-pair recycling | neutral or harmful against cheap refits | 6 |
| Levenberg-Marquardt damping in the main line | the best cold arm once, but the line search sufficed | 6 |
| Saddle-free Newton (for this paper) | within the spread of full Newton (see `future-directions.md`) | 6 |
| Incremental solves at $10^{-6}$ | Gauss-Newton stalled on real data and the inexact, slightly unsymmetric operator could show spurious negative curvature; every tolerance is now $10^{-10}$ or tighter | 7 |
| The CG-budget rebuild trigger | in practice an iteration count; replaced by the economic rule | 10 |
| A rebuild at the GN-to-full switch | a GN-built preconditioner cannot remove the mismatch; the economic rule accounts for it | 10 |
| Best-residual return, zero-step sentinel, sign flip | patches for a sign-change curvature test; unnecessary with a test at every iteration | 10 |
| The Euclidean CG stopping norm | mesh dependent and inconsistent with the gradient norm | 10 |
| $\alpha_0 = 0.5$ early, 20 halvings counting free rejections, a silent zero-step exit | tuned remnants, and an ending that could pass for convergence | 10 |
| Aborting the run on a non-finite state solve | killed runs on trials the line search would have rejected | 9 |
| A prior mass shift $\delta = 10^{-8}$ | left the mean 42 times less regularized than the smoothest mode | 10 |

## Meshes and machines

| idea | why it was dropped | ch. |
|---|---|---|
| Building the preconditioner at a smooth friction state | rescued the build but is not available during a Newton solve at small regularization | 1 |
| The albmap_75 mesh for production | undermeshed for the fit: lobes placed between nodes | 8 |
| Gathering the fit to one rank (Tier A) | replaced by the distributed fit | 7 |
| "Symmetrize is communication" | the time was load imbalance, rank 0 waiting for the slowest fit | 7 |
| 48 nodes for the smallest regularization weights | would have broken the scaling comparisons; the memory redesign fit 24 | 9 |

<!-- nav -->
[← 10. The tag K Newton loop](10-tag-k-newton-loop.md) · [Contents](README.md) · [Future directions →](future-directions.md)
<!-- /nav -->
