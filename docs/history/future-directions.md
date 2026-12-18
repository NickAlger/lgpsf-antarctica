# Future directions

<!-- nav -->
[← Tried and abandoned](tried-and-abandoned.md) · [Contents](README.md) · [Method notes →](notes/README.md)
<!-- /nav -->

Ideas explored far enough to have evidence or a design, then parked, mostly because the paper's method was locked while
the campaign ran. None was refuted. Each entry says where a restart should begin.

Notation follows the chapters. $H$ is the Newton operator (Gauss-Newton (GN) or full Hessian, plus the regularization),
$B$ is the fitted sparse LGPSF approximation of the misfit Hessian $H_d$, $F$ is the prior-whitened $B$ that the global
low-rank (GLR) stage decomposes, $\mathrm{rel}_g=\|g\|/\|g_0\|$ is the relative gradient, and qcE is the fit's held-out
energy error (chapter 5).

## 1. Where to switch from Gauss-Newton to the full Hessian

**What it is.** Production runs GN until $\mathrm{rel}_g<10^{-1}$ and the full Hessian after that (chapter 6). This
threshold is the most ad hoc choice in the method. An early switch risks short Newton steps spent crossing the region
where the full Hessian is indefinite. A late switch risks extra CG work, and GN eventually stops making progress.

**Why it was parked.** $10^{-1}$ was a judgment call made on one continental trajectory, and the campaign needed a fixed
schedule.

**What is known.**
- **An early switch.** On that trajectory, switching at $\mathrm{rel}_g=0.37$ sent the first full step to 1.26, a 3.4x
  excursion. $10^{-1}$ fires after the excursion has cleared, and the decision note judged 0.37 to 0.04 workable.
- **GN only.** A GN-only continuation stalled near $2\times10^{-3}$ in a period-2 cycle. Its useful work was done by
  about $5\times10^{-3}$, which is why that day's run summary recommended switching there. A companion note argued that
  this figure only answers "when has GN nothing left?".
- **The indefinite band.** The full Hessian turned indefinite near $\mathrm{rel}_g\approx5$-$7\times10^{-3}$, the same
  place where GN runs out. Full Newton spent 12 iterations and 170 linearized solves (12% of its total) there on
  negative-curvature exits, then cleared the band unaided.
- **Gamma $10^{-3}$ on tag K (2026-10-24).** Switched at $\mathrm{rel}_g = 0.072$ (iteration 30); negative curvature
  appeared from the switch on, and over iterations 30-70 (37 solves ending on it, mostly short line-search steps)
  $\mathrm{rel}_g$ fell only to $2.5\times10^{-3}$, after which 19 iterations converged to $6.9\times10^{-8}$. Whether a
  later switch would have been cheaper on this run is not settled by it (chapter 10).
- **Spread.** Across six repeats the GN stage took either 16 or 20-22 iterations, and the total ranged from 25 to 43
  Newton iterations. Any comparison needs repeats.
- **Since tag K.** The switch triggers no rebuild. The economic rule prices the mismatch between the GN-built
  preconditioner and the full Hessian as excess CG iterations (chapter 10).

**Where to start.** Sweep $10^{-1}$, $3\times10^{-2}$, $10^{-2}$ and $5\times10^{-3}$ on the ninth mesh with tag K's
deterministic rebuild clock, at least three probe seeds per arm. Compare cumulative linearized solves to
$\mathrm{rel}_g=10^{-5}$. If the optimum is not flat, try a data-driven switch before tuning a constant: the
model-agreement and rate-based rules surveyed in chapter 6 (NL2SOL; Fletcher and Xu, 1987). Figure 1 (section 8) shows
the trade-off on a toy problem.

## 2. Saddle-free Newton

**What it is.** Saddle-free Newton (Dauphin et al., 2014) steps with $-|H|^{-1}g$, which flips the sign of every negative
eigenvalue. Here it is applied in the Krylov subspace. With an SPD preconditioner $M$, $M^{-1}H$ is self-adjoint in the
$M$ inner product. Lanczos in that inner product gives a basis $V_k$ and a symmetric tridiagonal $T_k$, and the step is
$V_k|T_k|^{-1}V_k^T(-g)$. Lanczos does not break down on an indefinite $H$, and once every Ritz value is positive the step
is the Newton step, so no switch-back rule is needed.

