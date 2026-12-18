# 4. VarPro and the lgpsf library (slices 33-39, 2026-07-22..26)

<!-- nav -->
[← 3. From probing the Pine Island box to the LG split](03-probing-to-lg-split.md) · [Contents](README.md) · [5. Into the inversion code: GLR-Woodbury and symmetrization →](05-glr-woodbury-and-symmetrization.md)
<!-- /nav -->

Chapter 3 ended with a per-row fit that beat a 692-apply surrogate from 100 real probes, at one smooth friction state
and with the a-priori ellipsoids taken as given. This chapter asks two questions. Does the fit work as a
preconditioner inside a real Newton solve? And what happens when the friction field is rough and the a-priori
ellipsoids are wrong? The first answer was "yes within a regularization level, no across one"; the second led to
fitting each row's ellipsoid by variable projection (VarPro), and to the lgpsf library that does it.

The yardsticks are those of chapter 3. "QC" below is the white error on held-out probe pairs at the state in question.
For single columns, the **column residual** is the relative mass-weighted error against a measured impulse response,
off the diagonal, inside a 60 km window.

## The first pilot in the inversion code (slice 33)

The inversion code (ymir) was given a preconditioner that loads a dense Cholesky factor of $\tilde H_d + aH_r$, built
offline from the prototype fit of chapter 3 (`psfladder`) at $k = 20$ probes, written LG-PSF(20). The factor was
*frozen*: built once and used for every Newton step that followed. Each run was compared with the regularization
$aH_r$ alone as the preconditioner, counting Newton iterations, reduced-Newton CG iterations and the inner Stokes
Krylov iterations (the honest cost). $\alpha$ is the regularization weight of the inversion ($a = \alpha^2$).

The protocol ran a large-$\alpha$ leg from two cheap Newton steps, then dropped $\alpha$ to 0.01 and warm-started from
the first leg's MAP point. The planned $\alpha = 10$ leg converged to an almost flat friction field, so the large leg
was redone at $\alpha = 0.5$.

| leg | preconditioner | Newton | CG | Stokes Krylov |
|---|---|---|---|---|
| $\alpha = 10$ | regularization | 8 | 19 | 2307 |
| $\alpha = 10$ | LG-PSF(20), frozen | **5** | **5** | **947** |
| $\alpha = 0.5$ | regularization | 22 | | ~4900 |
| $\alpha = 0.5$ | LG-PSF(20), frozen | **18** | **21** | **2648** |
| $\alpha = 0.01$ | regularization | 10 | 171 | 11318 |
| $\alpha = 0.01$ | LG-PSF(20) frozen at the $\alpha = 0.5$ MAP | 57 | 329 | 22930 |

Within a leg the frozen factor won everywhere, and staleness cost nothing: on random right-hand sides at each leg's
MAP, CG to $10^{-8}$ took 20 iterations with the regularization at either $\alpha$, and 2 ($\alpha = 10$) or 6
($\alpha = 0.5$) with LG-PSF(20), whether the factor was built at that MAP or at the leg's starting point.

Across the drop to $\alpha = 0.01$ the frozen factor failed badly. The misfit fell from 348 to 1.04 over that leg, so
the solution moved far from where the factor was built. The forcing term zigzagged between one-iteration steps along
stale directions and 8-30-iteration corrections, and the run ended in line-search stagnation. All runs reached the
same final cost.

![Slice 33: within the alpha = 0.5 leg the frozen LG-PSF(20) converges in fewer Newton steps (top left) and its CG counts at the MAP are 2-6 against 20 (bottom right); across the drop to alpha = 0.01 the stale factor zigzags for 57 iterations (top right).](figures/ch04_pilot.png)

The obvious repair was to rebuild after the drop (20 more applies). That exposed the second problem: **the fit itself
degraded at rough friction.** At the $\alpha = 0.01$ MAP, with log-friction over $[-3.6, 1.1]$ and a deep low-drag
channel inland of the south-west bay, the fit's QC was **0.51**, against 0.055-0.077 at every smooth checkpoint.
Cross-validation kept only two features, and adding more made the held-out error worse (0.70 to 1.78).

