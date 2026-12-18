# 6. The Newton strategy, from three controllers to GN-then-full (slices 43-65, 2026-08-05..12; the continent, 2026-09-02..20)

<!-- nav -->
[← 5. Into the inversion code: GLR-Woodbury and symmetrization](05-glr-woodbury-and-symmetrization.md) · [Contents](README.md) · [7. Scaling to the continent →](07-scaling-to-the-continent.md)
<!-- /nav -->

By slice 42 the preconditioner, called the *pencil* below, ran inside the inversion code (ymir), built from random
probes of the Hessian at the current friction state $\beta$ (chapter 5). The question was how to drive Newton's method
around it: when to rebuild it, whether to use the Gauss-Newton (GN) or the full Hessian, and how accurately to solve.
August's runs on Pine Island Glacier (PIG) produced a three-controller strategy. September, on the continent, reduced it
to its core: GN until the relative gradient falls below $10^{-1}$, then the full Hessian, with the pencil always built
from the GN Hessian. Saddle-free Newton was tried and dropped.

Notation: $\mathrm{rel}_g=\|g\|/\|g_0\|$ is the gradient relative to the cold start; the *forcing* $\eta$ is the inner
tolerance, $\|Hp+g\|\le\eta\|g\|$; QC is the held-out relative error $\|Bz-H_dz\|/\|H_dz\|$ of the fitted misfit
operator $B$; on PIG the regularization weight is $\alpha=0.01$. Cost is counted in *linearized Stokes solves* (probes,
CG matvecs, gradients and line-search evaluations), not in Newton iterations, whose price differs too much between
schedules.

## First Newton runs (slices 43-46, 2026-08-05..07)

Slice 43, the smoke test, converged from a cold start by the gradient test ($\mathrm{rel}_g<10^{-6}$) in 19 iterations
with a 20-probe pencil rebuilt every iteration, its low-rank cache truncated at 200 modes, and
$\eta=\min(10^{-2},\mathrm{rel}_g)$. Its endgame solves took 88-151 CG iterations. Offline (slice 44), exact truncations of
a 200-probe reference pencil improved smoothly with rank up to a shoulder at 1000-2000, while the 20-probe surrogate
saturated near rank 1400: it had the right eigenvalues and the wrong eigenvectors. With cache 2000 (slice 45) endgame
solves fell to 44-70 CG. Slice 46 added Levenberg-Marquardt (LM) damping by the regularization operator; the damped early
iterations were easy for the pencil, and total applies fell to about 777 from 1295 (slice 45) and 1497 (slice 43).

## The full Hessian from a cold start (slice 47)

The same run with the full Hessian hit its 30-iteration cap at $\mathrm{rel}_g=0.24$, still descending, where GN+LM had
converged by iteration 17. The fits were fine (QC 0.007-0.29) and there were no negative-curvature fallbacks; the
quadratic model was the problem. The LM gain ratio swung between 0.06 and 16, and 12 of 30 iterations backtracked. Far
from the basin the full-Hessian model cannot be trusted.

## The basin factorizes (slice 48, 2026-08-08)

The plan became three phases: regularization preconditioning, then a GN pencil, then in the basin inexact Newton-CG with
the full Hessian and a more accurate pencil. Slice 48 tested the last phase from a stored state near the MAP (cost 9.85
against 7.7557), with the cold-start $\|g_0\|$ supplied so the forcing behaves as in the tail of a full solve:

| arm | Newton Hessian | preconditioner | its | CG | outcome |
|---|---|---|---|---|---|
| 48a | full | full-H pencil, 50 probes | 8 | 142 | clean exit, $6.3\times10^{-7}$ |
| 48b | full | regularization | 8 (+2 stalled) | 234 | stalls at $1.70\times10^{-6}$ |
| 48c | full | GN pencil, 50 probes | 8 | 106 | clean exit, $5.7\times10^{-7}$ |
| 48d | GN | regularization | 17 | 736 | stalls at $1.50\times10^{-6}$ |
| 48e | GN | GN pencil, 50 probes | 14 | 368 | stalls at $1.72\times10^{-6}$ |

The full Hessian gives the contraction rate; the pencil halves to quarters the CG work and makes deep solves reliable;
both are needed below $10^{-6}$. The pencil's flavour did not matter at a basin state (QC 0.059 for both), which
returned in September as a decision.

## Putting the pieces together (slices 49-55, 2026-08-09)