**Why it was parked.** It was the default from 2026-09-15 to 09-20. Its cost fell within the run-to-run spread of full
Newton, so it was left for a later paper. Since then tag K's own CG has removed most of the special cases it was adopted
to avoid (chapter 10).

**What is known.**
- **The matched A/B.** In three matched continental arms, GN then saddle-free used 7.3% fewer Krylov iterations than GN
  then full Newton. It had no negative-curvature exits, against the CG arm's 9 exits, 4 zeroed steps and 3 resulting
  rebuilds. The two arms had already diverged at iteration 1, before anything was flipped.
- **Repeats.** Saddle-free took 26, 41 and 30 Newton iterations; full Newton took 41 and 25.
- **The stopping test.** It must be on $|H|x=b$, and in the same norm as CG's test. The residual is exact from the
  Lanczos relation, $|e_k^Ty|\,\|\tilde p_{k+1}\|$. An early version that used a norm 24x stricter looked better for
  that reason alone.

**Where to start.** Tag K's CG already prints Lanczos eigenvalue estimates, so $T_k$ is available. Add the
$|T_k|$ step behind an option, and run repeated pairs against tag K at gamma $10^{-2}$ and $10^{-3}$. The economic rule
should then count excess on the $|H|$ system. Saddle-free Newton is also one of the globalization levers for the
gradient sawtooth near the switch, with a trust region and a negative-curvature direction (chapter 10).

## 3. Correlated probes

**What it is.** Draw probes from a Gaussian random field instead of white noise. The natural field is $z=A^{-1}w$, with
$w$ white and $A=-\nabla\cdot(4H\eta\nabla)+b$ the screened-Poisson surrogate behind the a-priori ellipsoids (chapter 7).
Its covariance is $A^{-1}MA^{-1}$.
- **Why the norm matters.** The fit converges to the true row's projection in the norm the probe covariance induces.
  White noise gives the mass norm, a default rather than a choice. The preconditioner is applied to smooth vectors, not
  to white noise.
- **Mesh independence.** Samples of $A^{-1}MA^{-1}$ are $L^2$ functions in 2D, so the target should stop moving under
  refinement.
- **Coarsening.** The window coarsening's error should return to second order.

**Why it was parked.** It was scheduled after the row redistribution and the conventional-Newton baseline, and then the
campaign took priority. Nothing has been run.

**What is known.**
- **The form.** A ladder of correlation lengths per probe set (the local width, then shorter) keeps the high LG modes
  identifiable. One stiffness matrix with shifted diagonals gives the whole ladder from a single multi-shift or Chebyshev
  solve.
- **Probe order.** Interleaving the bands lets both the cross-validation folds and the held-out QC span every band.
- **Risks.** The high modes and the diagonal spike become harder to see.
- **The judge.** QC values are not comparable across the change; use CG iterations per decade at equal build cost.

**Where to start.** lgpsf is probe-agnostic, and lgpsf-hessian's `lgh_fit_probes` fits from caller-supplied probe pairs
at a fixed count. Two ninth-mesh builds, white against correlated at the same count, judged by CG rate, need no library
change. A free first check is to re-read the three-mesh probe-covariance study (chapter 7). If the framing is right, the
white-noise fit's drift across meshes looks like an $L^2$ target chasing the diagonal singularity.

## 4. Formats beyond sparse $B$ and the GLR

**What it is.** A study (2026-10-12) of what would replace the two current formats for larger problems, 3D elastic
full-waveform inversion in particular. It found two separate failures:
- **The sparse $B$.** Wide rows make it the wrong data structure; the row model itself is fine.
- **The GLR.** Its rank is not low. $F$ has a head of a few hundred to a few thousand global modes, and below that a
  high-rank, increasingly local body. The number of eigenvalues above 1 grows about as $\gamma^{-0.6}$.

**Why it was parked.** It is work for later papers.

**What is known.**
- **Class-banded symmetrization.** Bin rows into energy classes $\lfloor\ln w^2/\tau\rfloor$ with $\tau=2$-$3$. Average an
  entry when its two rows are in the same or adjacent classes, and otherwise keep the weaker row's value. Against 531
  true impulse columns it scored 0.206-0.211 against production's 0.214, while plain averaging left 15% of columns
  worse than zero. The rule is separable, so a matrix-free operator can apply it exactly.
