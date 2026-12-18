# 10. The tag K Newton loop (2026-10-14..21)

<!-- nav -->
[← 9. Robustness at scale: memory, failed trials, the indefinite preconditioner](09-robustness-at-scale.md) · [Contents](README.md) · [Tried and abandoned →](tried-and-abandoned.md)
<!-- /nav -->

By mid-October the preconditioner itself was in good shape (chapters 8 and 9), but the loop around it was not. In the tag J
sweep the gamma $10^{-2}$ run spent 65% of its wall time building preconditioners, and the gamma $10^{-3}$ run 84%. The
rebuild trigger, the negative-curvature handling and parts of the line search were patches that had accumulated over two
months. The question of this period was: what should the outer Newton-CG loop look like if it is written from the
textbook, with the preconditioner's cost as a measured quantity rather than a tuned threshold? The answer became the binary
of record, tag `paper-det-K`, together with a change to the prior's mass shift.

Notation: $m$ is the log-friction parameter on the basal surface, $g$ the gradient, $H$ the Newton operator (Gauss-Newton
(GN) or full Hessian, plus the regularization), $P$ the LGPSF-GLR preconditioner, $M_L$ the lumped basal mass matrix, and
$\mathrm{rel}_g=\|g\|_{M_L^{-1}}/\|g_0\|_{M_L^{-1}}$ the relative gradient. The forcing is $\eta=\min(0.5,\mathrm{rel}_g^{1/2})$
throughout (chapter 6).

## The baseline: tag J's rebuild and switch rules (2026-10-14..17)

Two working notes first wrote down what the production loop actually did. In tag J:

- The run starts in the GN stage with a build at iteration 0, and switches once, for good, to the full Hessian when
  $\mathrm{rel}_g<10^{-1}$. The switch forces a rebuild; the preconditioner is still built from the GN Hessian.