Slice 49 ran the three phases with hand-chosen switches (one GN pencil at iteration 5, the full Hessian with one pencil at
10) and converged in 15 iterations, 217 CG and 80 probes, ahead of every earlier cold arm on all three counts. Slices
50-52 took apart the fast early descent of slices 43/45. Under Eisenstat-Walker (EW) forcing, which follows the ratio of
successive gradient norms, the non-monotone early gradient kept $\eta$ at its 0.5 cap and the pencil was barely used;
a cap of $10^{-2}$ recovered the descent with the same frozen pencil. Slice 53 made the switches automatic and converged
in 14 iterations, 251 CG and 80 probes. Slice 54 found frozen-pencil staleness larger than in-run counts suggested (QC
0.36 at the build, 0.66 four iterations later; a fresh refit was 2.7x better), and recycling CG's own matvec pairs into
the stale pencil neutral to harmful. Slice 55 showed that $\eta=\mathrm{rel}_g^2$ without a floor dives below the matvec
noise and stalls.

## The three-controller strategy (adopted 2026-08-09; slices 56-58)

Three independent, dimensionless controllers replaced the phases:

1. **Forcing**: $\eta$ clamped between a floor of $10^{-6}$ and a cap of 0.5 (regularization preconditioning),
   $10^{-2}$ (with a pencil) or $10^{-4}$ (basin).
2. **Freshness**: refit when the mass-weighted drift $\|\beta-\beta_{\rm build}\|_M/\|\beta_{\rm build}\|_M$ exceeds $D$.
3. **Hessian**: switch GN to full after a full step ($\alpha=1$) whose relative size is below $s=0.03$, or when
   $\mathrm{rel}_g<0.1$.

The probe count climbed a ladder (10, then +5) until QC met a target, restarting at every refit, since the count a state
needs is not monotone along the trajectory. Slice 57 ($D=0.5$, exit $\mathrm{rel}_g<10^{-5}$, the standing exit from then
on) converged in 13 iterations, 332 CG and 70 probes; slice 58 moved it unchanged to the 2457-element mesh with the same
trigger iterations.

## Matched accuracy and the forcing rule (slices 59-63)

Slice 59 was the baseline: conventional inexact Newton-CG with regularization preconditioning and EW forcing (exponent
1.618, cap 0.5) on the 2457 mesh. It ended at its 50-iteration cap at $\mathrm{rel}_g=3.4\times10^{-2}$ after 1042 solves.
We compare at the accuracy the baseline reached, not at our exit: the *matched-accuracy cost* is the number of solves an
arm needs to first reach the baseline's final cost (a gap of $1.18\times10^{-2}$ above the MAP). The strategy needed 293
against 1042, a factor of **3.6** (2.8 on the gradient), then went about three orders deeper. A caveat found on
2026-09-03: L-BFGS updating of the prior preconditioner was on by default, so the baseline was L-BFGS-aided (chapter 7).

EW forcing with exponent 2 inside the strategy (slice 60) failed to converge in 25 iterations: $\eta$ whipsawed between
0.5 and 0.02 with the bouncing gradient. Ratio-based rules inherit the gradient's non-monotonicity; rules anchored on
$\mathrm{rel}_g$ cannot whipsaw. With $\eta=\min(\text{cap},\mathrm{rel}_g)$ (slice 61) the steps matched the
$\mathrm{rel}_g^2$ arm at 10% less cost. One cap $c=10^{-2}$ for both pencil stages (slice 62) was the cheapest converging
arm (767 solves); $c=10^{-1}$ (slice 63) the most expensive (1045), and its short steps fired the step-size switch at
$\mathrm{rel}_g\approx1$.

![Slices 58-62 on the 2457 mesh: rel_g-anchored forcing with one cap of 1e-2 (red) is cheapest to the exit; the ratio-based rule whipsaws; the conventional baseline grinds.](figures/ch06_forcing_5way.png)

**A warning for old run commands.** The early forcing options were named by the exponent in the formula and collided:
`--forcing-linear` was $\eta=\mathrm{rel}_g$, the quadratic rule of Nocedal and Wright, and `--forcing-quad` was
$\mathrm{rel}_g^2$, superquadratic. Since 2026-08-10 one option, `--forcing`, takes modes named by convergence order, with
the old names as aliases. A command line from before then does not mean what it appears to say.

## The GN-to-full switch (2026-08-11; slices 64-65)

The full-Hessian tail showed gradient bounces while the cost fell monotonically, independent of the forcing; flip counts
proved uninformative, since GN pencils flipped as many eigenvalues. A literature survey found fixed iteration counts
(hIPPYlib), rate-based rules (Fletcher and Xu), model agreement (NL2SOL), and, most often in PDE-constrained inversion,
no switch: Isaac et al. (2015) used the full Hessian throughout, Petra et al. (2012) GN throughout. In all six of our
runs the step test was true when the switch fired, so the $\mathrm{rel}_g$ branch was dropped and the full-Hessian stage
kept.

