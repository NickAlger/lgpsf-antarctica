# H1EXP plan: heat-flux fix, Laplacian (H1) regularization, exp(beta), Cholesky prior in the pencil

> **STATE 2026-10-05.**  This plan is IMPLEMENTED: the configuration runs since tag C (2026-09-26), the
> paper's binary is tag G (2026-10-03).  Sections 1-4 and 9 (decisions, mathematics, code, validation)
> stand as the record of the design.  The campaign outline of sections 5, 6 and 8 is superseded where it
> differs by `archive/WAVES-PLAN.md` (kept current) and `H1EXP-HANDOFF.md`.  What the sweep of section 6.1 gave
> (2026-10-05): nine cold starts on the half-decade grid 1e0 ... 1e-4; **adopted gamma 1e-2** (D22: the
> L-curve bends over 1e-2 ... 3.16e-2 without a sharp corner, Nick signed off on the fields; the
> discrepancy principle under the 10% noise model selects nothing, the misfit floor being 10-20 times
> that level); the sweep's own 1e-2 run is the MAP of record (the anchor), so the repeats no longer
> produce it; T4 is computed at that one MAP for four gammas, so the sweep MAPs are not R6b's inputs;
> REG is one 48 h run at the adopted gamma only.

Status (as written): **DRAFT v2, 2026-09-24**, revised after two independent reviews (one checking the math
and the code conventions against ymir-uqice and lgpsf-hessian, one checking the campaign) and
Nick's decisions on their findings. Nothing here is implemented. Next: Nick's final review, then
the go-ahead.

Background records: in this repo, `docs/model/continental_model.pdf` (the equations, from the
code);
in the maintainer's notes (not public), the heat-flux units error and the
factor size and timing measurements.

---------------------------------------------------------------------------------------------

## 1. Decisions