- CG (PETSc's, unpreconditioned 2-norm stopping test) measures its rate in iterations per decade of residual reduction.
  The first solve after a build is never stopped and its rate is recorded as the reference $\rho_0$. Any later solve is stopped
  once, after at least 8 iterations, its rate exceeds $\max(10, 2\rho_0)$; the truncated iterate is the step and the
  preconditioner is rebuilt at the next iteration.
- A divergence other than negative curvature of $H$ (an indefinite preconditioner, the 300-iteration cap, a NaN) also
  requests a rebuild. Negative curvature does not.
- On any divergence the step is the iterate with the smallest residual, if one beat the initial residual; otherwise it is
  zero, which triggers one GN solve with the same preconditioner (the GN fallback). A step that is not a descent direction
  has its sign flipped.
- Armijo backtracking started at $\alpha=0.5$ in the first three iterations, allowed 20 halvings, and an exhausted search
  ended the run much like convergence.

Reading the tag J sweep against this description showed what the trigger really measured. A CG iteration cost about 43 s at
every gamma; a build cost 22 to 190 CG iterations. While $\eta=0.5$ a solve needs only 0.3 decades, so any solve still
running at iteration 8 had a rate above $8/0.3\approx27>10$: the operative rule was "a GN-stage solve that needs more than
8 iterations triggers a rebuild". The reference rate was CG start-up rather than a rate (fresh solves took 1-3 iterations),
so the factor 2 almost never mattered. The gamma $10^{-2}$ run used 204 CG iterations in all, about three builds' worth,
and rebuilt 7 times. Looser constants would not have changed this much, so the trigger was replaced rather than retuned.

## The prior's mass shift (2026-10-16)

The regularization is $R(m)=\frac{\gamma}{2}\,m^\top K m$ with $K=K_\Gamma+\delta M_\Gamma$, where $K_\Gamma$ is the surface
Laplacian stiffness and $\delta$ (km$^{-2}$) makes $K$ positive definite. With $\delta=10^{-8}$, chosen ad hoc, the constant
mode had $\mathbf 1^\top K\mathbf 1=\delta\,\mathbf 1^\top M_L\mathbf 1$ and was the preconditioner's top eigenvector, with
$\lambda_{\max}\propto1/\delta$. That made $\delta$ an amplifier in the gamma $10^{-3}$ indefinite-preconditioner
investigation (chapter 9), though not the source of the defect.

On the albmap_40 basal mesh (one connected component) the smallest nonzero eigenvalue of $K_\Gamma v=\mu M_L v$ is
$\mu_2=4.18\times10^{-7}$ km$^{-2}$, a wavelength of about 9,700 km. At $\delta=10^{-8}$ the mean of $m$ was regularized
$\mu_2/\delta\approx42$ times more weakly than this smoothest non-constant variation. We set $\delta=2\times10^{-7}$
km$^{-2}\approx\mu_2/2$, so that the mean is regularized about as strongly as that mode (correlation length
$\delta^{-1/2}\approx2{,}200$ km). On the ninth mesh at gamma $10^{-3}$ this divided $\lambda_{\max}$ by 19.9
($5.88\times10^8\to2.95\times10^7$) and left the rest of the spectrum, the kept rank and the cost essentially unchanged; at
gamma $10^{-2}$ the MAP cost moved by $1.3\times10^{-5}$ relative. It is nonetheless a new problem, so every run was redone on
the new tag.

## The redesign (2026-10-17..19)

### The CG of our own

The target was the textbook truncated Newton-CG (Nocedal and Wright, Algorithm 7.1). We replaced PETSc's CG with about a
hundred lines of our own:

- **Stopping test** $\|r_j\|_{M_L^{-1}}\le\eta\,\|b\|_{M_L^{-1}}$, with $b=-g$, in the same dual norm as the gradient
  (see the norm study below).
- **Negative curvature**: $p_j^\top Hp_j\le0$ is tested at every iteration, the first included, using the CG matvec itself
  (no extra Hessian applies). The returned step is $x_j$, the last iterate built with positive curvature. In exact
  arithmetic each CG step lowers the quadratic model, and every iterate $x_j$, $j\ge1$, is a descent direction (from the model value
  $q(x_j)<0$, with $q(x)=g^\top x+\frac12 x^\top Hx$, and $x_j^\top Hx_j>0$), whether or not the residual has decreased. So there is no iterate selection by residual,
  no zero-step sentinel and no sign flip.
- **The GN fallback** happens only when that iterate is zero, i.e. on negative curvature at the first CG iteration, in the
  full-Newton stage.
- **The preconditioner** not positive on the residual ($r^\top Pr\le0$) returns the iterate and requests a rebuild.
- **One monitor line per CG iteration** (residual in both norms, Lanczos eigenvalue estimates, $p^\top Hp$, step length).

PETSc's own test had been a sign change in curvature, which misses negative curvature at the first iteration; the
best-residual return and the zero step had grown up to cover that.

### The sawtooth study (2026-10-18)

Across meshes and gammas, $\|g\|$ went up and down for roughly ten iterations near the GN-to-full transition before the fast
asymptotic phase. Was the best-residual return the cause? The study answered no:

- The sawtooth predates the rule: it is in the August Pine Island runs with FGMRES, a month before the best-residual
  return was added (2026-09-09), and in GN-only and saddle-free Newton runs, where the rule never acts.
- Over 44 production logs, $\|g\|$ rose after 30% of normal GN-stage steps, 51% of truncated GN steps, 6% of normal
  full-Newton steps, 19% of best-residual steps, 41% of truncated full-Newton steps and 78% of GN-fallback steps. The rises
  follow GN fallbacks and budget-truncated solves far more than best-residual steps.
- A toy Newton-CG with the production schedule (176 cases: chained Rosenbrock and a 1D exponential-coefficient diffusion
  inverse problem, four CG exit variants) showed no systematic difference between the best-residual and last-iterate rules:
  median $+1$ Newton iteration for the last iterate where negative curvature occurred, individual runs moving by up to about
  50% in either direction, and the same number of rises. The last-iterate rule took 47 GN fallbacks against 171.

The study's reading: the rest of the sawtooth is the generic pre-asymptotic behaviour of line-search Newton in a curved,
indefinite landscape (Armijo guarantees a decrease of the cost, not of $\|g\|$), concentrated at the switch because the first
full-Newton steps meet the GN-built preconditioner where it fits the Hessian worst. The last-iterate return was adopted as a
clean-up, not as a cure. The levers for the sawtooth, if it matters, are in the globalization (a trust region or a
negative-curvature direction).

![Gradient histories: (a) a tag J continental run with best-residual, GN-fallback and truncated steps marked; (b) an August Pine Island run with no best-residual rule, already sawtoothed; (c, d) the toy, where the two rules differ in both directions or not at all.](figures/ch10_sawtooth_study.png)

### The norm study (2026-10-19)

Since 2013 the CG had stopped on the Euclidean residual, while the gradient, the forcing, the stage switch and the fit's QC
used $M_L^{-1}$. On the ninth mesh at $\delta=2\times10^{-7}$, the residual history of every solve was rebuilt from dumped
Hessian applications. The two tests stopped at the same iteration in 23 of 29 converged solves and differed by at most one
iteration in the GN stage. The systematic difference was in the deep full-Newton solves at gamma $10^{-3}$, where the
Euclidean test stopped with the $M_L^{-1}$ residual still 1.3-1.8 times $\eta$ (the residual left in finely meshed regions,
which the Euclidean norm underweights), about 1-3 CG iterations short. We adopted the $M_L^{-1}$ norm for consistency with
the gradient norm and mesh invariance, at that small cost; every rate in decades and the line search's step-length floor
are now mass-weighted too.

### The line search (G1-G5)

Long last iterates made the line search matter more. Its gaps were closed as follows:

- **G1.** A trial rejected for non-finite friction (no state solve is spent on it) no longer counts toward the limit, and the
  limit rises from 20 to 30 halvings (a factor of about $10^{-9}$).
- **G2.** A state solve that stops at its iteration cap unconverged rejects the trial. In earlier sweeps at gamma
  $\le3.16\times10^{-3}$, 15 capped solves had been accepted with residual reductions of only $10^{-2}$-$10^{-6}$ against the
  target $10^{-10}$. Making the state solver itself fail on a bad inner linear step was examined and not adopted: about 20
  recorded state solves recovered from such a step.
- **G3.** A non-finite gradient at an accepted trial rejects it, and backtracking continues.
- **G4.** An exhausted search is an explicit failure: a FAILED status and exit code 3, at the last accepted iterate.
- **G5.** The first trial is $\alpha=1$ at every iteration.

### The economic (ski-rental) rebuild rule

A rebuild is worth it when the CG work lost to a stale preconditioner has cost as much as a build. After each build:

- $C_b$ is the build's wall time (the maximum over ranks), and the excess counter $E=0$.
- The first solve on the new preconditioner is the reference: $\rho_0=n/d$, its CG iterations $n$ per decade $d$ of
  $\|r\|_{M_L^{-1}}$. If it ended abnormally, $\rho_0=0$, which counts every later iteration as excess and errs on the side
  of rebuilding.
- Each later solve adds $\max(0,\,n-\rho_0 d)$ to $E$. Solves that end on the Hessian's negative curvature (the landscape, not
  the preconditioner) and the GN fallback add nothing.