Slice 64 ran GN only. It cost **twice as much** at the production tolerance (1546 solves to $10^{-5}$ against 767), and
the "GN floor" near $1.5\times10^{-6}$ of slice 48 was a rate collapse: it ground on to $4.6\times10^{-7}$. It also showed
why drift cannot detect tail staleness: after a build, drift converges to a constant fixed at build time (0.10 here,
against $D=0.5$) while the condition estimate climbed tenfold. The state stops moving while the demand tightens, so
refit signals must come from solver performance. Slice 65, a first-build trigger on the regularization-preconditioned
condition estimate, was implemented but never run; the change to CG (chapter 7) voided its units.

![Slice 64 (orange, GN only): descent continues past 1e-6 at a collapsing rate, at twice the cost of GN-then-full at the 1e-5 exit.](figures/ch06_gn_only_7way.png)

## The continent (2026-09-02..14)

On the continent (192 ranks, real data, the setup of Isaac et al. 2015) the schedule questions were asked again. The
forcing became $\eta=\min(0.5,\mathrm{rel}_g^{1/2})$, for simplicity: August's $\min(10^{-2},\mathrm{rel}_g)$ was just as
justifiable, but the square-root rule is the common textbook choice (Nocedal and Wright) and the one general-purpose
libraries such as SciPy implement.

