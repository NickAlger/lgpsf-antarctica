# I4: the spectral drivers -- interface proposal (2026-09-21, for Nick's review before code)

What F7 / T4 need (PLAN.md): (1) plain PCG curves on H x = b, 300 iterations, no tolerance,
the unpreconditioned residual; (2) the eigenvalues mu of Htilde^-1 H, ~500 per LGPSF pair and
~6000 (K ~ 8000) for REG, with residual bounds, checkpointed and extendable; (3) kappa from
the extreme Ritz values with their bounds, K = 200 per (Hessian, preconditioner, alpha);
plus an independent stochastic-Lanczos-quadrature (SLQ) count above 1 + eps to validate the
REG run.  H = GN or full at a loaded beta; Htilde = REG or the LGPSF pencil at a fixed probe
count, always built from the GN Hessian.

## Where it lives: one hook, no new program

`ismip_cg_gauss_newton_hessian` (ant_optimize.c) already assembles exactly the object the
drivers need: a KSP whose operator is the Hessian shell (GN or full by `--full-hessian`)
and whose PC is the configured preconditioner (`--pencil-prec 1` = the pencil,
`--pencil-prec 0` = regularization).  `ismip_sfn_solve` consumes that KSP without calling
KSPSolve; the drivers do the same.  Proposal:

    if (params->spectral_mode != SPECTRAL_OFF) {
      ant_spectral_run (ksp, Rhs, params);      /* new file ant_spectral.c */
      params->spectral_done = 1;                /* the outer loop returns after this iteration */
      goto cleanup;
    }

inserted right after the KSP / PC setup, before the CG-vs-SFN branch.  Off (the default) is
one integer compare on the Newton path, so tag B's solver path is identical to tag A's by
construction.  A driver run is then an ordinary `ant_map_solve` invocation with the paper's
flags plus `--optim-maxiter 1 --strategy 0 --pencil-k N` (one build at iteration 0, exactly
N probes, no ladder) and the `--spectral-*` flags below; the forward state and the gradient
at the loaded beta come for free from iteration 0, which is what the physical right-hand
side needs.  Everything about the build (a-priori, cap, coarsening, balance, sketch 8000,
probe seed) is the production flag block, unchanged.

## Driver 1: Lanczos with full reorthogonalization (types 2 and 3, and the REG spectrum)

The recurrence of `ismip_sfn_solve` (Lanczos on M^-1 H in the M inner product: v_j
M-orthonormal, p_j = M v_j, one H apply and one M^-1 apply per step), with three changes:
- **Full reorthogonalization** of ptil against the whole basis each step, in the M inner
  product: ptil -= sum_i (v_i . ptil) p_i, done twice (classical Gram-Schmidt with
  re-orthogonalization) via VecMDot / VecMAXPY, one collective per pass.  Needs BOTH
  bases resident: 2 x K x n doubles = 52 GB at K = 8000, n = 409,545 -- 135 MB per rank at
  384 ranks, fine.
- **Checkpoints** every `--spectral-ckpt` steps (default 100): the new chunk of v's and p's
  as two PETSc binary files (`V_0100.petsc`, `P_0100.petsc`, one VecView per vector,
  ~330 MB per chunk pair), plus `T.txt` (alpha_j, beta_j, all j so far) and `state.txt`
  (k, seed, ranks, the operator and preconditioner flags, the beta's sha256).  A restart
  (`--spectral-restart <dir>`) reloads the chunks, the last two (v, p) pairs and T and
  continues to the new `--spectral-steps`; extending is the same call with a larger K.
  Chunks are written once and never rewritten, so a walltime kill loses at most one chunk.
- **No stopping test.**  It runs exactly K steps (or to an invariant subspace, beta = 0).
  The Ritz analysis is done OFFLINE from T.txt by `tools/spectra.py` (eigh_tridiagonal:
  Ritz values theta_i, residual bounds beta_k |S_ki|, mu = theta), so the job writes only
  the tridiagonal and, at each checkpoint, one log line with the extreme Ritz values and
  their bounds (`[SPEC-LANCZOS] k=... theta_min ... (bound ...) theta_max ... (bound ...)`)
  as a progress signal.  The dense k x k eigensolve at k = 8000 is ~2 min; done at
  checkpoints only, redundantly on every rank as ant_sfn does.

Start vector: b Gaussian in the nodal basis from `--spectral-seed` (default 20260921),
v_1 = M^-1 b / ||.||_M; the seed goes in the manifest.  Orthogonality drift is measured,
not assumed: at each checkpoint, max_i |v_i . p_k - delta_ik| over the basis (one VecMDot).

Cost at K steps: K Hessian applies (~60-75 s at 192 ranks) + K preconditioner applies +
the reorthogonalization (2 K^2 n flops = 2.6e13 at K = 8000, minutes) -- the applies
dominate, as PLAN.md assumed.

## Driver 2: plain PCG (type 1)

PETSc KSPCG on the same KSP, `KSPSetTolerances (ksp, 1e-30, 0, 1e30, 300)`, the
unpreconditioned norm ymir already configures, the CG-budget test off, negative-curvature
exit left as PETSc's default (the full Hessian at the MAP is SPD in principle; if CG exits,
the curve ends there and the log says so).  Monitor: the recurrence residual every
iteration (free), and the TRUE residual ||b - H x_j|| / ||b|| every
`--spectral-true-res-every` (default 25) iterations -- 12 extra applies -- because at the
LGPSF floor the recurrence residual keeps falling below what the true residual can reach
with 1e-10 applies, and the floor is the result.  Right-hand side: `--spectral-rhs random`
(seeded, the same b for every preconditioner at fixed H and alpha) or `gradient` (minus
the gradient at the loaded beta; for the physical curve load rep6's first full-Hessian
iterate, `beta.petsc.it17`).  Output: `[SPEC-PCG] it=j rel_res=... true_rel_res=...`.

