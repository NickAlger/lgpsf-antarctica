# 3. From probing the Pine Island box to the LG split (slices 0-32, 2026-07-20..22)

<!-- nav -->
[← 2. Physical length scales](02-physical-length-scales.md) · [Contents](README.md) · [4. VarPro and the lgpsf library →](04-varpro-and-lgpsf.md)
<!-- /nav -->

With the moment fits of chapter 1 closed and an a-priori ellipsoid at every node from chapter 2, the question was: what
is the cheapest way to build, from a few Hessian applies, an approximation of the data-misfit Hessian good enough to
precondition Newton's method? In three days on one fixed problem the answer went from "probe with combs and interpolate"
to "probe with random vectors and fit every row to a spike plus Laguerre-Gaussian modes", still the shape of the method.

## The test problem and the yardsticks

The operator is the Gauss-Newton Hessian $H = H_d + aH_r$ of the basal-friction inversion for Pine Island Glacier, on a
basal mesh of $n = 6557$ nodes at one friction state. Each application of the data misfit $H_d$ costs a pair of
linearized Stokes solves, so the budget is counted in *applies*. $H_r = R M^{-1} R$ is the bi-Laplacian regularization ($R$ the shifted-Laplacian
stiffness matrix, $M$ the diagonal lumped mass matrix with entries $m_i$), and $a = \alpha^2 = 10^{-4}$ is the working
point for every spectral and CG number below. The misfit is related to its integral kernel $\Phi$ by $H_d = M\Phi M$.

The a-priori ellipsoids have covariance $\Sigma(x) = L(x)L(x)^T$, built from $\ell = \sqrt{4H\eta/\beta}$ (ice thickness
$H$, viscosity $\eta$, basal drag $\beta$) with mean width $1.3\,\ell$ and anisotropy ratio 1.67. The kernel column at
node $x_i$ is taken to live on $\{y : \|L(x_i)^{-1}(y - x_i)\| \le \tau\}$ ($\tau$ = 3, later 4). Three yardsticks:

- **white error**: the mean of $\|\tilde H z - H_d z\|/\|H_d z\|$ over held-out standard-normal inputs $z$ (30 pairs
  through slice 31), close to a relative Frobenius error.
- **pencil**: the generalized eigenvalues of the approximation against the truth, both with $aH_r$ added. Until slice 25
  the approximation was on the left; from slice 26 on, $Hu = \lambda\tilde Hu$. $\lambda = 1$ is ideal.
- **PCG**: iterations of preconditioned CG to relative error $10^{-2}$ / $10^{-6}$, written "8/41". Regularization
  alone as the preconditioner takes **20/63**.

## Comb probing and interpolation (slices 0-15)

The starting method applied $H_d$ to Dirac combs, sums of point sources at the centres of non-overlapping ellipsoids
packed into batches with ellipsoid_tree, weighted by $1/(V_i m_i)$ with $V = M^{-1}H_d\mathbf 1$ the row integral. Each
comb returns a batch of separated impulse responses, which an earlier prototype library interpolated between sample
points. With 10 combs (slices 1-2), translating neighbouring responses and scaling by volume reached a median relative
$L^2$ error of **0.163** on five healthy truth columns; whitening by the a-priori $\Sigma$ lost (0.41-0.51), because it
deforms each response by the ellipsoid's error.

Slice 3 made the observation everything later rests on. The truth columns carry **31-97% of their $L^2$ norm on the
source node itself**; interior columns are nearly pure discrete deltas, because the kernel is narrower than the mesh. The
Hessian is a *spike plus a smooth halo*. A smooth interpolated kernel cannot carry a sub-mesh spike, and the diagonal
accounted for **77.9%** of the operator's squared error; replacing only the diagonal halved the error (0.427 to 0.203).
Slices 5-9 found that the raw diagonal does not interpolate on a graded mesh, but $d_i/m_i$ (a spike density) does.