![Slice 33: the log-friction at the alpha = 0.01 MAP is smooth except for the deep, narrow low-drag channel (blue), where the worst-fitting rows sit.](figures/ch04_rough_beta.png)

Two addenda measured the rebuilt factor. Rebuilt at the second Newton iterate of the $\alpha = 0.01$ leg (r11, where
the misfit had already fallen to 52 and the QC to 0.434), the run took 2+28 Newton / 8+149 CG / ~12300 Stokes Krylov
iterations including the probes. That fixed the stale disaster but did not beat the regularization (10 / 171 / 11318):
CG per step stayed at 1-5, but poor directions cost about three times as many Newton steps. Rebuilding with smoothed
ellipsoids (r12, QC 0.295) gave 2+38 / 8+146 / ~12400, the same within noise. At this leg a single early build saturates:
the solution still moves far after it (misfit 52 to 1), and near the final cost stagnation dominates. When and how
often to rebuild became a question of chapter 6.

## Why the fit failed: the ellipsoids (slice 34)

Slice 34 spent 140 applies at the rough MAP (100 fit probes, 30 held-out pairs, and impulse responses at the 8
worst-fitting rows and 2 controls). Chapter 2 tells the result: all 8 worst rows sit in the low-drag channel, where the
pointwise formula $\ell = \sqrt{4H\eta/\beta}$ makes the a-priori ellipsoids 3-6 times too wide, while the measured
impulse responses stay compact because the surrounding high-drag ice anchors them.

What matters here is the consequence for the fit. A wrong width is the most expensive error for the Laguerre-Gaussian
basis: a Gaussian of relative width $c$ expands down the radial column with ratio $(1-c^2)/(1+c^2)$, which approaches 1
as the mismatch grows (0.88 at $c \approx 1/4$). The QC confirmed the slow repair: 0.667, 0.565 and 0.414 at $k$ = 20,
50 and 100. Smoothing $\log\beta$ over 15 km before computing $\ell$ cost no applies and brought the QC to 0.303
($k = 20$) and 0.106 ($k = 100$). But it was a global heuristic, and at one of the ten forensic nodes it made the fit
worse. The principled repair was to let each row's ellipsoid be fitted.

## VarPro on measured impulses (slice 35)

The model of a row is linear in its feature coefficients and nonlinear in its ellipsoid. With $\Sigma = LL^T$ and
$L$ lower triangular, the ellipsoid is encoded as $\theta = (\log l_{11},\, l_{21},\, \log l_{22})$: three
unconstrained numbers, with $\Sigma$ positive definite by construction. For fixed $\theta$, with $X(\theta)$ the
weighted design matrix of features and $d$ the weighted data, the best coefficients and the residual are

$$c^*(\theta) = X(\theta)^\dagger d, \qquad r(\theta) = X(\theta)\,c^*(\theta) - d,$$

and only $\|r(\theta)\|$ is minimized over $\theta$. This is variable projection (Golub and Pereyra 1973):
the linear unknowns are eliminated exactly at every trial point, and the outer Levenberg-Marquardt iteration sees a
handful of parameters. Ruhe and Wedin (1980) showed that the elimination does not slow the local convergence
of Gauss-Newton-type iterations. We preferred this to a two-stage fit (moments, then coefficients): the moment
ellipsoid, corrupted by tails, asymmetry and noise, is generally not the one that minimizes the final residual.

The prototype fitted each of the ten slice-34 columns directly: the off-diagonal kernel entries in a 60 km window,
the centre $\mu$ free (five nonlinear parameters), the six LG modes of oscillator level $\le 2$, a finite-difference
Jacobian, and the smoothed ellipsoid as the starting point.

| column residual | pointwise $\Sigma$ | smoothed $\Sigma$ | VarPro $\Sigma$ |
|---|---|---|---|
| worst 8 (channel) | 0.29-0.85 | 0.18-0.50 | **0.16-0.22** |
| 2 controls | 0.11-0.16 | 0.11-0.17 | **0.07-0.12** |