- With $c$ the solve's wall per CG iteration (maximum over ranks), a rebuild is done at the next iteration once
  $E\,c\ge C_b$. If the threshold is crossed inside a solve, CG stops there and its iterate is the step: the iterations are
  sunk, and the iterate is a descent direction.
- The GN-to-full switch builds nothing. A mismatch between the GN-built preconditioner and the full Hessian simply shows up as
  excess.

This is the break-even strategy of the ski-rental problem, which is 2-competitive: under the model that staleness only
grows, the total cost is within twice that of the best rebuild schedule in hindsight (Karlin et al., 1988; Karp, 1992).
The rule has no tuned constant. It follows any change in what a build costs (eigensolver, sketch schedule, probe count, a
different problem) without retuning. The tag J trigger, its 8-iteration minimum, its factor 2 and the drift trigger left the
production configuration.

The price is determinism: wall times vary, so a repeat run can rebuild at a different iteration. We accepted that; the MAP,
not the path, is what runs are compared on. For the gate, which needs a reproducible schedule, the rule can run on a
deterministic clock (`--rebuild-clock 1`): a CG iteration costs 1 and a build a fixed 60.

## Validation (2026-10-19..21)

The laptop gates ran on the ninth mesh with $n=4$ MPI ranks, the production flags and $\delta=2\times10^{-7}$. The references
were the pre-redesign binary (with ELPA) at the new $\delta$, so each gate judged one change on the same problem. A replay of
the tag J logs under the new rule was also written; as expected, its decisions part from the logged run within one or two
iterations, so it bounds nothing beyond that point.