Slices 10-11 produced the truth object for the rest of the era. Exhausting the $\tau = 4$ conflict graph took 691
comb batches; with the constant probe that is **692 applies**, and assembling every measured entry from both sides gave a
sparse surrogate with 1.42 million nonzeros and white error **3.7%** (its $\tau = 4$ truncation floor), cheap enough to
score any candidate in seconds. Comb prefixes reached 0.063 at 101 applies and 0.037 at 201.

Slices 12-15 built the evaluation harness. At $a = 10^{-4}$ every interpolated approximation was **indefinite** (71-397
negative pencil eigenvalues). Flipping negative eigenvalues, $\tilde H \leftarrow U|\Lambda|U^T$, removed the lower tail
(nothing below 1/10, against 114 modes) at the price of more modes above 2; the bad modes were few-node spikes in the
fine-mesh bay. PCG with the flipped 11-apply approximation took **8/41**; 40 $\tau = 4$ batches (41 applies) took
**5/21**, though not monotonically (at 20 batches the flip made noise modes into eigenvalues up to 35).

## The plateau and the split that broke it (slices 16-19)

Slices 16-17 found a plateau: an a-priori Gaussian kernel scaled by $V$ (one apply), the exact diagonal alone, the
diagonal lumped from $V$, and the 11-apply interpolation all took **9-11 / 40-44** iterations. The Gaussian alone
under-predicted the spike (753 eigenvalues below 1/2); the diagonal alone missed the halo (346 above 2).