Each node took 15-38 residual evaluations. The fitted axes tracked the measured second moments, and the node where
smoothing had hurt (0.29 to 0.39) was repaired (0.17). The prototype also showed that $\mu$ and the dipole
coefficients are nearly redundant: to first order, a small shift of the centre *is* a dipole. So we pinned the centre
at the node, $\mu_i = x_i$, kept the dipoles, and left three nonlinear parameters per row.

## VarPro from random probes (slice 36)

Nothing in the formulation needs impulse data. With random probes $z_l$ and responses $y_l = H_dz_l$, row $i$ reads

$$\frac{y_l(i)}{m_i} = \sum_p c_p(i)\, g^{(p)}_l(i;\theta_i) + s_i\, z_l(i), \qquad
g^{(p)}_l(i;\theta_i) = \sum_{j \ne i} \psi_p\!\big(L_i^{-1}(x_j - x_i)\big)\, m_j\, z_l(j),$$

with $\psi_p$ the LG modes and $s_i$ the spike. The regressors of row $i$ depend only on its own $\theta_i$, so the
problem still splits into $n$ independent small fits, each a VarPro problem with three nonlinear parameters and an
inner $k \times (m+1)$ least squares that includes the spike. No applies are added.

Slice 36 refitted the ten forensic nodes from only $k = 20$ probes, scored against the measured columns.

| model | worst 8 | controls |
|---|---|---|
| Gaussian, no spike | 0.34-0.98 | 0.27-0.31 |
| Gaussian + spike | 0.35-0.81 | 0.29-0.32 |
| **Gaussian + dipoles + spike** | **0.22-0.42** | **0.19-0.21** |
| level $\le 2$ + spike | 0.21-0.61 | 0.16-0.20 |

Twenty random projections came within about 0.05 of the fit from the whole measured column. The spike was needed even
to fit $\theta$, the dipoles did the work a free centre would have done, and level 2 overfitted one node at $k = 20$
(0.61, a 42 km axis), consistent with a budget rule $k \ge 2(m + 3)$ for $m$ linear features.

Two addenda tested the starting ellipsoid. Starting from the pointwise (inflated) ellipsoids, 7 of 10 nodes converged to
the same answer, so the basin is wide, but the most inflated node stuck at 0.82 with a 51 km axis. Starting from tiny
circles fixed that node but stalled elsewhere: a tiny envelope covers so few nodes that the residual is nearly flat in
$\theta$. Failures (residual above 0.5): smoothed 0 of 10, pointwise 2, tiny 3. No single start dominated, but each node
was solved by at least one of {smoothed, tiny}, which suggested multiple starts selected on held-out data.

## The lgpsf library (slice 37)

The plan became a standalone library, lgpsf, started on 2026-07-23 and written first in Python. Its core is a
whitened VarPro fit: the mass matrices are confined to one whitening layer; the Jacobian is Kaufman's simplification
(Kaufman 1975), which drops a term that vanishes at the solution and is computed in one reverse sweep; the
spike enters by a Frisch-Waugh-Lovell projection with the diagonal node kept in the data; and the inner solve is an
equilibrated, rank-safe SVD. Each fit ran a portfolio of starts {smoothed, pointwise, tiny} and kept the lowest final
cost, and optionally a second stage that released the centre.

On the slice-34 nodes (300 fits in about 10 s), the library reproduced slice 36's numbers essentially digit for
digit, despite a different spike treatment, Jacobian and inner solve. With more probes, Gaussian + dipoles + spike went from 0.22-0.49 (worst 8) at $k = 20$ to
0.19-0.39 at $k = 100$; the level-2 overfit was gone by $k = 50$; and at $k = 100$ every node but one sat in or below the
full-column VarPro band (0.16-0.22). The portfolio made the start question disappear: the traps of slice 36 never
surfaced, at no extra applies.