| # | Decision |
|---|---|
| D1 | Fix the geothermal heat-flux units: ALBMAP `ghffm` is mW/m^2 and ymir reads it as W/m^2 (`ant_map_solve.c`). New configuration scales by 1e-3. |
| D2 | Hygiene fix: -9999 in the ALBMAP fields is missing data. Replace it with the nearest valid grid value before interpolation and before unit scaling. (24 grounded cells of `accr`/`ghffm`, northern Victoria Land coast, surface temperature -5.9 to -10.0 C, so no effect under the cap; fixed so the result does not depend on the cap.) |
| D3 | Keep the -10 C temperature cap (`max-temp -10`), as a stated modelling choice (it sets the bed temperature over 82% of grounded columns even with the corrected flux). |
| D4 | Regularization: Laplacian (H1), as in the 2015 deterministic setup. R(m) = (gamma/2) m^T A m, A = K_G + delta M_G. Deterministic only; the Bayesian/MCMC work (which needs a trace-class prior) is the next paper. |
| D5 | delta = 1e-8 km^-2 (correlation length 10,000 km; at most ~0.5% pull toward m0 over a 1000 km data-poor region). m0 = 0 (no code change). Adjust after the pilot if needed. **AMENDED by D5a.** |
| D5a | (Nick, 2026-10-16) delta = 2e-7 km^-2 = mu_2 / 2, mu_2 = 4.18e-7 km^-2 the smallest nonzero eigenvalue of K v = mu M_L v on the albmap_40 basal mesh (one connected component; wavelength ~9,700 km): the mean is regularized about as much as the smoothest non-constant mode (at 1e-8 it was 42x weaker). Correlation length ~2,200 km; the pull toward m0 over a 1000 km data-poor region grows from ~0.5% to ~10-20%. Effect on the pencil: lam_max ~ 1/delta (ninth mesh, gamma 1e-3: 5.9e8 -> 3.0e7, the rest of the spectrum unchanged), the gamma 1e-3 albmap_40 lam_max expected ~9e6 instead of 1.8e8. A new configuration: every run at delta 1e-8 is a different problem (MAPs, the L-curve); enters with the next tag. Record: the maintainer's notes (not public). |
| D6 | Friction law: exp(m) (`beta-type 2`). The exp law has no clamp in the current code (the ini comment saying beta-min/max clamp it is stale); beta-min/max only set the initial guess 1.5 x beta-max = 1.5e11 Pa s/m (m = 1.55). Fallback: arctan, if exp causes serious problems. |
| D7 | The pencil needs a square-root factor of R. Provide it with a sparse Cholesky factor (CHOLMOD), in **lgpsf-hessian**, used **only by the pencil**. ymir keeps its Krylov-multigrid regularization solves everywhere else. ymir gains no dependency on lgpsf-hessian beyond the existing bridge. |
| D8 | Factor recomputed at the start of every run (seconds). One private copy per MPI rank (option i); the gathered A is freed right after factoring. Fallback: one shared copy per node (option ii) if memory becomes a problem. |
| D9 | Strategy settings unchanged for the pilot. Any later retune re-examines REG's knobs too (CG cap 300, forcing, inner tolerance). |
| D10 | Pilot gammas on the small mesh: 1e0, 1e-1, 1e-2, 1e-3, one per decade across the range equivalent to the 2015 Pine Island choice (section 2.3). The albmap_75 pilot's gamma is chosen at the P0 read-out. |
| D11 | The L-curve sweep uses cold starts only; it doubles as a study of how the solver scales with gamma. |
| D12 | The existing configuration stays available through options (new options default off); existing results stay as they are. New results go to `results_h1exp/`; `results/` and `results/common/` are frozen (not edited). |
| D13 | Queue: let the inexpensive runs in flight finish; cancel the expensive rank-6000+ REG run (Nick). |
| D14 | New code is tag C, in its own worktrees on Stampede3 (`ymir-uqice-C`, `lgpsf-hessian-C`); A and B are not rebuilt. When no queued job references A or B, collapse to one checkout at tag C and keep A and B as git tags. |
| D15 | CHOLMOD: TACC module `suitesparse/7.9.0` (gcc/13.2.0 + impi/21.9). Laptop: SuiteSparse 7.9.0 built from source into a local install. |
| D16 | Remove the per-line-search-trial VTK dump in `ant_optimize.c` (debug `#if 1` block after the Robin update), as a separately labelled cleanup. |
| D17 | Laplacian square root simplified: Z = P^T L P with M' = (1/gamma) I (section 2.2). |
| D18 | Strong scaling (F2): the pencil's single-vector Z-solves are redundant serial work on every rank and do not shrink with more nodes. Measure their share in the pilot and report it separately in F2/I6; decide further only if it is large. |
| D19 | REG keeps Krylov-multigrid; every inner regularization solve logs its iteration count and converged reason. A non-converged solve is logged and counted in the run's summary, and the run continues (changed 2026-09-25 from "fails the run", to match the solver-failure policy of `SPECTRAL-PLAN.md` section 5: log and report, never abort). Fallbacks if REG struggles because of delta: larger delta, or REG uses the Cholesky solve. |
| D20 | Pilot REG runs are capped at 5 Newton iterations (enough to measure CG iterations per step and inner-solve cost, then extrapolate). Production REG stays at 25. |
| D21 | A cheaper first pilot on albmap_150 before albmap_75. |
| D22 | gamma selection: an L-curve corner rule (section 6.1) proposes a value; Nick signs off only after seeing the L-curve plot, the converged beta fields and the Newton diagnostics. |
| D23 | Compute: use node-hours deliberately: small mesh first, REG capped, coarse sweep before fine, REG at a subset of gammas. Estimate in section 8. |
| D24 | R2 keeps six repeats under the new configuration (the spread is measured for this configuration, not borrowed). |

---------------------------------------------------------------------------------------------

## 2. The mathematics being implemented

### 2.1 Problem

Parameter m on the basal surface G (continuous Q2), friction beta = exp(m) (code units, beta
unit 3.1688e10 Pa s/m). Cost J(m) = J_mis(u(m)) + R(m), J_mis unchanged (W = 1/(|u_obs|^2 +
eps), obs-gap mask). R(m) = (gamma/2) m^T A m, A = K_G + delta M_G: K_G the Laplace-Beltrami
stiffness on the curved basal surface, M_G the mass matrix. This is ymir's existing
`use-bilaplacian 0` path with `[Stiff] mass = delta` and gamma = `reg-alpha` (linear on this path,
squared on the bilaplacian path). The top-level `mass` option (`ant_prior.c`) is unused; only
`[Stiff] mass` sets delta, and its default is 0 (singular), so the ini must set it.

GLL quadrature: the mesh is GLL even though `ant_mesh.c` requests Gauss
(`mangll_new_continuous` hard-codes GLL), so the basal mass matrix is diagonal (consistent M =
M_L), and the assembled face matrix adds delta times the same GLL weights to its diagonal.

### 2.2 Square root for the pencil

- **Library convention:** R_lib = Z M'^-1 Z^T with M' the mass vector passed at creation; the
  library applies M'^{+-1/2} itself (GLR operator F = M'^{1/2} Z^-1 B Z^-T M'^{1/2}), so the square
  root is S = Z M'^{-1/2}, R_lib = S S^T. The per-call shift c multiplies R_lib. Nothing in the
  library reads the prior's mass except msqrt, minvsqrt and the divide in `lgh_prior_apply`; the
  fit uses its own mass. The reviewer checked every Z use in `glr_common_impl.h` and
  `correct_impl.h`: all are transpose-correct.
