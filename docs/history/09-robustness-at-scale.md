# 9. Robustness at scale: memory, failed trials, the indefinite preconditioner (2026-10-11..19)

<!-- nav -->
[← 8. The paper's configuration and the row fit on albmap_40](08-paper-configuration-and-row-fit.md) · [Contents](README.md) · [10. The tag K Newton loop →](10-tag-k-newton-loop.md)
<!-- /nav -->

Chapter 8 ended with the table adopted as tag H and the regularization sweep restarted on albmap_40, 24 nodes (1,152
MPI ranks) per run, seven values of $\gamma$ from $10^0$ to $10^{-3}$. The method was settled; the question of this
era was whether it would run to the end at the small $\gamma$, where the Hessian is stiffest and the GLR largest. Three
failures answered it, each at a different layer: memory in the GLR build (tag I), a line-search trial that killed the
run instead of being backtracked (tag J), and a preconditioner that CG declared indefinite. The third took a week and
ended in the dense eigensolver.

## Tag I: the GLR memory redesign (2026-10-11..12)

Five of the tag H sweep's runs converged ($10^0$ to $10^{-2}$). The $3.16\times10^{-3}$ run died out of memory in its
second build, and the $10^{-3}$ run was cancelled before it met the same wall. The cause was the sketch schedule. Tag
H warm-started each build at the previous build's kept rank divided by $\varrho = 0.7$; at a rank-capped $\gamma$ that
meant a one-shot sketch at the ceiling, $\ell = 48{,}000$. A one-shot build holds three distributed blocks of $\ell$ columns through
the eigensolve plus the dense eigensolver's workspace (399 MB per rank at 48,000), about 1.75 GB per rank against about
1.0 GB for the same width reached by extension, and it was requested on ranks already at 3.4-4.4 GB. The anatomy
showed two other large items: the CHOLMOD factor of the prior (chapter 8) was replicated on every rank, 596 MB × 48 =
28.6 GB per node, and a few ranks, those with the largest fit windows (18-20 M nonzeros of the fitted operator against a mean of
320 k), grew over the first 10-20 Newton iterations, consistent with retained fit transients.

We rejected moving to 48 nodes, which would have forfeited the scaling comparisons between runs, and fixed the
memory instead. The decisions, taken on 2026-10-12:

- **A fixed doubling sketch ladder**: every build climbs $4000 \to 8000 \to 16{,}000 \to 32{,}000 \to 48{,}000$ from
  4000, extending the basis at each rung, and stops at the first rung with kept $\le 0.7\,\ell$ or at the ceiling. No
  warm start and no data-dependent jump. A build is then a function of the operator alone.
- **The prior factor shared per socket** in an MPI shared-memory window: two copies per node instead of 48, about 27
  GB per node saved. Every solve stays bitwise the same.
- **The old preconditioner freed at the start of a rebuild**, before the fit, and the extension's old basis freed as
  soon as it is copied (about 13 GB per node at the last rung).
- **A failed build is a hard error**: the fit layer failing, a non-finite qcE, qcE at or above a cutoff (1.0), or a
  failed or non-finite eigensolve stops the program. No fallback to the previous build. A build whose qcE stays above the
  strategy's target after the last rung is used, with a warning.
- **A memory line** per Newton iteration and per build (anonymous memory per rank, its maximum and the heaviest
  node's sum, shared memory, the per-build high-water mark), and `malloc_trim` after every build to return the fit's
  freed transients.
- **NaN guards** in the state solver: tag G's $10^{-3}$ run on albmap_75 had looped hundreds of thousands of times in
  the state solver's inner line search on a NaN residual until it was cancelled by hand.

lgpsf-hessian fails only on its own invariants (a failed factorization or eigensolve); policy on its numbers, the memory
line and the guards live in the inversion code (ymir).

The laptop gates passed (the golden Pine Island run's final line identical to tag H's;
the ninth-mesh CHOLMOD run identical; a ninth-mesh Newton run on the same path, 15 iterations to the same cost). The
laptop's MPI has no shared memory, so the shared factor's multi-rank path first ran on Stampede3, in a 48-rank unit test
and then the gate. A ladder smoke at the albmap_40 MAP (16 nodes, ceiling 24,000) reached the same GLR as tag H's
schedule (kept 16,852, the same spectrum bounds) in four rungs instead of six; the F stage cost 43-44 ms per new column
in both tags, the build 2,164 s against 2,230, and the node-0 peak fell from 130 to 93 GB.

## Tag J: failed trials are backtracked (2026-10-12..13)

The sweep was rerun on tag I. Four runs ($10^0$ to $3.16\times10^{-2}$) converged; $10^{-2}$ died at Newton iteration
23 and $10^{-3}$ at iteration 16, both on tag I's own state-solver guard. The anatomy was the same in both. The CG for
the Newton direction had been stopped by its budget with the residual growing; the full step put the friction field at
$10^{30}$-$10^{34}$; the Stokes solve at that trial produced a non-finite number; the guard stopped the run. Tag H had
met the same kind of trial (friction $7\times10^{14}$) and simply backtracked. The guard had made a recoverable trial
fatal.

We decided that an absurd, infinite or NaN trial is acceptable as long as backtracking can recover from it. Tag J
(2026-10-13) changed only what happens after a failed trial:

- the state solve never aborts: a non-finite residual or Newton step, or an inner line search that finds no finite
  residual, marks the solve as failed and keeps the last finite state;
- the cost of a failed solve is $+\infty$, so the Armijo test rejects the trial and the step is halved;
- a trial whose friction is not finite is rejected before any solve;
- an exhausted outer line search returns to the last accepted iterate and its cost;
- aborts remain only where there is no line search to fall back on (the initial cost, synthetic observations).

On the laptop, a ninth-mesh run with a first trial step 1000 times too long rejected 19 trials for infinite friction
and converged to the unprovoked run's final cost; the other three gates were unchanged. The state-solver failure itself
never triggered there (the Stokes solve converged at every finite friction) and was reviewed instead. The four completed tag I runs had no stalled or non-finite trial in their logs, so the new
binary would have followed their paths exactly, and they stood. The sweep of record became mixed tag I / tag J.

The failure path ran for the first time in production in tag K's $\gamma = 10^{-2}$ run (2026-10-21): failed state
solves at the full-step trials of iterations 23 and 29 were rejected at infinite cost, the search halved on, and the
run converged.

By 2026-10-14 six runs had converged. Every final cost equalled tag H's to seven digits with different iteration
counts: the MAP is reproducible, the path is not. The $10^{-2}$ run took 31 Newton iterations and 8.6 h, with a node-0
peak of 98.8 GB (tag H, by the same measure: 122.6 GB). The L-curve again had a bend rather than a corner, with maximum
curvature at $\gamma = 10^{-2}$.

![The tag I / J L-curve on albmap_40 (prototype of 2026-10-14; the hollow point is the $10^{-3}$ run, then still running): maximum curvature at $\gamma = 10^{-2}$, and the CG count rising steeply below it.](figures/ch09_lcurve_tagIJ.png)

## The indefinite preconditioner at $\gamma = 10^{-3}$ (2026-10-14..19)

### The symptom

The $10^{-3}$ run (tag J) ended many CG solves with `DIVERGED_INDEFINITE_PC`. PETSc's CG raises this when
$r^T B r$, the preconditioner's quadratic form at the residual, changes sign between iterations. The operator enters
only the other test (`DIVERGED_INDEFINITE_MAT`, the full Hessian's negative curvature, which is expected), so this flag
is about the preconditioner $B$ alone. The run's log confirmed it: the first flag came at Newton iteration 31, before
the switch to the full Hessian at 34, on the positive definite Gauss-Newton operator. Of 81 solves, 21 ended on the
flag, every solve that reached 11 or more CG iterations among them. The run rebuilt after each flag; a fresh build did
not help, and from iteration 67 on it rebuilt at every iteration. At Newton iteration 80, after 44.4 hours, a build shipped a fit
whose held-out qcE was 1.84, above the cutoff of 1 introduced in tag I, and the run stopped on that hard error,
unconverged at $\mathrm{rel}_g = 3.6\times10^{-3}$.

In the whitened space the applied preconditioner is

$$\Phi = f_c I + U\,\mathrm{diag}(f - f_c)\,U^T, \qquad f_j = \frac{1}{\lambda_j + c},\quad f_c = \frac1c,$$

wrapped in the prior's triangular solves ($c$ the shift, $\lambda_j = |\lambda_j^{\rm raw}|$ the kept eigenvalues,
$U = QV_{\rm kept}$, chapter 5). With $U^TU = I$ this is exactly the Woodbury inverse of $cI + U\Lambda U^T$ and is
positive definite. At the ceiling, $\lambda_{\max} \approx 1.8\times10^8$ and $c = 1$.

### First diagnosis, and its refutation (2026-10-15..16)

An analysis of the formula's stability came first. Write $U^TU = I + E$. Along a stiff kept direction the value $c /
\lambda_j$ survives the cancellation of two $O(1/c)$ terms, so $\Phi$ stays positive only while the defect $E$ is below
about $c/\lambda_{\max}$: $5.6\times10^{-9}$ in this run, $5\times10^{-8}$ at $\gamma = 10^{-2}$. Rounding in the apply
alone ($\sim \varepsilon\lambda/c \approx 2\times10^{-8}$ relative) perturbs, but cannot flip the sign. A synthetic
whitened problem with an injected defect reproduced the flag at that threshold, to a factor of 2, at every
$\lambda_{\max}$ tried. Two arrangements are positive for any basis: two projections, $U(f \circ U^Tw) + f_c P(Pw)$
with $P = I - UU^T$, and Woodbury with the actual Gram matrix (a kept × kept Cholesky per build).

A separate investigation then compared the record. Tag G's runs at $\gamma \le 10^{-3}$ on albmap_75 had built one-shot
at the 48,000 ceiling and never flagged. Tag J reaches 48,000 by four incremental extensions in every build. On the
laptop, with the tag's own code, a CHOLMOD prior with the shift $\delta = 10^{-8}$ (chapter 8) and $\lambda_{\max} =
1.78\times10^8$, an extension's new columns came out partly inside the old span: $|Q_{\rm old}^T Q_{\rm new}|$ was
$2.3\times10^{-9}$ against $3.6\times10^{-15}$ one-shot. The proposed mechanism was that the near-singular prior puts
the rounding of $F$ into exactly the stiff directions the old basis holds. Fix 1 deflated each extension's power pass
against the old basis (to about $10^{-16}$, at roughly 7% of a 48,000 build).

A replay of the run's own build at iterate 77 on 24 nodes, with and without Fix 1, refuted it. The old × new block of
$Q^TQ$ was $10^{-16}$ in **both** arms. But the kept basis $U$ had a defect of $2\times10^{-2}$ in both: the
orthonormality error sat in low-$|\lambda|$ columns (around 37,000-38,000 of the 43,868 kept), while the eight
stiffest columns were clean to $10^{-14}$. Fix 1 went back to an off-by-default option. The prior shift, measured
clean, was an amplifier (it sets $\lambda_{\max}$ and with it the margin), not a source; raising it is chapter 10's
story.

### The systematic review (2026-10-16..18)

A review started from the definition of the flag and enumerated every way it could arise:

- **How gross is the negativity?** A model of PETSc's CG recurrence with one negative preconditioner direction of
  relative size $\epsilon$ flags at about 14-23 iterations for $\epsilon = 10^{-1}$ to $10^{-3}$ and only after 36-42
  for $10^{-9}$ to $10^{-12}$. The run's flags at 11-13 iterations, each just after a fresh build, point to a negative
  eigenvalue of relative size $10^{-2}$-$10^{-1}$: a gross defect, not rounding.
- **Which defects matter?** With $\Phi$ restricted to span$(U)$, the exact smallest eigenvalue was computed for
  structured defects of size $2\times10^{-2}$ in a production-like spectrum. An entry between two low-$|\lambda|$
  columns, or a norm error of one low column, leaves $\Phi$ positive. A cross entry $e$ between a low column and a
  column of stiffness $\lambda_i$ makes it indefinite once $\lambda_i \gtrsim 1.5/e^2$ (2,500 at $e = 2\times10^{-2}$),
  and so does a coherent block over about 40 or more low columns. A low-column defect therefore flips the sign only
  through its structure, which also explains why a defective basis need not flag in every run.
- **Can the algorithms produce it?** No. Block Gram-Schmidt with CholQR2 cannot produce $10^{-2}$ on well-conditioned
  panels; the block-cyclic indexing matched ScaLAPACK's own index functions at every production size; AddressSanitizer
  runs of the library's test suite and of a laptop production model showed no memory errors.
- **Can the laptop reproduce it?** No. The library with the CHOLMOD prior at $\lambda_{\max} = 1.78\times10^8$, $N$ up
  to 40,000, ladders by extension, ranks owning no block of $T$, with both the reference ScaLAPACK and MKL's: $Q$ and $U$
  orthonormal to about $10^{-14}$ everywhere, and CG never saw a negative form. pdsyevd alone (up to $n = 2400$ and 64
  ranks) was clean too.

A replay with Intel oneMKL 2025.1's libraries at run time gave the same defect ($2.3\times10^{-2}$), so the library
version was not the variable. The replays had also exposed a flaw in the probes themselves: they solved at the loose
initial tolerance, where CG stops after two iterations and the flag cannot appear. The restart was fixed to solve at the
run's own forcing.

### The decisive probe (2026-10-19)

The probe binary printed, after every orthogonalization block, its Gram error against itself and against the columns
before it, and after every eigensolve, the orthonormality of the eigenvectors $V$ of $T = Q^TFQ$ in place. On the
iterate-77 replay, 24 nodes, 1,152 ranks, solving at the run's tolerance:

- **$Q$ was clean**: all ten block calls of the ladder at $10^{-16}$.
- **$V$ was not.** ScaLAPACK's pdsyevd as provided by Intel oneMKL 2024.0, on the $1 \times 1152$ grid with block size
  64, returned eigenvectors orthonormal to $10^{-14}$ at $n = 4000$, 8000 and 16,000, and with $\max_j |v_j^Tv_j - 1|$
  of $5.5\times10^{-2}$ at $n = 32{,}000$ and $1.95\times10^{-2}$ at 48,000 ($|V^TVx - x|/|x|$ 0.235 and 0.132 for
  random $x$). The change between 16,000 and 32,000 coincides with the size at which pdsyevd's internal dispatch
  switches to a two-stage reduction ($n \ge 650\sqrt P$, 22,062 at 1,152 ranks).
- **$U = QV$ inherited the defect exactly**: $1.949\times10^{-2}$ at the kept column whose eigenvalue (1.54) matched
  the worst raw column of $V$.
- **The flag reproduced**: the preconditioner's form went negative at the 11th application and CG stopped at
  iteration 11, the run's own pattern.

ELPA's two-stage solver (Marek et al., 2014) does not accept process columns that own no block of $T$, and the
$1\times1152$ grid had 402 such ranks at 48,000. So the ELPA backend in lgpsf-hessian runs on a near-square grid,
$32\times36$ at 1,152 ranks, with a sub-communicator of the owning ranks as the fallback. The same replay with ELPA:

| | pdsyevd (oneMKL 2024.0), $1\times1152$ | ELPA two-stage, $32\times36$ |
|---|---|---|
| build | kept 43,868 of 48,000, raw spectrum $[-415, 1.76\times10^8]$ | identical |
| $V$ at 32,000 / 48,000, $\max\lvert v^Tv - 1\rvert$ | $5.5\times10^{-2}$ / $1.95\times10^{-2}$ | $1.6\times10^{-13}$ / $2.5\times10^{-13}$ |
| $U^TU - I$, diagonal / off-diagonal | $1.9\times10^{-2}$ / $1.9\times10^{-2}$ | $2.2\times10^{-13}$ / $4.2\times10^{-14}$ |
| CG at rtol 0.02 | indefinite flag at iteration 11 | converged in 53 iterations, no negative form |
| dense phase over the ladder | 945 s | 1,080 s (+14%) |
| memory after the build | 2.09 GB per rank (max) | the same |

The preconditioner had never been the problem. **We adopted ELPA on 2026-10-19** as the default eigensolver of an
ELPA-enabled lgpsf-hessian build, with the near-square grid chosen automatically; pdsyevd remains available as an
option. On the laptop the three tag J gates with ELPA as the default gave the golden run's final line identical
(Krylov count 22,573 against 22,572) and both ninth-mesh gates identical to the printed digits. A reproducer of the
pdsyevd defect that runs without the application (a synthetic matrix with a production-shaped spectrum) is in this
repository under `tools/pdsyevd_orth/`; a report to the vendor is planned.

Two further observations about the same library are on record. On 2026-10-04 one tag G run, on 384 ranks, stopped once
with a segmentation fault inside pdsyevd's two-stage reduction, in the first GLR step of a build; the same build
repeated cleanly. And valgrind, run on the laptop on oneMKL 2024.0's two-stage path, found the eigenvector
back-transformation (`pdsbrdb_back`) reading one integer before the start of its integer workspace, about 40 times per
call; planting values there did not change the result at $n = 4000$. A known issue reported for oneMKL 2024.0, wrong
results from the parallel matrix multiply on submatrices with offsets, concerns calls of the kind pdsyevd's
back-transformation makes. We did not establish which, if any, of these produces the orthonormality defect.

The 1e-3 incident set the order of the next tag: ELPA, the larger prior shift and the redesigned Newton loop went into
tag K together (chapter 10), and every run is redone on it. Rerun on tag K, the $\gamma = 10^{-3}$ run converged in 89 Newton
iterations and 26.3 hours, with no indefinite-preconditioner flag (chapter 10).

In the same week a long-standing memory-accounting abort at program exit was fixed; it came from leaks in the driver.

## What we kept

- The fixed doubling sketch ladder, $4000 \to 48{,}000$, in every build.
- The CHOLMOD prior factor shared per socket.
- The old preconditioner freed before a rebuild; a failed build stops the program; the memory line; the trim after
  each build.
- Failed line-search trials cost $+\infty$ and are backtracked; non-finite friction is rejected before a solve.
- ELPA's two-stage eigensolver on a near-square process grid for the GLR's projected matrix.
- The basis and orthogonality diagnostics, off by default, for any future suspicion: a kept-basis defect above
  $10^{-10}$ is a bug.

## What we dropped, and why

- **The warm-started sketch width** (and the one-shot build at the ceiling it produced): out of memory at
  $3.16\times10^{-3}$; the fixed ladder costs about the same F time to the same width.
- **48 nodes for the small $\gamma$**: it would have broken the scaling comparisons.
- **Aborting on a non-finite state solve**: it killed runs on trials the line search would have rejected.
- **ScaLAPACK pdsyevd (oneMKL 2024.0) on a $1\times P$ grid**: non-orthonormal eigenvectors from $n = 32{,}000$ on
  1,152 ranks, which made the preconditioner indefinite. Changing the oneMKL version did not help.
- **Fix 1, the deflated extension**: its diagnosis was refuted at scale; it remains an option, off by default.
- **The two-projection filter**, positive for any basis: not adopted. With an orthonormal basis it differs from the
  production formula only by rounding. It is not implemented in the library; the stability note records it as the guard
  to add if a basis defect ever returns.

## Sources

- The GLR memory redesign plan, its implementation reviews and status (2026-10-12..13), including the tag J section.
- The campaign's day-by-day record, 2026-10-11..19 (the tag H sweep and the out-of-memory death, tags I and J, the
  sweep read-out of 2026-10-14, the indefinite-preconditioner probes and their criteria).
- The row-fit validation read-out (the tag I ladder smoke, 2026-10-12).
- The fresh investigation of the indefinite preconditioner (2026-10-15..16) and the stability analysis of the GLR
  inverse (2026-10-15).
- The systematic review of the indefinite preconditioner (2026-10-16..19): the CG flag model, the Gram-defect
  thresholds, the laptop and sanitizer results, the probe read-outs, the ELPA evaluation and its laptop validation.
- The ELPA adoption record (2026-10-19); `tools/pdsyevd_orth/README.md`.
- The tag K sweep read-out (2026-10-21), for the first production failed-trial rejections.
- `docs/pencil/glr.tex` (the fixed ladder and the ELPA eigensolve as implemented).

## References

- A. Marek, V. Blum, R. Johanni, V. Havu, B. Lang, T. Auckenthaler, A. Heinecke, H.-J. Bungartz, H. Lederer, The ELPA
  library: scalable parallel eigenvalue solutions for electronic structure theory and computational science,
  *J. Phys.: Condens. Matter* 26 (2014) 213201.

<!-- nav -->
[← 8. The paper's configuration and the row fit on albmap_40](08-paper-configuration-and-row-fit.md) · [Contents](README.md) · [10. The tag K Newton loop →](10-tag-k-newton-loop.md)
<!-- /nav -->