**Rebuilds.** In the first real-data run a GN pencil went stale within one step: solves of 4, 43, 61 and 207 CG while
drift stayed below 0.45. On 2026-09-06 a *CG budget* became the trigger. CG needs about $1.15\sqrt\kappa$ iterations per
decade of residual reduction, so iterations per decade measures how well the pencil fits the current Hessian whatever
the tolerance (about 2 fresh, 25-30 stale, hundreds with regularization preconditioning). A solve over budget (10, or
twice a fresh pencil's own rate) is stopped, its iterate used, and the pencil refit next iteration. Tag K replaced this
with an economic rule (chapter 10).

**The switch.** A run that switched at iteration 15 ($\mathrm{rel}_g=0.37$) converged in 9.6 h and 1403 solves. Its
first full step raised $\mathrm{rel}_g$ to 1.26. A GN-only continuation from the same iterate stalled near
$2\times10^{-3}$ in a period-2 cycle, at 1.68x the solves; regularization preconditioning ended at $\mathrm{rel}_g=1.17$
after 46.9 h. We adopted the switch at $\mathrm{rel}_g<10^{-1}$ (2026-09-14): independent of the iteration index, past the
excursion, and well above where GN stops paying.

The switch point is the most ad hoc choice in the production method. Switching early risks more short Newton iterations
spent crossing the region where the Hessian is indefinite; switching late risks extra CG solves in the basin. The run
summary of the same day recommended about $5\times10^{-3}$, the point where GN has nothing left to give, a different
question from where full Newton becomes safe; the schedule note of the same day judged anything from 0.37 to 0.04
workable. We chose to switch early as a judgment call, without strong evidence either way. It is a candidate to revisit.

![The continent in cumulative solves: GN-then-full (blue), a GN-only continuation (olive) that stalls near 2e-3, and regularization preconditioning (brown).](figures/ch06_continent_headtohead.png)

**Which pencil, and when.** Full-Hessian pencils fell back to the a-priori baseline on 36-40% of rows against 13-16% for
GN at matched iterates, so the GN pencil serves both stages, consistent with slice 48. It is built from the first
iteration; the regularization-preconditioned iteration had been the run's worst. A negative-curvature CG exit no longer
requests a rebuild: it describes the Hessian, not the pencil. One run's band of such exits cleared itself at 12% of its
solves.

## Saddle-free Newton (2026-09-14..20)

Saddle-free Newton (SFN; Dauphin et al., 2014) steps with $-|H|^{-1}g$, eigenvalues replaced by their absolute values. The
GLR stage already does this to the preconditioner; here it was applied to the Hessian within the Krylov subspace. With the
pencil $M$ SPD, $M^{-1}H$ is self-adjoint in the $M$ inner product, so Lanczos there gives an $M$-orthonormal basis $V_k$,
a symmetric tridiagonal $T_k$, and the step $V_k|T_k|^{-1}V_k^T(-g)$. Lanczos does not break down on indefinite $H$, and
once every Ritz value is positive the step is the Newton step. The stopping test uses the residual of $|H|x=-g$, exact
from the Lanczos relation and in CG's norm.

Three matched continental runs (2026-09-15), GN pencil throughout:

| arm | Newton its | wall | solves | Krylov its | negative-curvature exits |
|---|---|---|---|---|---|
| GN then full Newton, CG | 35 | 12.0 h | 1644 | 262,145 | 9 |
| GN then SFN | 27 | 10.5 h | 1486 | 242,956 (-7.3%) | 0 |
| SFN from the start | 36 | 11.3 h | 1628 | 266,031 (+1.5%) | 0 |

The CG arm's gap was mostly rebuild probes: each zeroed step fell back to a GN solve whose slow rate tripped the CG
budget. SFN from the start was slower early, much of its step being reflected curvature. The first two arms are the same
algorithm before the switch yet had diverged by iteration 1, so 7.3% was a difference between two samples.

![The three runs in Krylov iterations: GN-then-SFN (green) and GN-then-full (red) are close; crosses mark CG stopping on negative curvature.](figures/ch06_sfn_ab_krylov.png)

![The same runs in Hessian applies: the gap is rebuild probes, not solve matvecs.](figures/ch06_sfn_ab.png)

GN then SFN became the default on 2026-09-15, because it removes the special cases of indefiniteness, not for its cost.
On 2026-09-20 repeats measured the spread: SFN 26, 41 and 30 iterations; full Newton 41 and 25 (six repeats later spanned
25-43). Within that spread, the textbook method needs no justification, so SFN left the paper for later work. The paper's
method is GN then full Newton with preconditioned CG; a negative-curvature exit returns the best-residual iterate and a
zeroed step falls back to a GN solve. Chapter 10 describes the October redesign of this loop (tag K).

## What we kept

- GN until $\mathrm{rel}_g<10^{-1}$, then the full Hessian; the pencil built from the GN Hessian, from the first iteration.
- Forcing anchored on $\mathrm{rel}_g$, capped below 0.5, with a floor.
- Comparison at the baseline's own accuracy, in linearized Stokes solves.
- Rebuild signals from solver performance; negative curvature does not request a rebuild.

## What we dropped, and why

- **Full Hessian from a cold start**: untrustworthy model far from the basin (slice 47).
- **GN only**: twice the cost at $10^{-5}$ on PIG (slice 64); stalls near $2\times10^{-3}$ on the continent.
- **Ratio-based (EW) forcing**: whipsaws on the non-monotone gradient (slices 50, 60).
- **$\eta=\mathrm{rel}_g^2$** and **a cap of $10^{-1}$**: over-solving (slices 55, 61) and the costliest converging arm (slice 63).
- **Drift-triggered refits**: blind in the tail by construction (slice 64).
- **Krylov-pair recycling**: neutral or harmful against cheap refits (slice 54).
- **LM damping in the main line**: best cold arm in slice 46, but left out of the adopted design; the line search sufficed.
- **Saddle-free Newton**: within the spread of full Newton; not needed for this paper.

## References

- Y. N. Dauphin, R. Pascanu, C. Gulcehre, K. Cho, S. Ganguli, Y. Bengio, Identifying and attacking the saddle point
  problem in high-dimensional non-convex optimization, *Advances in Neural Information Processing Systems* 27 (2014).
- S. C. Eisenstat, H. F. Walker, Choosing the forcing terms in an inexact Newton method, *SIAM Journal on Scientific
  Computing* 17 (1996) 16-32.
- R. Fletcher, C. Xu, Hybrid methods for nonlinear least squares, *IMA Journal of Numerical Analysis* 7 (1987) 371-389.
- T. Isaac, N. Petra, G. Stadler, O. Ghattas, Scalable and efficient algorithms for the propagation of uncertainty from
  data through inference to prediction for large-scale problems, with application to flow of the Antarctic ice sheet,
  *J. Comput. Phys.* 296 (2015) 348-368.
- J. Nocedal, S. J. Wright, *Numerical Optimization*, 2nd ed., Springer, 2006.
- N. Petra, H. Zhu, G. Stadler, T. J. R. Hughes, O. Ghattas, An inexact Gauss-Newton method for inversion of basal
  sliding and rheology parameters in a nonlinear Stokes ice sheet model, *Journal of Glaciology* 58 (2012) 889-903.

## Sources

- The slice record, slices 43-65, with its sections on the adopted strategy, forcing nomenclature, the switching survey
  and the matched-accuracy comparison, 2026-08-05..12.
- The project history of 2026-08-24 (optimization strategy, dead ends) and the digest of slices 40-65.
- The findings of 2026-09-03 (sections 1-8), the Newton-schedule summaries of 2026-09-05..14, the schedule decisions of
  2026-09-14, the saddle-free Newton note (2026-09-14) and its A/B record (2026-09-15).
- The continental run record, on the CG-budget trigger (2026-09-06).
- The paper's run plan and its history (decisions and repeats of 2026-09-20/21).

<!-- nav -->
[← 5. Into the inversion code: GLR-Woodbury and symmetrization](05-glr-woodbury-and-symmetrization.md) · [Contents](README.md) · [7. Scaling to the continent →](07-scaling-to-the-continent.md)
<!-- /nav -->
