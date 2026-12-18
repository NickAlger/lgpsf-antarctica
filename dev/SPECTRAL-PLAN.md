# SPECTRAL plan: condition-number estimates for the REG and LGPSF-pencil preconditioned Hessians

> **STATE 2026-10-05.**  The estimation of this plan is IMPLEMENTED (ymir's `--spectral` driver, in every
> tag since C; `results_h1exp/R6_spectra/run.sh`).  Changes to the runs it serves, decided by Nick on
> 2026-10-05 (PLAN.md F7 + T4, archive/WAVES-PLAN.md wave D):
> - **T4 at ONE MAP.**  Every kappa run uses the anchor MAP (the sweep's 1e-2 run), for gamma = 1e0, 1e-1,
>   1e-2, 1e-3 (`R6_spectra/table.sh`, 40 jobs); "at a converged MAP" in section 1 now holds at 1e-2
>   only.  Consequences for the estimates: (a) REG's spectrum scales exactly with gamma at a fixed field,
>   mu(gamma) - 1 = (gamma0 / gamma)(mu(gamma0) - 1), since the regularization is gamma R with R fixed;
>   the REG runs away from 1e-2 are a check of the driver.  (b) For gamma below 1e-2 the full Hessian
>   need not be positive definite at this field: by (a) it is indefinite at 1e-3 if any REG eigenvalue at
>   1e-2 lies below 0.9.  REG's "lambda_min taken as 1" (3.2) is then wrong, and REG's bottom is not
>   computed; the LGPSF pairs at the same (Hessian, gamma) resolve the bottom, so **a theta_min <= 0 in
>   any LGPSF pair flags the whole column of that Hessian, the REG entry included**.
> - **T4 and the PCG curves are on the Gauss-Newton Hessian only** (Nick, 2026-10-05, last): the full-Hessian
>   block of T4 is dropped, so (b) above no longer arises in the table (it stays true, and `table.sh`
>   with `HESSIANS="gn full"` would meet it); the full Hessian keeps its type-2 spectrum.  REG's tight
>   Lanczos run is done for the GN Hessian as well as the full one.
> - **R7 is redesigned** (section 10's open item): every type-2 spectrum, REG included, shows its 500
>   largest deviations from 1, from a tight Lanczos run with a cap of 800 steps, extendable in place.
>   The full REG spectrum is out of reach (about 15,000 eigenvalues above 2 at 1e-2); no count check.
> - **Nodes:** an LGPSF pair at gamma <= 1e-2 runs on 8 nodes (sketch ~23,000 to 48,000), the rest on 4.

Status (as written): **DRAFT v3, 2026-09-25**, after two rounds of independent review (math/code;
practice/campaign) and Nick's decisions. Nothing implemented. Goes into tag C, before the H1EXP
pilots (H1EXP-PLAN.md). This is a **bug fix** to the eigenvalue estimation: the planned figures
and tables (F7, T4 and the runs behind them in PLAN.md: pencil sizes, regularization parameters,
meshes, run structure) are unchanged; the only addition is reporting the top few eigenvalues.
No cost-saving restructuring of runs (decided 2026-09-25: avoid scope creep and couplings).

---------------------------------------------------------------------------------------------

## 1. Goal

For each (preconditioner P in {REG, pencil}) x (Hessian in {GN, full}) at a converged MAP,
estimate kappa(P^-1 H) as PLAN.md's T4/F7 require, at a few hundred Hessian matvecs per estimate.
The pencil is always the one built fresh at the MAP. Eigenvalue counts are not needed (the full
REG spectrum is R7's, section 10).

Expected (H u = lambda P u): REG: lambda_min ~ 1, lambda_max very large (the constant mode);
pencil: lambda_min ~0.1-0.5, lambda_max ~2-100, most eigenvalues within +-0.25 of 1.

---------------------------------------------------------------------------------------------

## 2. The bug being fixed (investigation 2026-09-25)

- `tools/spectra.py ritz` reports kappa = theta_max/theta_min for every row, including REG, whose
  Ritz theta_min does not converge (laptop: 1.82, 1.12, 1.03 at K = 20/40/60, bound 0.26): the REG
  kappa depended on K, not on the operator.
- REG's P^-1 in the spectral driver is an inexact GMRES + GAMG solve (rtol 1e-12, cap 500), while
  Lanczos in the P inner product assumes an exact, fixed P^-1; its weakest direction is the
  constant mode, which is REG's lambda_max.
- `--spectral slq` (R7's count check): colored probes, no reorthogonalization: invalid counts.
- Failed incremental solves are silent (`ant_state.c` ignores the failure return).
- Start vectors are colored (v0 = P^-1 b, b ~ N(0,I)); harmless for extremes (3.1), fatal for SLQ.

---------------------------------------------------------------------------------------------

## 3. Method

### 3.1 Plain Lanczos with full reorthogonalization; start vector unchanged

As implemented (P inner product, CGS2). Zero-anchoring builds the same Krylov subspace; a fixed
polynomial prefilter searches inside a Krylov subspace where Lanczos is already optimal for the
extremes: neither is used. The start vector stays colored (a logarithmic effect on the extremes).

### 3.2 REG (GN and full): lambda_min taken as 1; kappa = lambda_max / 1

- GN: lambda_min(Hr^-1 H_GN) >= 1 rigorously (H_GN - Hr = J^T W J >= 0; verified for the
  implemented operator; the driver asserts lm_mu == 0).
- Full: lambda_min is not computed; it is taken as 1. The rough, data-uninformed directions put
  lambda_min at most 1 + O(tiny), and a lambda_min below 1 would make the true kappa larger. So
  theta_max / 1 is (up to that tiny amount) a **lower bound on kappa**: the baseline is presented
  in its best light, which avoids an unfair advantage to the method. Captions say
  "lambda_min taken as 1".
- lambda_max: the top Ritz value, verified by the tight residual check (3.4).
- REG's P^-1 in spectral runs is the **exact CHOLMOD solve** of Hr (the H1EXP prior factor, built
  through the existing bridge, `lgh_prior_create_cholmod`, mode A_IS_R; seconds). Newton REG runs
  keep their Krylov-multigrid solve unchanged. A one-time check in the REG spectral run:
  R_lib v = gamma A v against ymir's regularization apply on random v (as the pencil self-check).

### 3.3 Pencil (GN and full): both ends

Lanczos, K ~ 100-150; kappa = theta_max / theta_min, a **lower bound on kappa** (Ritz values lie
inside the spectrum). The spectral driver requires `--pencil-zsolve 4` (exact CHOLMOD Z-solves, so
P^-1 is a fixed SPD operator) and asserts the preconditioner is the one inverted by
`lgh_glr_solve` (engine path taken, pencil not suspended, lm_mu == 0, no correction stage). The
pencil's P·u for the residual check comes from the Lanczos P-basis, never from `lgh_glr_apply`
(which uses the raw, possibly indefinite fit). A theta_min <= 0 on the full Hessian is flagged,
not reported.

### 3.4 Residual check and stopping rule

- At checkpoints, the free Ritz bounds decide when to stop: the run stops (before its
  `--spectral-steps` cap) once theta_max, theta_min (pencil only) and the second value from each
  reported end have bounds below max(1% of |theta - 1|, 1e-3).
- Then the tight check: re-apply H at the tight tolerance (inc-rtol 1e-11) to those Ritz vectors
  and log the Rayleigh quotient and the true residual ||H u - theta P u||_{P^-1} / ||u||_P
  (`[SPEC-CERT]`; ~4-7 tight matvecs + as many P^-1 applies, exact and cheap for both P). The
  reported values are these Rayleigh quotients; the residual is the reported uncertainty
  ("some eigenvalue lies within r"; it does not prove the value is the extreme one, which is what
  validation S2 tests).
- If the tight residual stays above the rule across an extension (floor set by the loose
  tolerance), that case is rerun at a tighter spectral tolerance (recorded per segment).
- Directory names carry no K, so extensions resume in place (checkpoint/restart).

### 3.5 Top eigenvalues and the constant mode (the addition)

- Report the top ~5 Ritz values of every run.
- Identify REG's constant mode by rho_i = u_i^T A u_i / (delta u_i^T M_L u_i): rho = 1 for the
  constant (K 1 = 0); the next mode has rho ~ mu_2(K, M_L) / delta ~ 60-90 on the continent.
  Also log the M-weighted cosine with the constant.
- RQ(1) = 1 + 1^T Hd 1 / (gamma delta 1^T M_L 1) (one matvec): a lower bound on lambda_max,
  expected to match the constant-mode eigenvalue.
- Connected components: all four T5 basal meshes are a single edge-connected component (checked
  2026-09-25 from the .p8c files), so there is one constant mode. The driver checks the component
  count once per mesh and reports if it is ever not 1.
- kappa_0 (all modes) and kappa_1 (the constant/top outlier removed for REG; the most extreme mode
  at each end removed for the pencil), for every row; state that REG's top mode is set by delta
  and scales like 1/(gamma delta).

---------------------------------------------------------------------------------------------

## 4. Incremental tolerance

Spectral runs use inc-rtol 1e-4 (`--spectral-inc-rtol`, decided 2026-09-25 from prior continental
experience), applied in `--spectral lanczos` only (pcg refuses it, so R8's curves have no
artificial floor), saved and restored inside the driver; it does not reach the pencil build (its
probes use their own tolerance) or the state/adjoint solves. The tight check (3.4) runs at the
ini's inc-rtol (1e-11). No separate tolerance gate.

---------------------------------------------------------------------------------------------

## 5. Solver failures: log and report, do not abort

The effective Krylov cap for every Stokes solve is 1000 (`-stokes_ksp_max_it` in the PETSc options
overrides the ini's `inc-maxiter 300` / `adjoint-maxiter 300`, which are dead; `-stokes_ksp_rtol`
is not set, so the rtol options take effect). The cap is a parameter of the method. Incremental
solves that hit it are logged in `ismip_misfit_hessian` (count, Krylov iterations, reached relative
residual, which is free: `ismip_solve_newton_step` overwrites rhs with the residual), summarised
per run (`[SPEC-SOLVES]`, and the same for Newton runs), and surfaced by `spectra.py` next to every
T4 entry. H1EXP D19 is changed to the same policy for REG inner solves in Newton runs (logged, no
abort). (Spectral REG runs use CHOLMOD, 3.2, so they have no inner Krylov solve.)

---------------------------------------------------------------------------------------------

## 6. Code changes

ymir-uqice (`example/antarctica`, branch h1exp, tag C):
1. `--spectral-inc-rtol` (section 4).
2. REG spectral runs: build the CHOLMOD prior and use it for P^-1 (3.2), with the R-consistency
   check.
3. Pencil spectral runs: require `--pencil-zsolve 4`; the four asserts of 3.3; lm_mu == 0 for all
   spectral runs.
4. Ritz vectors for the reported extremes (V_k is kept for reorthogonalization); log theta, bound,
   rho, cosine (`[SPEC-RITZ]`); RQ(1) (`[SPEC-DC]`); the component count (once per mesh).
5. In-job stopping at checkpoints and the tight check (3.4, `[SPEC-STOP]`, `[SPEC-CERT]`).
6. `--spectral slq` aborts with a message (colored probes give biased counts).
7. Solver-failure logging (section 5) in `ismip_misfit_hessian`; D19 changed to log-and-report.
8. New ini header: one line noting that `inc-maxiter` / `adjoint-maxiter` are overridden by
   `-stokes_ksp_max_it`.
9. End-of-run: `[SPEC-KAPPA]` (kappa_0, kappa_1, labels), orthogonality drift, tolerances used; one
   fixed success marker `[SPEC] done`. `state.txt` gains gamma, the tolerance per segment, the MAP
   beta path and hash, and a format version.
lgpsf-antarctica:
10. `tools/spectra.py`: the kappa rules (3.2, 3.3, 3.5), labels ("lower bound on kappa";
    "lambda_min taken as 1" for REG), the tight Rayleigh quotients and residuals, solver-failure
    totals; refuses directories without the new format version (no mixing with old numbers).
11. `results_h1exp/R6_spectra/run.sh`: copy of the old script adapted (gamma via `--reg-alpha` on
    the command line, DEFBETA from results_h1exp, no K in directory names, success by `[SPEC] done`,
    the h1exp config/environment checks on each segment's own log, `--spectral-inc-rtol 1e-4`,
    updated `lga_require_flags`).
12. PLAN.md: F7/T4 text per this plan (labels, kappa_0/kappa_1, top eigenvalues, REG lambda_min
    taken as 1, loose tolerance for the kappa runs with R6a/R7/R8 tight, theta_min <= 0 flagged,
    alpha -> gamma, R6b's MAPs from the H1EXP sweep); R7 loses its SLQ check (section 10).
    H1EXP-PLAN.md: D19 text updated.

---------------------------------------------------------------------------------------------

## 7. Budget

As planned in PLAN.md (four pencil sizes x 2 Hessians, plus REG x 2, per MAP): REG ~40-60 matvecs
each, pencil ~100-150 each, plus the pencil builds as today, plus ~4-7 tight matvecs per run for the
check; at inc-rtol 1e-4. Written into PLAN.md's run table after the pilot.

---------------------------------------------------------------------------------------------

## 8. Validation (laptop, before tag C)

| Step | Test | Pass |
|---|---|---|
| S1 | Dense reference on the smallest Pine Island mesh (1504 cells, ~6.6k basal dofs) at a converged new-configuration MAP (needs that MAP and a gamma for PIG): assemble H_GN and H_full by applying them to unit vectors (tight tolerance, ~13k applies, ~12-24 h), Hr from A, the pencil P from its solve operator (P^-1 applied to unit vectors, cheap); symmetrize H and report its asymmetry | exact spectra |
| S2 | Short runs vs S1 | Rayleigh quotients within their residuals of the exact extremes; the extremes found are the true extremes (Lanczos did not miss the bottom); REG theta_max/1 <= exact kappa; lambda_min(Hr^-1 P) >= 1 on the dense matrices (P >= Hr) |
| S3 | Constant mode | rho ~ 1 for REG's top mode; RQ(1) matches it; next mode rho >> 1 |
| S4 | Asserts (lm_mu, zsolve 4, pencil path/suspension/correction) and `--spectral slq` abort | as stated |
| S5 | Solver-failure logging: a run with a low `-stokes_ksp_max_it` (and a low `-stiff_face_ksp_max_it` for a Newton REG run) logs the failures and completes | logged, completes |
| S6 | Stopping rule and restart: a run that stops early by the rule; a run extended past its cap resumes in the same directory | as stated |
| S7 | Old configuration unaffected: golden gate as H1EXP V2 | as V2 |

---------------------------------------------------------------------------------------------

## 9. Risks

| Risk | Response |
|---|---|
| A reported extreme not converged at the cap | stopping rule; extend in place |
| The loose tolerance distorts an extreme | the tight check flags it (residual); rerun that case tighter |
| Lanczos misses an extreme (e.g. the pencil bottom) | S2 on the dense reference; the residual check alone cannot detect it |
| rho classification ambiguous | rho and cosine reported for every top mode; kappa_1 removes by rule, shown next to kappa_0 |
| lambda_min(REG-full) noticeably below 1 | then the reported REG kappa understates the truth, i.e. favours the baseline; stated in the caption |

---------------------------------------------------------------------------------------------

## 10. Out of scope / deferred

- R7 (full REG spectrum): its SLQ count check was invalid and is disabled with SLQ; whether R7 in
  the new configuration gets an independent check is decided when R7 is redesigned.
- R8 (PCG curves) unchanged, at tight tolerance.
- Cost-saving restructurings (shared pencil builds across Hessians, taking T4 columns from R6a):
  not done.