| gate | what it tested | result |
|---|---|---|
| K1 (own CG) | Euclidean stop vs PETSc's CG; negative curvature forced (full Hessian from iteration 1, gamma $10^{-3}$); the $M_L^{-1}$ stop at gamma $10^{-2}$ and $10^{-3}$ | Euclidean mode identical to PETSc (every solve and cost to printed digits); forced case: same MAP, 16 last-iterate returns and one GN fallback, at most 7 halvings; $M_L^{-1}$ stop: same MAPs, 16 vs 15 and 19 vs 17 Newton iterations |
| K2 (line search) | unprovoked run; first trial $\alpha_0=10^3$; state solves capped at 4 and at 1 iteration; a NaN gradient injected | same MAP; the provoked runs backtracked and continued (19 free friction rejections, 84 capped trials rejected); state cap 1: FAILED with exit code 3 after 30 counted halvings; the NaN gradient rejected once |
| K3 (rebuild rule) | the economic rule at gamma $10^{-2}$ and $10^{-3}$; the old trigger behind a switch | same MAPs; 3 and 4 builds; every decision recomputed from the log and consistent; the old trigger reproduced K2's run |
| K4 (references) | the old Pine Island golden run and the short CHOLMOD run, for the TACC gate | golden final line equal to tag J's to every printed digit; CHOLMOD run at $\delta=2\times10^{-7}$ |
| K5 (new gate) | the production configuration end to end on the deterministic clock, twice | both CONVERGED in 18 Newton iterations at the same MAP, builds at iterations 0 and 9 in both |

Two details are worth keeping. In K2's provoked run, halving from $10^3$ lands at $\alpha=1.95$, which Armijo accepted at
79 of 93 iterations, so that run converged linearly (an artifact of the provocation). On the laptop a build is worth only
6-24 CG iterations, so the rule rebuilt about as often as the old trigger. At the gamma $10^{-3}$
switch the first full-Newton solve ran 19 iterations against the GN reference of 3.7 per decade, crossed $C_b$ inside the
solve, and the rule rebuilt one iteration later, as designed. Whether the rule saves builds where builds are expensive was a
question only the cluster could answer.

**The modernized gate.** The old cluster gate (a Pine Island golden run plus a three-iteration continental check) was
replaced by one run of the production configuration end to end on the ninth mesh (gamma $10^{-2}$, $\mathrm{rel}_g=10^{-5}$),
on the deterministic clock. On Stampede3 it reached the laptop's MAP ($5.175690\times10^1$) with the same builds (iterations
0 and 9) in 15 Newton iterations against 18. With $n=4$ the runs are not bitwise reproducible, and the paths parted by
round-off from iteration 10. So the gate judges the Newton count only against a reference from the same machine.

**The first production run** (albmap_40, gamma $10^{-2}$, 24 nodes, 2026-10-21), against tag J's run at the same gamma:

| | tag J | tag K |
|---|---|---|
| status | converged | converged |
| Newton iterations | 31 | 35 |
| CG iterations | 204 | 275 |
| builds | 8 | 4 (iterations 0, 5, 16, 29) |
| build wall | 19,946 s = 65% | 7,394 s = 36% |
| total wall | 30,816 s (8.6 h) | 20,675 s (5.7 h) |

The trade is the rule's: 35% more CG iterations for half the builds and a third less wall time. The MAPs are not comparable
(different $\delta$). Every rebuild decision was consistent with the logged numbers (28 counted solves, 4 in-solve stops).
Two paths were seen in production for the first time. The build at iteration 29, the first in the full stage, had its
reference solve end on negative curvature, so $\rho_0=0$: the next three solves counted in full and crossed $C_b$ at
iteration 34, and the run converged at 35 before that rebuild was carried out. And state solves failed at the $\alpha=1$
trials of iterations 23 and 29 (and once at 0.5); the trials were rejected and the search halved on, where tag I had died on
such trials. Four solves ended on negative curvature, none at the first CG iteration, so there was no GN fallback.

Gamma $10^{-3}$, the run tag J lost to the indefinite preconditioner (chapter 9), converged on tag K (2026-10-24) in 89
Newton iterations and 94,701 s (26.3 h), to $\mathrm{rel}_g = 6.9\times10^{-8}$, with no indefinite-preconditioner flag.
It switched to the full Hessian at iteration 30 ($\mathrm{rel}_g = 0.072$). Over iterations 30-70, 37 solves ended on the
Hessian's negative curvature and the line search took mostly short steps (of 230 trial steps in the run, 89 were at
$\alpha = 1$), while $\mathrm{rel}_g$ fell to $2.5\times10^{-3}$; the remaining 19 iterations converged. The seven builds,
all at the 48,000 sketch ceiling, took 31% of the wall; every rebuild decision is consistent with the rule. Two
full-stage reference solves ended on negative curvature ($\rho_0 = 0$, rebuilding early as designed), no solve met
negative curvature at its first iteration, and failed state solves at trials in six iterations were rejected by the
line search.