![Slice 37: lgpsf's fitted 2-sigma ellipses (blue; solid k = 20, dashed k = 100) follow the measured second moments (black) at the channel nodes, where the pointwise a-priori ellipse was 3-6 times too wide.](figures/ch04_lgpsf_ellipses.png)

![Slice 37: column residual against probe budget for three models and the free-centre release; with dipoles and spike most channel nodes reach the idealized full-column band (grey) by k = 50.](figures/ch04_lgpsf_vs_k.png)

Releasing the centre helped where expected: the node with a 9.6 km advective shift improved from 0.40 to 0.32
($k = 50$), with $\mu$ moving 8-14 km down-channel. But one control's centre ran 3000 km off the domain, and another
drifted 50 km. A no-spike addendum confirmed the spike's role from the other side: 8 nodes did not care, but the two
whose diagonal carried the largest share of the column norm (0.675 and 0.689) were poisoned at every $k$. Where the
spike is not needed its coefficient is about $10^{-6}$, so it is free insurance.

## The whole operator (slice 38)

Slice 38 fitted all 6557 rows from the real probes of slice 32 (fit pool from the first slots, error on the 250 held-out
pairs, so the numbers compare directly with chapter 3). Two failures came first, both cases of the deployed operator
differing from the object cross-validation had scored. With the centre released by default, the white error was
**1.646**: near-dead rows chased noise with centres drifting 16-36 km, and release shipped on 91% of live rows while
buying nothing (median row error 0.155 released against 0.140 pinned). Pinning the centre gave 0.236. The rest was one
row extrapolating outside its window, which produced the rule that the deployed support is the fit window (chapter 3).

| white error | $k = 20$ | $k = 40$ | $k = 100$ |
|---|---|---|---|
| lgpsf, full mode ladder (shells, levels 0-6) | **0.0608** | 0.0320 | **0.0147** |
| lgpsf, wedge ($\ell \le 2$, level-ordered) | 0.0608 | **0.0309** | 0.0150 |
| `psfladder` (chapter 3) | 0.120 at $k = 10$ | 0.038 | 0.024 (0.021 at $k = 200$) |

At $k = 100$ lgpsf (0.0147) beat the prototype at $k = 200$ and the 692-apply surrogate (0.0350): the most accurate
approximation of the Pine Island Hessian built at any budget. Row by row the gain held across the distribution (median,
90th and 99th percentiles 0.076 / 0.144 / 0.209 against 0.114 / 0.206 / 0.514). Matching the prototype was harder than
expected because of its structural advantages: its fitted object *was* its sparse deployed form; it chose one wedge
globally from about $10^5$ held-out equations, not per row from about 20; and it symmetrized. With those matched, the
fitted ellipsoid won even at smooth friction, where the prior was nearly right. The wedge reached the full ladder's
$k = 100$ quality at a sixth of its fit time (0.09 against 0.53 s per row).

An addendum tested an adaptive policy, MarginGreedy, which grew the set of modes by one-step profit behind a noise gate.
Without the gate it tied the best fixed policy at $k = 20$ (0.0601) but trailed the wedge about twofold at $k \ge 40$
(0.0430 and 0.0319), at higher cost. Its profit score is normalized by the projected column norm, so nearly redundant,
ill-conditioned modes can score high on noise. It was parked, and the wedge became lgpsf's default.

## Rough friction again (slices 39, 39b)

The real test was the slice-34 batch at the rough MAP, with the wedge, the centre pinned and window-clipped deployment.

| QC (held-out) | $k = 20$ | $k = 50$ | $k = 100$ |
|---|---|---|---|
| lgpsf, smoothed $\Sigma$ | **0.186** | **0.090** | 0.057 |
| lgpsf, pointwise $\Sigma$ | 0.192 | | **0.055** |
| `psfladder`, smoothed / pointwise | 0.303 / 0.667 | — / 0.565 | 0.106 / 0.414 |

lgpsf beat the prototype 1.6-1.9 times at every budget. At $k = 100$ all eight channel nodes had column residuals of
0.079-0.136, below the idealized full-column fit of slice 35, including the advected node at 0.117 with its centre
pinned. And fitting $\theta$ made the smoothing repair unnecessary at this state: from the raw pointwise ellipsoids,
3-6 times too wide, the QC was the same. The a-priori $\Sigma$ now served only as the starting point, the window and the
baseline.

Slice 39b qualified this at the second Newton iterate of the same leg, where friction was mid-transition. There, at
$k = 20$, pointwise ellipsoids gave 0.240 against 0.191 smoothed. The pointwise width reached 72 km (21.5 smoothed;
about 30 at the MAP), with windows around 360 km, and 20 equations could not recover from such a start. Fitting absorbs
ordinary prior error at any budget tested, but not pathological outliers at small $k$. We kept the 15 km smoothing as
cheap armour against outliers, no longer load-bearing at production budgets (a plain outlier clip might do the same).

## The port to C++

The Python version of lgpsf was frozen on 2026-07-25 and the port to header-only C++ began the same day; the next day the
C++ whole-operator fit reproduced slice 38's 0.0147 exactly. The C++ is the library that the later chapters use. It
made two decisions of this chapter its defaults: the centre pinned, with release opt-in, and the wedge ladder.

## What we kept

- Each row's ellipsoid fitted by VarPro: three log-Cholesky parameters, the linear coefficients (spike + LG wedge)
  eliminated exactly, Levenberg-Marquardt outside, the Kaufman Jacobian.
- The centre pinned at the node; the dipoles absorb shifts.
- The spike column in every inner solve, including when fitting $\theta$.
- Several starting ellipsoids per row, the best kept by cost.
- The level-ordered wedge as the mode policy; $k \ge 2(m + 3)$ as the budget rule.
- The a-priori ellipsoid reduced to a starting point, window and baseline; smoothing kept as outlier armour.
- The lgpsf library (Python prototype, then C++) as the home of the fit.
- From the pilot: a frozen build is fine within a regularization level and must be rebuilt when the state moves far.

## What we dropped, and why

- **One frozen preconditioner across a regularization drop**: 57 Newton / 22930 Stokes Krylov iterations against 10 /
  11318 for the regularization alone.
- **Fixed a-priori ellipsoids**: 3-6 times too wide at rough friction, and the LG basis repairs a wrong width slowly.
- **A free or released centre**: redundant with the dipoles; on the whole operator it chased noise (white error 1.646),
  and single centres ran 50 km to 3000 km away.
- **Two-stage ellipsoid estimation** (moments, then coefficients): the moment ellipsoid is not the fit-optimal one.
- **A single starting ellipsoid** (any of smoothed, pointwise or tiny): each fails somewhere.
- **MarginGreedy adaptive mode selection**: trailed the wedge twofold at $k \ge 40$; its profit score rewards
  ill-conditioned additions. Parked in lgpsf.

## References

- G. H. Golub, V. Pereyra, The differentiation of pseudo-inverses and nonlinear least squares problems whose variables
  separate, *SIAM Journal on Numerical Analysis* 10 (1973) 413-432.
- L. Kaufman, A variable projection method for solving separable nonlinear least squares problems, *BIT* 15 (1975)
  49-57.
- A. Ruhe, P.-Å. Wedin, Algorithms for separable nonlinear least squares problems, *SIAM Review* 22 (1980) 318-337.

## Sources

- The slice record, slices 33-39b, 2026-07-22..25 (dated from its revision history).
- The method note on fitting the ellipsoids by VarPro (2026-07-23), source of slice 35's formulation and table; to be
  published under `docs/history/notes/`.
- The project history written 2026-08-24 (the era 2 summary and its table of dead ends) and the method-development
  digest of the slice record (slices 0-40), for cross-checks.
- The public lgpsf repository: its commit history (start 2026-07-23, freeze and C++ port 2026-07-25, the 0.0147
  reproduction 2026-07-26) and the README of its archived Python prototype.
- Figures from the slice record's figure folder (slices 33 and 37).

<!-- nav -->
[← 3. From probing the Pine Island box to the LG split](03-probing-to-lg-split.md) · [Contents](README.md) · [5. Into the inversion code: GLR-Woodbury and symmetrization →](05-glr-woodbury-and-symmetrization.md)
<!-- /nav -->