- **Today's bridge (bilaplacian;** `ismip_lgh_prior_get`**):** Z = A (the raw face KSP operator),
  M' = s^2 M_L with s = 1/alpha fitted by the self-check against `ismip_uqice_prior_sqrt_apply`
  (logged `s = 1.0e-01`). So R_lib = alpha^2 A M_L^-1 A (the full regularization Hessian, weight
  included), S = alpha A M_L^{-1/2}, and c = (alpha^2 + lm_mu)/alpha^2.

CHOLMOD gives P A P^T = L L^T (AMD ordering; **true LL^T**, forced, see 3.2). Two modes:

- **`LGH_CHOL_A_IS_Z`** (bilaplacian, old configuration): Z = A as today; solve Z = P^T L^-T L^-1 P;
  symmetric. The bridge passes M' = s^2 M_L exactly as now; only the Z-solve changes
  (Chebyshev-multigrid -> exact). It is the only cross-check of the new gather/redistribution code
  against a known-good path (V3); the Laplacian has no mode-3 reference.
- **`LGH_CHOL_A_IS_R`** (Laplacian, new configuration): Z = P^T L P and M' = (1/gamma) I, so
  R_lib = gamma P^T L L^T P = gamma A (the full regularization Hessian, weight included) and
  S = sqrt(gamma) P^T L P; c = (gamma + lm_mu)/gamma, as `ismip_pencil_shift` already computes.
  The four operations are plain permuted triangular applies/solves:

      Z x   = P^T L P x           Z^-1 y = P^T L^-1 P y
      Z^T x = P^T L^T P x         Z^-T y = P^T L^-T P y

  (Any diagonal D in Z = P^T L P D with M' = D^2/gamma gives the same S; D = I is simplest.)

A depends only on the mesh and delta, so one factor serves every gamma.

### 2.3 Where the pilot gammas come from

The 2015 Pine Island L-curve (paper Fig. 2) spans gamma = 1e-3 ... 10 and chose 0.1. In the 2014
code those runs use the **arctan** law (`figscripts/options/meshtest/...tikh_reg1e-1...ini`:
`beta-type 3`, same bounds as ours), although the paper text writes exp(beta). With
beta = sqrt(b_lo b_up) (b_up/b_lo)^{atan(m)/pi}, d ln(beta)/dm = ln(b_up/b_lo) / (pi (1 + m^2)), so
an H1 weight gamma_atan on m equals a weight

    gamma_exp = gamma_atan * ( pi (1 + m^2) / ln(b_up/b_lo) )^2,   ln(b_up/b_lo) = 34.5,

on ln(beta), which depends on where beta sits: x0.008 at m = 0 (beta ~ 1e7 Pa s/m), x0.05 at the
initial guess (1.5e11), x4.4 at beta ~ 3e13 (frozen interior). gamma_atan = 0.1 thus corresponds to
gamma_exp between ~8e-4 and ~0.4 (about 5e-3 at the initial guess). (An earlier version of this
argument, in discussion on 2026-09-24, mis-applied these factors and gave 1e-4 ... 4e-2, calling
4e-2 the strongly regularized end; it is mid-range.) P0's four values 1e0 ... 1e-3 span the
equivalent range, so P0 also tells us where to put P1. The Pine Island value transfers to the
continent to first order, because misfit and regularization are both area integrals.

Optional laptop cross-check (cheap, no runs): evaluate the old regularization (bilaplacian,
alpha = 10, arctan) and the new one at the old MAP converted to exp, and see which gamma makes the
new R comparable. A sanity check on the pilot range, not a replacement.

---------------------------------------------------------------------------------------------

## 3. Code changes

### 3.1 ymir-uqice (`example/antarctica` only; branch off `psf-hessian`; tag C)

| Change | Where | Default |
|---|---|---|
| `--basal-heat-flux-scale S` | `ant_map_solve.c` | 1.0 |
| `--netcdf-fill-missing 0/1`: nearest-valid fill of -9999, per field, right after each read and before unit scaling; breadth-first or distance-transform fill (not brute force over 614k cells). Log per field: total cells filled and grounded cells filled (`[FILL] accr: total 613861, grounded 24`). Applies to every field read; for the paper's fields only `accr` and `ghffm` contain -9999. | `ant_map_solve.c` | 0 |
| `[CONFIG]` line at startup: the **resolved** values of beta-type, use-bilaplacian, reg-alpha, `[Stiff] mass`, heat-flux scale, fill, pencil-zsolve, and the logged delta_eff (below). Job scripts check it against the expected values and fail on mismatch. The `[INVOCATION]` echo is not proof: the parser silently drops options after an unknown one. | `ant_map_solve.c` | always on |
| `--pencil-zsolve 4`: CHOLMOD prior. Branches **before** the `lgh_prior_create_ksp` path (which would otherwise receive blocked_mode 4). Takes A from the regularization KSP's operator (`KSPGetOperators` on `ymir_nl_get_ksp(use_bilaplacian ? reglaplacian : reg)`), the matrix ymir already assembles, same ordering as the Vec views; no new assembly. Mode `A_IS_Z` on the bilaplacian path (M' = s^2 M_L as today), `A_IS_R` on the Laplacian path (M' = I/gamma). No longer needs `reglaplacian` on the Laplacian path. | `ant_prec_pencil.c` (Z-provider) | existing modes unchanged |
| Consistency self-check at pencil setup: R_lib v (`lgh_prior_apply`) against the reference (weight) x `ymir_nl_jacobian_apply(params->reg or reglaplacian)` on random v (not `ismip_hessian_block_mm_regularization`, which adds lm_mu). Abort above 1e-8 relative, warn above 1e-12. Also log delta_eff = 1^T A 1 / 1^T M_L 1 from the assembled matrix (the random-v check cannot see a wrong delta, since both sides read the same option). | `ant_prec_pencil.c` | always on |
| `--fd-check 1`: at the given beta (use `--load-beta`), run the gradient FD test and a **corrected** Hessian test, then exit. Hessian test reports the relative difference \|\|Hd - (g(m+eps d) - g(m))/eps\|\|_{M^-1} / \|\|Hd\|\|_{M^-1} (today's `ismip_hess_test` compares only the two norms, so a wrong sign or direction passes); run with `--full-hessian 1`. Also test the regularization term alone (its gradient and Hessian against its own FD). | `ant_optimize.c`, `ant_hessian_tests.c` | 0 |
| Every inner regularization solve (REG preconditioner): log iterations and converged reason; a non-converged solve is logged and counted, the run continues (D19, log-and-report since 2026-09-25). | `ant_prec.c` / `ant_prior.c` | always on |
| Remove the line-search VTK dump (D16). | `ant_optimize.c` | -- |
| New ini `antarctica_options_real_h1exp_albmap75.ini`: `use-bilaplacian 0`, `beta-type 2`, `[Stiff] mass = 1e-8`, `reg-alpha 1e-2` (placeholder; every run sets gamma on the command line), `basal-heat-flux-scale 1e-3`, `netcdf-fill-missing 1`. Header records the provenance of each change and that the top-level `mass` option is unused. | `example/antarctica/` | -- |
| Build: `-DLGH_HAVE_CHOLMOD` plus CHOLMOD include and link flags in the documented bridge flags (REPRODUCING.md, INSTALL_STAMPEDE3.md); only when lgpsf is compiled in. | docs, make flags | -- |
| `--help` text for the new options; FILEMAP.md if files change. | docs | -- |

Notes for implementation (from the review):
- Checked, no change needed: cost, gradient, Hessian and the REG preconditioner are linear in
  gamma on the `use-bilaplacian 0` path (`ant_objective.c`, `ant_hessian.c`,
  `ant_prec.c`); `reglaplacian` and `prior_sqrt_apply` are otherwise used only in
  `ismip_lgh_prior_get` and tests; `[Stiff] mass` affects only face stiffness operators (the
  a-priori surrogate passes 0 explicitly, `ant_apriori_surrogate.c`); exp branches exist in
  both a-priori modules; B' = B'' = exp(m) (`ant_bc.c`).
- The Levenberg-Marquardt damping (`lm_mu0 = 1e-2`, cap 1e2) is absolute; at gamma = 4e-2 it would be 25%
  of the regularization weight (1e-4 of alpha^2 today). Off in the paper flags; rescale before
  anyone enables it.
- `strategy-step` / drift use \|\|m\|\|_M, which depends on the parameterization's zero; both inactive
  under the paper flags.
- The old symmetry test would crash on the H1 path; it is not called.

### 3.2 lgpsf-hessian (branch; tag C)

1. `lgh_prior_create_cholmod (Mat A, Vec mass_lumps, int mode, const lgh_prior_cholmod_opts_t
   *opts, lgh_prior_t **prior)`, compiled only with `LGH_HAVE_CHOLMOD`. `mode` is `LGH_CHOL_A_IS_R`
   (Z = P^T L P; the caller passes M' = I/gamma) or `LGH_CHOL_A_IS_Z` (Z = A).
   - Every rank gathers A, converts to CHOLMOD format, analyses (AMD; not METIS, for determinism)
     and factors; frees the gathered A. **Force true LL^T** (supernodal, or `final_ll = TRUE`) and
     assert `L->is_ll`: CHOLMOD's simplicial default is LDL^T, whose half-solves omit D.
   - CHOLMOD's BLAS single-threaded (MKL/OpenBLAS threads = 1), so all ranks hold bitwise-identical
     factors.
   - Single-vector ops: all-gather the vector, apply on the full vector, keep the local rows.
   - Blocked ops: redistribute the row-distributed MATDENSE to whole columns per rank
     (MPI_Alltoallv), multi-column triangular solves, redistribute back; ranks without a column idle.
   - Print at setup: n, nnz(L), factor bytes, peak transient bytes, analyse/factor time
     (`[LGH-PRIOR-CHOL]`); separate timers for single-vector and blocked Z work (D18).
2. Tests (`tests/test_prior_cholmod.cpp`), n = 1, 2, 4:
   - R_lib = Z M'^-1 Z^T against the assembled A on random vectors (rel. 1e-12); `is_ll`; a pinned
     permutation-direction test (CHOLMOD's `Perm` convention is easy to invert);
   - Z^-1 Z = I, Z^-T Z^T = I; blocked equals column-by-column;
   - `A_IS_Z` solves agree with the existing Mat-path solves (tight tolerance);
   - **Z/Z^T mix-up guard:** small A, diagonal M_L, R = A M_L^-1 A. Build GLR twice with the same R:
     symmetric Z = A with M' = M_L (`A_IS_Z`), and the non-symmetric Cholesky factor of R itself
     (`A_IS_R`, with the matching M'). Compare the eigenvalues **and** `lgh_glr_solve`,
     `lgh_glr_apply` (after correct), all four `lgh_glr_factor` actions and
     `lgh_glr_correct_probes` output between the two builds, and against a dense (B + c R)^-1.
     (Today's tests pass only `applyZt = solveZt = NULL`.)
3. CMake: optional CHOLMOD discovery; tests skipped without it.
4. Docs: `prior.h` gains the third entry point and the formulas of section 2.2.

---------------------------------------------------------------------------------------------

## 4. Validation on the laptop (before anything goes to Stampede3)

Meshes: ninth-size albmap_75 sub-mesh (6279 basal nodes) and the Pine Island meshes
(1504/2457/6179). Memory measured 2026-09-24 (ninth mesh, n=4, 3 Newton iterations, current binary):
pencil arm 1.3 GB total, REG arm 0.66 GB, ~11 GB free.

Round-off note: results differ at round-off between different MPI partitions (rank counts), and
n = 4 is not bitwise even run to run (fit-level differences; kept modes 2155 vs 2154 in the
record). Bitwise checks are at n = 1; n > 1 checks use the existing fingerprint.

| Step | Test | Pass criterion |
|---|---|---|
| V1 | lgpsf-hessian unit tests incl. `test_prior_cholmod`, n = 1, 2, 4 | all pass |
| V2 | Old configuration, new options at defaults: golden PIG runs | n = 1 bitwise against the tag-B binary; n = 4 matches the golden fingerprint (maintainer's notes, not public: cost to printed digits, iteration count, build schedule and kept modes as the gate already allows) |
| V3 | Old configuration, `--pencil-zsolve 4` vs mode 3 with a tight `--zsolve-cheb-rtol 1e-10`, PIG and ninth, same n | pencil eigenvalues agree to ~1e-8 relative; qcE agrees; Newton path agrees to the n = 4 fingerprint level |
| V4 | Heat flux + fill: `--print-data` on the continent, setup only | T and A^(-1/3) match `temp_replica.py`'s corrected variant (cap on) to round-off; `[FILL]` grounded count 24 for accr and ghffm; every other field bitwise unchanged at the nodes |
| V5 | New configuration, `--fd-check 1 --full-hessian 1` at a **non-uniform** beta (the old MAP converted to exp, and the initial guess plus a smooth random field), random directions, PIG and ninth | gradient and Hessian relative differences fall at first order until round-off; the regularization term alone passes the same test |
| V6 | New configuration, self-check | R-consistency below 1e-12; delta_eff = 1e-8 |
| V7 | New configuration, short Newton runs, both arms, ninth and PIG 2457 | converge normally; record iterations, REG inner-solve iterations and reasons (none non-converged), min/max beta |
| V8 | Instruments on the new configuration (ninth): REG Lanczos Ritz values >= 1; pencil Ritz range; restart test (stop at iteration 3, restart from the bank, compare with the unbroken run); `restrict_beta` round trip with the exp law | as stated |
| V9 | Tooling: figure and comparison scripts read the law from the run's manifest (today `figures/locked/map/map_i3.py:73`, `figures/wip/beta_iterates/make_fig.py:48` and `isaac2015_compare/plot_isaac_scale.py:23` hard-code arctan) | a manifest-less call fails; an exp bank plots correctly |

---------------------------------------------------------------------------------------------

## 5. Stampede3 pilot (Nick runs everything on TACC)

1. Build tag C in new worktrees (`$WORK/ymir-uqice-C`, `$WORK/lgpsf-hessian-C`) with
   `module load suitesparse/7.9.0`; submodules; bootstrap. Scripts select it with
   `LGA_YMIR_REPO` / `LGA_LGH_REPO`.
2. Environment check inside a job: `ldd` shows exactly one libcholmod and one BLAS; record the
   SuiteSparse version and the binary's sha256 **in the job** (the manifest's hash is taken on the
   login node at submit time).
3. Golden gate on tag C (old configuration, defaults): as V2.
   **Mesh rule (Nick, 2026-09-26):** every production run, the L-curve included, is on albmap_75;
   albmap_150 is too coarse (it loses physics) and serves only as a smoke test and in the mesh
   studies.  So P0's L-curve points are NOT L-curve data, and P0 cannot choose P1's gamma.
   **RUN WAVES (Nick, 2026-09-26; supersedes the P0 -> P1/P2 sequence below, kept for the record).**
   Stampede3 queue waits average 12-15 h per submission, so runs go in as few waves as possible,
   everything in a wave submitted at once:
   - **waveA -- gate + smoke test, on albmap_75** (Nick: "I do not trust albmap_150"; P0 on
     albmap_150 is dropped): the tag C gate (golden + CHOLMOD, skx-dev); LGPSF-GN-FN at one gamma
     (the P1 script) and REG 5 Newton iterations at the same gamma (the P2 script); the 192 -> 384
     beta-order check (`--write-beta-x/y` + `verify_order.py`).  Read out, fix; repeat (waveA2 ...)
     if needed.  Purpose: be sure the configuration works on the production mesh before waveB.
   - **waveB -- the gamma sweep on albmap_75**: a WIDER range than 1e-5 ... 1e0 and half-decades
     from the start (Nick agreed); cold starts, R2 flags; REG at a subset for T3; the albmap_40
     setup-only memory check (before R9).  Read out: choose the L-curve gamma, which MAY BE
     INTERPOLATED between sweep values; or submit more gammas outside the range (waveB2) if no
     elbow is seen or every beta field looks too smooth / overfit.
   - **waveC -- the pencil-preconditioned Newton repeats** (R2 x 6) at the adopted gamma.  A
     separate wave because the adopted gamma may lie between sweep values, so no sweep run can
     serve as the MAP.  [2026-10-05: the adopted gamma IS a sweep value, 1e-2, and the sweep's own run
     is the MAP of record; the repeats give the spread and T1 / F1 / T2.  Wave C also carries R3, one
     48 h run.]
   - **waveD -- everything else**, from the waveC MAP (the R2 median): R3, R4, R6a/b, R7, R8, R9,
     R10, I3, I7 (R6b's other T4 columns use waveB's MAPs).  [2026-10-05: from the ANCHOR, the sweep's
     1e-2 run, so wave D does not wait for wave C; it is submitted in parts, a pilot first; every T4
     column is computed at the anchor MAP; R10 is on hold.  archive/WAVES-PLAN.md.]  The REG chains (R3, R7) may take
     several queue waits; the paper is written meanwhile, with preliminary REG numbers from the
     first segments (REG is standard technology: expensive but low risk).
4. **P0, albmap_150** (1-2 nodes, memory logging on), new ini -- a SMOKE TEST (see the mesh rule;
   SUPERSEDED 2026-09-26: not run, see RUN WAVES):
   LGPSF-GN-FN at gamma = 1e0, 1e-1, 1e-2, 1e-3 (cold starts, R2 flags); REG at gamma = 1e-2, 5
   Newton iterations. Purpose: plumbing, exp law, Stokes at small beta, memory, first L-curve points.
5. **P1, albmap_75** (4 nodes), gamma chosen at the P0 read-out: LGPSF-GN-FN with the R2 flags (`--optim-rtol 1e-5`,
   one seed). **P2**: REG, same configuration, 5 Newton iterations.
6. Read-out together before any sweep:
   - convergence, iteration counts, line search and Stokes behaviour under exp (min/max beta,
     share of beta at extremes);
   - beta fields (plotted with the exp law; compare with Isaac 2015 Figs. 3 and 7 on their scales);
   - misfit and R values (first L-curve points);
   - memory per node (steady and setup transient), factor time and nnz;
   - pencil build time; GLR kept rank against the 8200-column cache (H1's spectrum decays more
     slowly, so the rank may saturate the cache); `next_abs` against the truncation; qcE;
     fallback fraction;
   - Z-solve time share, single-vector and blocked (D18);
   - REG: CG iterations per Newton step, inner-solve iterations, non-converged count and time share (D19, D20).
   Decide: adjust delta, the gamma range, the cache, the strategy, or fall back to arctan.

---------------------------------------------------------------------------------------------

## 6. After the pilot

### 6.1 gamma sweep (L-curve) and choice

- Runs: the LGPSF arm with R2's exact flags (seed, rtol, bank every iteration), cold starts,
  from large gamma downward: coarse one per decade over the range the pilot supports (nominally
  1e-5 ... 1e0), then half-decades around the corner. Each run has an iteration and walltime cap
  and restart segments (cold starts at very small gamma under exp may not converge in 48 h);
  decades far below the corner can be dropped.
- Proposed choice: the maximum-curvature corner of log J_mis against log R (interpolated across
  the half-decades); cross-check against the discrepancy principle under the 10% noise model of
  the 2015 paper. Solver cost plays no part in the choice.
- **Sign-off (D22):** Nick reviews the L-curve plot, the converged beta field at each gamma and
  the Newton diagnostics before a value is adopted. The rule proposes; it does not decide.
- The run at the adopted gamma becomes R2 rep 1; the sweep MAPs replace R5's continuation as
  the inputs to R6b. F6/T3 in PLAN.md change from continuation to cold starts.
  [2026-10-05: the sweep's run at 1e-2 is kept as the anchor and the six repeats are run beside it
  (rep 1 and 2 share its seed); R6b takes no sweep MAP any more (T4 at one MAP).  The corner rule: the
  interpolating spline's maximum curvature falls on a grid point and moves with the tail, so the paper
  should state the turning angle or the bend region; sign-off open.]
- REG at a subset of gammas, chosen from the pilot's cost.
- Decide now how REG is reported if it cannot reach the tolerance within its cap (for example:
  cost and rel_g at the cap, plus the extrapolated iterations to tolerance).

### 6.2 Full rerun

Every paper result depends on the forward model or the prior, so the run plan is redone under
`results_h1exp/`, with six R2 repeats (D24). Not rerun: R0 (determinism: a property of the code,
unchanged), R1 (SFN, not in the paper), I5 (beta-load ordering and apply scaling; rerun only for
its memory numbers). Before R9 (mesh refinement): a setup-only memory run at albmap_40 (one pencil
build), to confirm option (i) fits; otherwise option (ii). PLAN.md gets a new status section and a
rescoped run list.

### 6.3 Documents

A second version of `continental_model.tex` for the new configuration.

---------------------------------------------------------------------------------------------

## 7. Folder and script organization (lgpsf-antarctica)

- `results/` and `results/common/` frozen and **not edited**: queued old-configuration jobs source
  `results/common/env.sh` at start time, so any edit there would change them.
- `results_h1exp/` with the same sub-structure. `results_h1exp/common/` holds **copies** of
  `env.sh, flags.sh, newton_run.sh, manifest.sh, submit.sh, sync.sh`, modified there:
  - `env.sh`: `module load suitesparse/7.9.0`; tag C repo defaults; `LGA` paths into
    `results_h1exp`; the ini default and `lga_ini` point at the new ini;
  - `flags.sh`: new `FLAGS_PROBLEM` **without** `--beta-type/--low-bound/--up-bound/--scale-bound`
    (in the old block those override the ini and would silently run the arctan law), and
    `--pencil-zsolve 4`, and one qcE target 0.25 for both GN and full-Newton builds
    (`--strategy-qc2 0.25 --strategy-qc3 0.25`; old block 0.3 / 0.2; Nick 2026-09-26);
  - the job body checks the `[CONFIG]` line against the expected values and fails on mismatch,
    as it already checks for "Done optimizing";
  - `manifest.sh` records the configuration name, the law and the in-job binary hash.
- Makefile: `CONFIG ?= isaac2015 | h1exp` selects the results root; outputs build into
  `build/<config>/` so the two configurations never overwrite each other. Figure scripts take the
  law from the manifest (V9).
- `sync.sh` (the h1exp copy) syncs the new root; the old one is left as is.

---------------------------------------------------------------------------------------------

## 8. Compute estimate (rough; to be refined against PLAN.md's run table after the pilot)

| Item | Estimate | Note |
|---|---|---|
| P0 (albmap_150) | tens of node-hours | 4 LGPSF runs + 1 short REG, 1-2 nodes |
| P1 + P2 (albmap_75) | ~50-100 node-hours | one R2-type run + 5 REG iterations |
| gamma sweep, LGPSF | ~400-600 node-hours | ~10 cold starts, from the old R2 cost; small gamma costs more |
| REG at a subset of gammas | ~400+ node-hours per converged run | old R3 took ~100 h on 4 nodes; H1 likely slower |
| Full rerun | ~2400 node-hours | the old campaign's order of magnitude |

Node-hours are used deliberately (D23): the small-mesh pilot, the REG caps, the coarse-then-fine sweep and
the REG subset are the main savings. The old-configuration jobs still queued add to the total;
which of them to keep is in section 10.

---------------------------------------------------------------------------------------------

## 9. Measurements behind D8 (laptop, CHOLMOD, delta = 1e-8)

| mesh | basal nodes | nnz(L) (per row) | factor incl. indices | factor time | one half-solve |
|---|---|---|---|---|---|
| albmap_150 | 170,494 | 4.0 M (23) | ~0.05 GB | 0.4 s | 6 ms |
| albmap_75 | 409,545 | 12.3 M (30) | ~0.15 GB | 1.3 s | 17 ms |
| albmap_50 | 805,011 | 27.5 M (34) | ~0.33 GB | 3.3 s | 45 ms |
| albmap_40 | 1,190,403 | 43.8 M (37) | ~0.5 GB | 4.8 s | 60-90 ms |

- Steady per-rank copies: ~7 GB/node at albmap_75, ~25 GB/node at albmap_40 (48 ranks, 192 GB
  nodes). The setup transient (gathered A + CHOLMOD workspace, on every rank at once) is larger and
  was not measured separately (the script's process RSS includes Python's own assembly); it is
  measured in P0 and before R9.
- Pencil build at albmap_75: 8200 columns x 2 half-solves x 17 ms / 192 ranks ~ 1.5 s plus
  redistribution, against 288 s for the engine's F stage today (which also includes the
  Hessian-approximation applies). The measured factor was true LL^T (full-solve residual 1e-12).
  Solve timings came through a Python wrapper that did not use supernodal solves, so they are
  conservative.
- Single-vector cost per pencil apply (D18): Z^-1 and Z^-T, each an all-gather plus a full
  half-solve repeated on every rank: ~35 ms total at albmap_75, ~130-150 ms at albmap_40,
  independent of the node count.
- Basal node counts match ymir exactly at albmap_150/75; at albmap_50/40 they are ~4% below
  PLAN.md's figures (likely trees touching only at a corner or edge, which ymir keeps separate).
  Script and raw output: the maintainer's notes (not public).

---------------------------------------------------------------------------------------------

## 10. Risks and fallbacks

| Risk | Sign | Response |
|---|---|---|
| The old flag block silently overrides the law (arctan) | `[CONFIG]` mismatch | the job fails (section 7) |
| exp(m) lets beta reach extremes in a cold start; Stokes near-singular where beta ~ 0 over large areas | Stokes non-convergence, tiny line-search steps | step cap in m; else fall back to arctan (D6) |
| delta = 1e-8: REG's Krylov-multigrid solves near-singular in the constant mode | iterations near the 500 cap; non-converged solves | logged and counted per run (D19, log-and-report since 2026-09-25); if frequent: larger delta (e.g. 1e-7), or REG uses the Cholesky solve |
| H1's slower spectral decay: GLR rank saturates the 8200 cache; REG hits the CG cap more often | kept = ell; CG at cap | raise the cache; record REG behaviour; D9 retune |
| Latent Z/Z^T or permutation mix-up (non-symmetric Z never exercised) | V1 guard test | fix in the library first |
| LDL^T factor used as LL^T | `is_ll` assertion, V1 | force LL^T |
| Assembled A differs from ymir's matrix-free R, or delta wrong in the ini | V6 self-check, delta_eff, `[CONFIG]` | the run aborts |
| Setup memory transient with 48 simultaneous factorizations at albmap_40 | P0 / pre-R9 memory run | free A early; option (ii) |
| Redundant single-vector Z-solves flatten F2 strong scaling | Z-solve share (D18) | report separately; revisit only if large |
| Strategy thresholds tuned for the old configuration | pilot read-out | retune both arms (D9) |
| Automated L-curve rule picks a bad gamma | Nick's review of plot, beta, diagnostics | D22: the rule proposes, Nick decides |
| Plot scripts draw exp banks with the arctan law | V9 | law from the manifest |
| Timing comparisons across configurations (the exact prior solve makes pencil builds faster) | -- | compare within a configuration only; say so in the paper |

---------------------------------------------------------------------------------------------

## 11. Not decided here (for later)

- The paper's methods text on the thermal model (the cap, the corrected flux) and on the choice
  of H1 over the bilaplacian.
- Whether the bilaplacian results in `results/` appear in the paper (e.g. as a comparison) or stay
  as the internal record.
- Which old-configuration jobs still queued at the switch are kept (they compete for the same
  hours). To be discussed next, once this plan is final.