Preparing the comparison runs, we found that REG's preconditioner, the inverse of the regularization operator, was applied
by GMRES with algebraic multigrid to $10^{-12}$ (about 50 iterations per apply), while the LGPSF preconditioner and the
spectral REG runs used the exact CHOLMOD factor of the same operator. The difference in cost was small (on the ninth mesh a
REG CG iteration became 2% cheaper), but a comparison should not depend on it: since tag L (2026-10-26) every
regularization solve uses the CHOLMOD factor. The LGPSF path never calls this solve, so tag L reproduces tag K's runs.

## What we kept

- Our own preconditioned CG: stop in the $M_L^{-1}$ norm; on $p^\top Hp\le0$ return the last positive-curvature iterate;
  the GN fallback only at the first CG iteration; one monitor line per iteration.
- Every norm that decides something is mass-weighted.
- The line search: $\alpha_0=1$, 30 counted halvings, free rejections for non-finite friction, capped state solves and
  non-finite gradients reject the trial, an exhausted search is a FAILED exit.
- The economic rebuild rule on measured wall time; the deterministic clock for gates only.
- $\delta=2\times10^{-7}$ km$^{-2}$.
- GN until $\mathrm{rel}_g<10^{-1}$, then the full Hessian, with the GN-built preconditioner (chapter 6), but no rebuild at
  the switch.

## What we dropped, and why

- **The CG budget trigger** (more than $\max(10,2\rho_0)$ iterations per decade after 8 iterations): in practice an iteration
  count that rebuilt whenever a shallow solve needed more than 8 iterations.
- **The rebuild at the GN-to-full switch**: a GN-built preconditioner cannot remove the GN/full mismatch, and the economic
  rule accounts for it anyway.
- **Best-residual return, zero-step sentinel, sign flip**: ad hoc patches for PETSc's sign-change test; not the cause of the
  sawtooth, but unnecessary with a first-iteration curvature test.
- **The Euclidean CG stopping norm**: mesh-dependent and inconsistent with the gradient norm.
- **$\alpha_0=0.5$ early, 20 halvings counting free rejections, the silent zero-step exit**: tuned remnants, and an
  ending that could be mistaken for convergence.
- **$\delta=10^{-8}$**: left the mean 42 times less regularized than the smoothest mode and set $\lambda_{\max}$.
- **A state-solver change that fails a solve on a bad inner linear step**: not adopted; risk of false failures, and G2
  handles the consequence.

The loop as implemented is described in `docs/model/newton_cg.tex`; the regularization, including $\delta$, in
`docs/model/continental_model.tex`.

## References

- A. R. Karlin, M. S. Manasse, L. Rudolph, D. D. Sleator, Competitive snoopy caching, *Algorithmica* 3 (1988) 79-119.
- R. M. Karp, On-line algorithms versus off-line algorithms: how much is it worth to know the future?, in *Proceedings
  of the IFIP 12th World Computer Congress*, vol. 1, 1992, 416-429.
- J. Nocedal, S. J. Wright, *Numerical Optimization*, 2nd ed., Springer, 2006.

## Sources

- The working note on when the inversion code rebuilds the preconditioner (2026-10-14) and the description of the tag J
  rebuild control flow (2026-10-17).
- The record of the indefinite-preconditioner investigation, its section on the prior's mass shift (2026-10-16); the
  campaign plan's decision D5a.
- The Newton-loop redesign plan, with its decisions D1-D7, G1-G5 and K-D1-K-D7 (2026-10-18/19).
- The sawtooth study (2026-10-18) and the stopping-norm study (2026-10-19).
- The laptop gate records K1-K3 (2026-10-19/20) and the K4/K5 reference runs (2026-10-20).
- The tag K campaign record and the read-out of the gamma $10^{-2}$ run (2026-10-20/21); the gate's verdict script.
- Public: `docs/model/newton_cg.tex`, `docs/model/continental_model.tex`.

<!-- nav -->
[← 9. Robustness at scale: memory, failed trials, the indefinite preconditioner](09-robustness-at-scale.md) · [Contents](README.md) · [Tried and abandoned →](tried-and-abandoned.md)
<!-- /nav -->