- **Treecode rows.** Coarsened column moments, shared across rows, replace each row's sum.
  - On albmap_75 (2D): the widest rows 8-14x cheaper, total work only 20-35% lower (the median row has 28 entries).
  - In 3D: break-even at $\sigma/h\approx4$-8, and 3-27x less storage at $\sigma/h=12$, for an added error of
    1e-3-6e-3 (the fit's qcE was 0.108).
  - Three rules were required: keep the window, compute the row's own node exactly, and use an absolute opening angle.
- **Capped GLR plus Krylov.** Keep only the GLR's head and use it to precondition an inner Krylov or fixed-degree
  Chebyshev solve.
  - On the continental gamma $10^{-2}$ spectrum (15,229 eigenvalues above 1): rank 4000 left 24 CG iterations to
    $10^{-6}$, and rank 8000 left 14, against 8 at full rank.
  - Sampling and log-determinants follow from Lanczos and Hutchinson estimates (about $10^{-3}$ relative with 30 probes).
  - It needs $I+F$ to be SPD, which it is not: $\lambda_{\min}(F)$ was $-19$ in a subregion and $-29$ to $-125$ on
    the continent. The interim fix: a Lanczos run on the tail that flips eigenvalues below about $-0.5$.
- **Sparse multiresolution Cholesky.** In a 5,728-node subregion, a KL-optimal (Vecchia) inverse Cholesky factor of the
  posterior covariance reached 17 nats from the posterior at 23 nonzeros per column. The GLR needed 609 numbers per
  column for 18 nats, and gave 447 nats at equal storage. The Vecchia factor needs entries of the posterior covariance;
  an incomplete Cholesky of the precision needs only $H$, but broke down on small patterns.
- **Rejected as the main line.**
  - H-matrices built from matvecs: $10^4$-$10^5$ applies in 3D.
  - A distributed H-Cholesky core: no maintained one exists.
  - A Gram ("half-PSF") row model: PSD by construction, but hurt in practice by discretization, finite bandwidth and a
    large pre-asymptotic part.
  - For seismic problems, LGPSF for reflections plus a low-rank term for transmission is preferred.

**Where to start.** Cap the GLR at a quarter of its rank on the ninth mesh, add a Chebyshev inner solve, and compare
Newton-CG cost with the full GLR. Count the eigenvalues of the continental $F$ below $-1$ and $-0.5$ by Lanczos on
albmap_75 and albmap_40: this decides how long deflating the negatives can serve as the fix. lgpsf-hessian already has
incremental rank growth, sampling and log-determinants (chapters 7, 9).

## 5. A standalone LGPSF operator

**What it is.** A matrix-free replacement for the assembled $B$, square or rectangular:
$$H\approx M_Y\,(\hat E+K\hat\Lambda)\,M_X .$$
- $M_X$ and $M_Y$ are the column and row masses.
- $\hat\Lambda$ coarsens column values onto the boxes of a fixed dyadic pyramid. It is geometry only.
- $K$ holds each row's kernel at the boxes in its cut.
- $\hat E$ is the exact part: narrow rows, the own node and the spike.

Today's $B$ is the case $K=0$, so each row can take the cheaper form. The transpose reuses the same data in reverse.

**Why it was parked.** The design is complete, but nothing is implemented, and the choice between variants C and H
below is open.

**What is known.** The $B$ matvec dominates the GLR build (67-81% on albmap_75), and it is bound by the heaviest rank's
nonzeros, 27-96x the mean.
- **Variant P** (pointwise kernel, Chebyshev proxies). Error 2e-4 to 5e-3, but no communication gain in 2D.
- **Variant C** (each row on the fit's own graded cells, snapped to a global pyramid so rows share them).
  - It matches pointwise deployment to about 1% against the 531 impulses, and the shared grid does not hurt the fit.
  - On albmap_75 it cut per-rank communication 4-6x and the widest rows' cost 5-20x.
- **Variant H** (a hybrid H1 matrix from the assembled $B$: each block low rank or sparse, whichever is cheaper).
  - On albmap_75 it gave 0.63x the nonzeros, a 2.1x faster apply, and 12-18x less communication at the busiest rank.
  - Work max/mean fell to 3-8, from 31-58.

**Where to start.**
- **Variant C:** refit on fully shared cells.
- **Variant H:** build its blocks by adaptive cross approximation from the row models, so $B$ is never assembled.
- **Placement:** the design targets lgpsf, with a PETSc adapter in lgpsf-hessian.

## 6. Column-owner phases for the fit

**What it is.** A row's owner currently gathers every window column's probe data, then coarsens, re-scores and assembles
the row; only the search migrates. The plan ships the model instead. Each phase is a sum over the window's columns, so
the column owners compute partial sums and return them (cells, re-score design blocks, assembled entries).

**Why it was parked.** It was judged too complex for its gain, on the expectation that a simpler design exists. The table
row search (tag H, chapter 8) also cut the fits' projected share of a build from about 72% to 20%. That left the GLR as
the dominant cost.

**What is known.** On albmap_40 the rank holding the widest windows had about 100x the mean window nodes. The fit's wall
time was 13-17x the mean work, while the row balancer reported 1.10 (chapter 7 explains its ceiling). Column ownership
would cut window nodes per rank from 57x to 12x the mean. A review found that the re-score must return design blocks,
and that reproducibility across rank counts needs reproducible summation.

**Where to start.** The public plan is lgpsf `dev/column-owner-phases-plan.md`. Its stage 0, phase timers on the cluster,
decides whether anything is still needed. Variant C of section 5 may be the simpler design.

## 7. An interactive impulse-response viewer

**What it is.** A map of the continent where a click shows the impulse response $M^{-1}H_dM^{-1}e_i$, with zoom, for
talks. The true response costs two Stokes solves per click, so the viewer runs on precomputed approximations.

**Why it was parked.** It is outreach and was never scheduled. A design note (2026-09-22) exists; nothing is built.

**What is known.** Sizes are for albmap_75 (409,545 rows).
- **An analytic layer.** Each row's ellipsoid and LG coefficients, 50-100 MB in total. It renders instantly at any zoom
  in a static web page, with a probe-count slider and the mode ladder.
- **An accuracy layer.** The sparse $B$ plus a rank-200 correction against the true Hessian (section 9), under 1 GB. It
  must be checked against true impulses first.

**Where to start.** The inputs exist: the fit dumps and the 531 true impulses on albmap_40 (chapter 8). Build the
analytic layer, and show the truth beside the model at those points.

## 8. Continuous-time Newton variants as a teaching aid

**What it is.** Each method is drawn as a flow $\dot x=-G(x)^{-1}\nabla f(x)$ over contours of a small least-squares
problem: $G=I$ (gradient descent), $J^TJ$ (GN), $\nabla^2f$ (Newton) or $|\nabla^2f|$ (saddle-free).
- **The model** is $m(x,y)=(10(y-x^2),x,y)$, with data $d=m(x_*)+\rho\nu$, where $\nu$ is normal to the model surface
  at $x_*$.
- **What $\rho$ controls.** $x_*$ stays stationary for every $\rho$; only the second-order term that GN drops changes.
  Below $\rho\approx-5.55$, $x_*$ becomes a saddle.

**Why it was parked.** A side exercise (2026-09-19), outside the paper.

**What is known.** In Figure 1 the flows follow GN, then switch where the Hessian is indefinite
($\det H=-9297$). The GN and saddle-free continuations reach the minimizer. The Newton flow is drawn along the singular
set and is still short of the minimizer at the time horizon (gradient $3.4\times10^{-2}$, against $4$-$5\times10^{-3}$
for the other two).

![Figure 1. Toy problem at rho = 3. After a GN trunk (solid blue) into the indefinite region, the GN and saddle-free continuations reach the minimizer (+); the Newton continuation (dashed red) is pulled along the singular set det H = 0 (grey dashes).](figures/fd_continuous_flows.png)

**Where to start.** The script (about 200 lines of NumPy) is in the working records, and the description above is enough
to rebuild it. Sliders for $\rho$ and the switch point would make it a classroom demo.

## 9. Deflation against the true Hessian, and sampling with a varying proposal

**What it is.**
- **Deflation** corrects the GLR with the dominant error modes. The error directions come free from the probe residuals
  $H_dz-Bz$; a few true applies give their exact values (chapter 5).
- **Sampling.** A cheaply rebuilt approximation gives MCMC a proposal $N(m(x),\tilde H(x)^{-1})$ that varies with the
  state. This was the original motivation for the whole line of work (chapter 1).

**Why it was parked.** The paper is deterministic and uses only the solve. Deflation pays only when the fit's error has
outlier modes.

**What is known.**
- **Pine Island (slice 40).** 110 certified modes from 500 true applies closed the gap to 3/6/8/11 iterations to
  $10^{-2}$, $10^{-4}$, $10^{-6}$ and $10^{-8}$. Free directions plus a 50-apply value pass gave 5/12/18 against
  12/26/36.
- **A smooth heat problem.** More probes beat deflation at equal budget.
- **The library.** lgpsf-hessian provides `lgh_glr_correct_probes`, `lgh_glr_sample`, `lgh_glr_factor`, `lgh_glr_pow`
  and `lgh_glr_logdet`. Its heat example computes a whole posterior, with samples, from 60 true Hessian applies.
- **What exact Metropolis-Hastings needs** with a varying proposal, at each state: a sample, the reverse quadratic form,
  and the log-determinant difference. With a capped GLR (section 4), the tail's log-determinant is only stochastic.
  Three remedies, cheapest first:
  - a penalty-method acceptance test (Ceperley and Dewing, 1999; Nicholls, Fox and Watt, 2012);
  - a tail frozen at the MAP;
  - a factorization per state.

**Where to start.**
- **Deflation:** one correction run on the continent. If the correction's eigenvalue range hugs zero, buy probes
  instead.
- **Sampling:** begin with a fixed proposal built at the MAP (one build), then let it vary in the order above.
- **Reading:** the lgpsf-hessian README and its `docs/` deflation notes.

## 10. Smaller items

- **Stop on a predicted decrease below the objective's accuracy.** In one repeat run the search direction from iteration
  32 on predicted a decrease of about $4\times10^{-11}$ of the cost. That is below what state solves at tolerance
  $10^{-10}$ resolve, so the Armijo test became noise, and nine inner solves of about 30 minutes each were wasted. Tag K
  made an exhausted line search an explicit failure (chapter 10), but it has no accuracy-based stop. A test of
  $|g^Tp|/|J|$ against the state tolerance was deferred, to avoid changing the method mid-campaign.
- **The two-projection GLR filter.** The production inverse, $f_cI+U\,\mathrm{diag}(f-f_c)U^T$, stays positive only while
  $U$'s orthonormality defect is below about $c/\lambda_{\max}$. The form $U(f\circ U^Tw)+f_cP(Pw)$, with $P=I-UU^T$, is
  positive for any $U$ and costs two more rank-sized products per apply. It is not implemented; the change would sit in
  lgpsf-hessian's filter core and cover every spectral function. Chapter 9's defect came from the eigensolver, so this
  is a guard for the future.
- **The deflated sketch extension** (`extend_deflate` in lgpsf-hessian): implemented, off by default (chapter 9).

## References

- D. M. Ceperley, M. Dewing, The penalty method for random walks with uncertain energies, *Journal of Chemical Physics*
  110 (1999) 9812-9820.
- Y. N. Dauphin, R. Pascanu, C. Gulcehre, K. Cho, S. Ganguli, Y. Bengio, Identifying and attacking the saddle point
  problem in high-dimensional non-convex optimization, *Advances in Neural Information Processing Systems* 27 (2014).
- R. Fletcher, C. Xu, Hybrid methods for nonlinear least squares, *IMA Journal of Numerical Analysis* 7 (1987) 371-389.
- G. K. Nicholls, C. Fox, A. M. Watt, Coupled MCMC with a randomized acceptance probability, arXiv:1205.6857 (2012).

## Sources

- The Newton-schedule decisions and run summary of 2026-09-14; the saddle-free Newton note (2026-09-14) and its A/B record
  (2026-09-15); the run plan's open items of 2026-09-20.
- The correlated-probes idea note (2026-09-09).
- The linear-algebra formats report and its review (2026-10-12..14), with the symmetrization, treecode and capped-GLR
  sub-studies; the treecode idea note (2026-09-29).
- The LGPSF operator plan (2026-10-12..13).
- lgpsf `dev/column-owner-phases-plan.md` (2026-10-09) and the coverage-balance measurement.
- The impulse-viewer note (2026-09-22) and the continuous-flow script (2026-09-19).
- The GLR inverse stability note (2026-10-15).
- lgpsf-hessian: README, `fit.h`, `glr.h`, `examples/heat/README.md`.
- Chapters 1 and 5-10 of this history.

<!-- nav -->
[← Tried and abandoned](tried-and-abandoned.md) · [Contents](README.md) · [Method notes →](notes/README.md)
<!-- /nav -->