Slice 18 modelled each column as both at once:
$\Phi(\cdot, x_j) = V_s(j)\,\mathcal N(\cdot; x_j, \Sigma_j) + (s_j/m_j)\,\delta_j$, a Gaussian halo of mass $V_s$ plus a
spike of mass $s$. Two known quantities per node fix the two unknowns: the row integral, $V = cV_s + s$ (with $c$ the
discrete Gaussian mass), and the diagonal, $d = m^2 N_0 V_s + m s$ (with $N_0$ the Gaussian's peak value). With the true
diagonal supplied, PCG took **4/21**, matching 41-apply probing from one apply, and both tails collapsed (pencil
$[0.33, 5.5]$).

![Slice 18: the spike plus Gaussian split (purple) tightens both ends of the pencil spectrum and converges like 41-apply probing, while the Gaussian alone and the diagonal alone sit on the plateau.](figures/ch03_spike_split.png)

With the diagonal interpolated from the comb samples instead (slice 19, 11 applies; relative $L^2$ error 0.236), half
the gain was lost: **8/37**. The bottleneck was the *spatial interpolation of the diagonal*.

## Two negative results (slices 20, 21, 23)

**Worst-first sampling (slice 20).** Choosing batches by true column error, an oracle, lost at every budget (at 40
batches white 0.305 and CG 6/52, against 0.093 and 5/21 for farthest-point batches): it crowds samples into the fine-mesh
bay, where interpolation becomes ill-conditioned.

**Randomized deflation (slices 21, 23).** A randomized low-rank correction of the practical split's residual changed
nothing (8/37 to 8/36): that residual has no low-rank gap (2363 eigenvalues above 0.1). In the
regularization-preconditioned metric (slice 23) the residual has a heavy head, and the identity checked to
$2.8\times10^{-16}$, but deflating it bought nothing on top of the slice 22 fit: those modes are where the local model
already dominates, and the modes that cost iterations are flat in that metric. Low rank returned later in another role,
as the global correction against the prior (chapter 5).

## The pivot to random probing (slice 22)

Slice 22 removed the interpolation step altogether. Instead of combs, apply $H_d$ to $k$ random standard-normal vectors
$z_l$, $l = 1..k$, record $y_l = H_d z_l$, and treat each *row* as a small regression in the probe index. For the
two-term model above, row $i$ of probe $l$ reads

$$\frac{y_l(i)}{m_i} = g_l(i)\,V_s(i) + z_l(i)\,s_i, \qquad g_l = G^T(m \odot z_l),$$

where $g_l$ is the probe smoothed by the a-priori Gaussian kernel $G$, a known regressor. With $k$ probes this is an
independent $k \times 2$ least-squares problem at every node. No combs, no packing, no constant probe: the total cost is
the $k$ applies. Two familiar estimators are special cases: dropping the smooth term gives the stochastic diagonal
estimator of Bekas, Kokiopoulou and Saad (2007), a relative of Hutchinson's (1990) trace estimator, and the single probe $z = \mathbf 1$ gives the volume probe $V$. Adding the smooth term
removes the halo bias that a plain stochastic diagonal estimate carries.

At **$k = 10$ the random split took 5/23**, near the oracle's 4/21, at a quarter of the applies probing needed for
5/21; its diagonal had a relative error of 0.094, against 0.236 from interpolation. The reason is structural:
*every random probe informs every row; a comb informs one batch.* The diagonal is now estimated at every node directly.

![Slice 22: the split fitted from k random applies reaches the oracle split's convergence by k = 10, well ahead of the comb-based split at the same budget.](figures/ch03_random_split.png)

## What shape is missing? (slice 24)

The regression has room for more columns at no extra apply. To choose them, slice 24 pulled each residual column
(diagonal excluded) back to normalized coordinates $u = L(x_j)^{-1}(y - x_j)$, resampled the columns on a common grid,
stacked them and took an SVD (a reconnaissance, since it needs the truth). The top
modes were clean smooth shapes with no mesh speckle: a **radial core excess** (57.0% of the energy; the true kernel is
more sharply peaked than the a-priori Gaussian), a pair of **mean-shift dipoles** (11.6%), a centre-surround mode (4.1%)
and a **quadrupole** (2.9%); a stack with equal weight per column added a **halo/shoulder** mode (13.2%). The shapes scale
with $\Sigma$, not with the mesh, and the residual is largest at the margins and the south-west bay.

![Slice 24: the leading modes of the pulled-back residual are a radial core excess, dipoles, a centre-surround mode and a quadrupole (circles at |u| = 1 and 3).](figures/ch03_residual_modes.png)

## Multi-basis split and the first load-bearing rule (slice 25)

Slice 25 added a narrower Gaussian (width factor $c$) and the two degree-1 Hermite functions (the dipoles) to the
per-row fit. The first attempt failed badly: white error **32** (at $c = 0.4$) and 11 (at $c = 0.5$). On rows where the
narrow Gaussian is not resolved by the mesh, its self-entry made its regressor nearly parallel to the spike's; the
least-squares solution cancelled huge coefficients against each other, and assembly dragged the narrow Gaussian's
off-diagonal lobes into the operator at that scale. The fix became the first rule:

> **The spike owns the whole diagonal.** Every smooth feature has its self-entry set to zero.

It costs nothing ($s_i$ absorbs the smooth self-term) and even improved the two-term model (diagonal error 0.094 to
0.051). With five features ($c = 0.6$) PCG took **4/21, 3/15 and 3/13 at $k$ = 10, 20, 40**, beating the oracle split.
With $m$ features, $k = m$ was catastrophic (white 4.35 at 5) and $k \ge 2m$ comfortable. Degree-2 Hermites (slice 27)
improved the operator (white 0.079 to 0.060) but not the 3/13; a discrete one-ring feature was dominated.

## The Laguerre-Gaussian wedge (slices 26-28)

Slice 28 replaced the hand-picked features by one family. In the pulled-back coordinates, with $r = |u|$ and polar angle
$\theta$, the real Laguerre-Gaussian modes are

$$\psi_{p,\ell}(u) \propto r^{|\ell|}\,L_p^{|\ell|}(r^2)\,e^{-r^2/2}\,\{\cos \ell\theta,\ \sin \ell\theta\},$$

with $p$ the radial order, $\ell$ the angular order and $L_p^{|\ell|}$ the generalized Laguerre polynomial (the 2D
harmonic-oscillator eigenfunctions). Two facts make them the right family. The span of all modes with $2p + |\ell| \le D$
equals the span of the tensor Hermite functions of total degree $\le D$, so the earlier dipoles and degree-2 Hermites
were already in it. And a Gaussian of relative width $c$ expands down the $\ell = 0$ column with geometric ratio
$(1-c^2)/(1+c^2)$ (0.47 at $c = 0.6$), so a deeper radial ladder replaces the tuned width. The modes are walked in a
fixed "wedge" order: by oscillator level $2p + |\ell|$, ties radial-first, which goes deep on $\ell = 0$ before spending
on angular detail, as slice 24's energy ordering suggests.

The result was parity with every tuned variant and no tuned parameter: with radial order up to 5 plus dipoles and
quadrupoles (11 features), $k = 40$ gave white **0.058**, PCG **3/13**, pencil $[0.39, 2.23]$, about 5000 of its
eigenvalues pinned near 1 (slice 26).

![Slice 28: the Laguerre-Gaussian wedges converge like the best hand-tuned bases at k = 20 and k = 40, with pencil edges inside [0.4, 2.5].](figures/ch03_laguerre.png)

## Is the spike needed? (slice 29)

The ablation fitted the deep wedge without a spike column. With the zero-diagonal convention kept, the diagonal is not
modelled at all, and the fit was worse than the zero operator (white 1.045 at $k = 40$; PCG 12/62, no better at $10^{-6}$ than
regularization alone): the least squares treats the spike signal as noise and scatters it into the off-diagonals. With
self-entries restored, the radial ladder re-created a quasi-spike node by node (its coefficients are free per row),
reaching white 0.061 but PCG 4/17 with 30 eigenvalues above 2, against 3/13 and 2 with the spike. The spike earns its
column: one extra unknown per row recovers the head of the spectrum and lets the method work at $k = 10$ instead of
$k \ge 20$.

## One dial: the support-ridge continuum and the prototype (slices 30-31)

Probing and fitting are two ends of the same estimator. Treating every kernel entry on a row's support $S_i$ as a
feature, a row becomes exactly determined once $k \gtrsim |S_i|$ (median $|S_i| = 177$ on the $\tau = 4$ pattern). Slice
30 solved for all support entries with a ridge pulling them toward the wedge fit, $\min_w \|Dw - y_i\|^2 + \rho k\|w - w_0\|^2$,
where $D$ holds the probe values on $S_i$, $y_i$ the row's responses and $w_0$ the wedge fit. Against the surrogate it
worked as designed: white 0.047 / 0.040 / **0.037** at $k$ = 40 / 100 / 200, the last at the surrogate's own truncation
floor of 0.0367, with PCG **3/9** and pencil $[0.53, 1.35]$. It dominated comb probing at every intermediate budget
(0.047 at 40 applies against the comb prefix's 0.063 at 100).

![Slice 30: the support-ridge continuum (red) reaches the truncation floor at 200 applies, below comb probing at every budget, and its pencil outliers disappear as rows become exactly determined.](figures/ch03_continuum.png)

Slice 31 packaged this as a Python prototype (`psfladder`) with $k$ the only parameter: features capped at $m \le k/2$,
wedge depth chosen on 15% held-out probes, the ridge rung tried only if it helped by more than 2%, and no user truncation
radius (the sparse pattern is cut where the deepest mode falls to $10^{-3}$, and the model *is* that sparse matrix). The
automatic choice matched or beat the hand-tuned fits at $k \ge 40$ (at $k = 100$: 24 features, PCG 3/10, pencil
$[0.60, 1.84]$, no ridge); the guard made it conservative at $k = 10$ (6/26). Ritz values from random probe subspaces read
about 1 whatever the true tails, so they cannot certify a pencil.

## Real probes (slice 32)

The last test of the era left the surrogate. The inversion code (ymir) applied the real $H_d$ to 500 random vectors
(about an hour); fits used the first 250, the error was measured on the other 250. The surrogate itself scored 0.0350 on
those pairs.

| $k$ | fit from real probes | same fit from surrogate probes | PCG |
|---|---|---|---|
| 10 | 0.120 | 0.121 | 6/25 |
| 40 | 0.038 | 0.049 | 3/13 |
| 100 | **0.024** | 0.040 | 3/9 |
| 200 | **0.021** | 0.038 | 2/9 |

At $k = 100$ the fit from real probes was more accurate than the 692-apply surrogate at one seventh of the cost. Real
probes were an advantage: fits trained on the surrogate inherit its truncation floor, while the parametric features
learn the true tails. Cross-validation picked the same wedges as on synthetic probes and declined the support-ridge rung
at every $k$: real responses contain out-of-support tails, so per-row recovery restricted to the support turns tail
signal into noise. (PCG is still measured against the surrogate plus $aH_r$.)

![Slice 32: fits from real applies pass the 692-apply surrogate near k = 60, while fits from surrogate probes plateau at its truncation floor.](figures/ch03_real_probes.png)

## The second load-bearing rule

The prototype already deployed each row's model as its own sparse form, cut at its window. That invariant was made an
explicit rule three days later (2026-07-25), when the first whole-operator fit in the C++ lgpsf library (slice 38, chapter 4) broke it:
one row, scoring 0.066 in cross-validation, placed 99.1% of its predicted energy outside its window (level-2 modes
cancelling inside the window and growing beyond it) and alone carried 94% of the operator's squared error. Windowed
cross-validation cannot see energy outside the window, so:

> **The deployed support is the fit window.** The assembled matrix is clipped at each row's window.

## What we kept

- Random probing, with every row fitted by least squares in the probe index; $k$ applies serve every row and feature.
- The per-row model: a spike on the diagonal plus smooth features in the a-priori ellipsoid's coordinates.
- The spike owns the whole diagonal (smooth self-entries zero).
- The Laguerre-Gaussian wedge, level-ordered, with no tuned width; depth chosen by held-out probes, features $\le k/2$.
- The deployed support equals the fit window.
- Held-out probe error, truth-left pencils and PCG counts as the evaluation harness.

## What we dropped, and why

- **Comb probing and interpolation of impulse responses**: a comb informs one batch, and the diagonal does not
  interpolate well; random probing reached the oracle at a quarter of the applies.
- **Whitened-affine interpolation**: it deforms responses by the error in the a-priori $\Sigma$.
- **Worst-first (error-adaptive) batch picking**: lost at every budget even with oracle errors; crowds samples.
- **Randomized deflation of the local-model residual**, in either metric: no low-rank gap where it matters.
- **Discrete ring enrichment** and **hand-tuned Gaussian widths**: dominated by, or absorbed into, the radial ladder.
- **The support-ridge continuum**: it reaches the floor against a truncated surrogate, but cross-validation declined it on
  real probes at every budget tested.
- **The probed surrogate as truth**: kept as a fast test bed, but real probes showed it has a floor the method does not.

## References

- C. Bekas, E. Kokiopoulou, Y. Saad, An estimator for the diagonal of a matrix, *Applied Numerical Mathematics* 57
  (2007) 1214-1229.
- M. F. Hutchinson, A stochastic estimator of the trace of the influence matrix for Laplacian smoothing splines,
  *Communications in Statistics - Simulation and Computation* 19 (1990) 433-450.

## Sources

- The slice record, slices 0-32, 2026-07-20..22, and slice 38, 2026-07-25, for the support rule.
- The method notes on the two-feature random split (2026-07-21) and on the LG split (2026-07-21/22); to be published under
  `docs/history/notes/`.
- The project history written 2026-08-24 (the era 2 summary and its table of dead ends) and the method-development
  digest of the slice record (slices 0-40), used for dates and cross-checks.
- Figures from the slice record's figure folder (slices 18, 22, 24, 28, 30, 32).

<!-- nav -->
[← 2. Physical length scales](02-physical-length-scales.md) · [Contents](README.md) · [4. VarPro and the lgpsf library →](04-varpro-and-lgpsf.md)
<!-- /nav -->