## Driver 3: the SLQ count (validation of R7)

Same recurrence as driver 1 with reorthogonalization OFF and no checkpoints: for each of
`--spectral-slq-probes` seeded Gaussian z (default 20), `--spectral-steps` Lanczos steps
(default 80), then the Gauss-quadrature weights tau_i^2 (squared first components of the
Ritz vectors) and nodes theta_i are written to `slq.txt`.  Offline:
count(mu > 1 + eps) ~ (n / n_v) sum_v sum_i tau_vi^2 [theta_vi > 1 + eps], with the
probe-to-probe spread as its error bar.  ~1600 applies at the defaults.

## Flags (all new; default off changes nothing)

    --spectral off|lanczos|pcg|slq      the mode (default off)
    --spectral-dir <dir>                where T.txt / state.txt / chunks / slq.txt go
    --spectral-steps K                  Lanczos steps (default 200) / PCG iterations (300)
    --spectral-seed <n>                 start vector or right-hand side seed (default 20260921)
    --spectral-ckpt <m>                 checkpoint every m steps (default 100; 0 = none)
    --spectral-restart <dir>            resume / extend from that directory
    --spectral-rhs random|gradient      PCG right-hand side (default random)
    --spectral-true-res-every <m>       PCG true-residual cadence (default 25)
    --spectral-slq-probes <n>           SLQ probe count (default 20)

Existing flags that select the pair: `--full-hessian 0|1` (H), `--pencil-prec 1|0` (Htilde),
`--pencil-k N` with `--strategy 0` (the fixed probe count), `--pencil-build-gn 1`, the
ini's reg-alpha (the rung).  `--optim-maxiter 1` always.

## Run scripts on top (wave 2b, tag B)

`results/R6_spectra/run.sh` with `PAIR=<gn|full>_<reg|lg10|lg25|lg50|lg100> ALPHA=<a>
MODE=lanczos|pcg|slq K=<steps>`; R6a = lanczos at alpha 10 K 400-600 (8 pairs), R6b = the
kappa sweep K 200 (40 pairs, from R5's MAPs), R7 = the two REG pairs at K 8000 in chained
segments via `--spectral-restart` (8 nodes, `afterany`), R8 = pcg (10 pairs + 2 physical).
Post-processing: `tools/spectra.py` (T.txt -> Ritz values, bounds, |mu - 1| sorted, kappa
with bounds, counts above eps; slq.txt -> the count) feeding `figures/locked/spectral/`.

## What I want Nick to decide

1. The hook inside `ismip_cg_gauss_newton_hessian` (one compare on the Newton path) versus a
   separate program that duplicates the setup.  Recommendation: the hook.
2. Ritz analysis offline from T.txt rather than in the job.  Recommendation: offline (the
   job's output is then a 130 KB text file; nothing to get wrong at 384 ranks).
3. Checkpoint both bases (52 GB at K = 8000, on $WORK, deleted after the run's T.txt is
   final) versus V only with p = M v recomputed on restart (K extra M applies, and M is
   an iterative Z-solve so not bitwise).  Recommendation: both.
4. PCG true residual every 25 iterations (12 applies) versus every iteration (300).
   Recommendation: 25.
5. Whether the SLQ driver is worth its ~1600 applies as R7's validation, or whether the
   curve convergence between the K = 6000 and 8000 checkpoints suffices.  Recommendation:
   run it; it is the only independent number.

## Addendum 2026-09-22: I6 as a fourth mode, `--spectral timing`

Same hook.  After the build (fixed count, `--pencil-k N --strategy 0`), timed loops of
single-vector applies on seeded random vectors, one warm-up each, a barrier before every
apply, per-apply min / median / mean / max in the log (`[SPEC-TIMING]` lines):
- **inverse** `Htilde^-1 v` = PCApply (the Woodbury solve: two prior solves + the U
  products), what CG pays per iteration; `--spectral-applies` of them (default 100);
- **forward** `Htilde v = B v + c R v` through a new `ismip_pencil_forward_apply` in
  ant_prec_pencil.c (lgh_glr_apply at the preconditioner's shift); pencil only, skipped
  with a note under regularization preconditioning;
- **hessian** `H v` = MatMult of the KSP operator at the run's incremental tolerance,
  `--spectral-hessian-applies` of them (default 10), with the Stokes Krylov iterations per
  apply;
- **memory**: the maximum resident set per rank (max and sum over ranks), next to PETSc's
  `-memory_view`.
The build phases (probes, fits with the per-rank max/mean, symmetrization, GLR F / dense)
are the `[TIME]`, `[PENCIL]`, `[PENCIL-GLRD]` and `[PENCIL-FIT]` lines the build always
prints.  `results/R10_strong_scaling/run.sh`: one job per node count N = 1..64, two
passes, 50 probes, the 2D ScaLAPACK grid, `-memory_view`.
