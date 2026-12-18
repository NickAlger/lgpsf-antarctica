# environment/README.md as of 2026-10-13 (archived 2026-10-22): the build notes and tag list A..H

The scripts it names (05, 08, 25, 40-58, 60-73, 75-76) are in `environment/archive/`; the current README is `environment/README.md`.

# environment/ -- building and running on TACC Stampede3

The scripts here are the ones used on Stampede3 (SKX nodes: 48 cores, 192 GB; queue `skx`,
48 h, 256 nodes max), copied verbatim from the campaign that preceded the paper.  They are
TACC-specific (module names, `$WORK`, `idev`) and are the record of how the binary was
built; a re-runner on another machine adapts them.

    01_clone_ymir_LOGIN_NODE.sh          clone ymir-uqice (private; access on request)
    03_clone_petsc_LOGIN_NODE.sh         PETSc 3.21 source
    04_build_petsc_IDEV.sh               PETSc configure + build (MPICH-free, Intel MPI)
    31_petsc_reconfigure_hypre_IDEV.sh   + hypre (needed: lgpsf-hessian's prior multigrid)
    05_build_antarctica_IDEV.sh          ymir + example/antarctica with the lgpsf bridge
    25_pull_rebuild_fitwall_and_threads_ab_IDEV.sh   the rebuild used since 2026-09-07
    08_golden_smoke_test.slurm           the smoke test (pinned flags, expected numbers inside)

Tags: the paper's runs are made from ONE tag on each of ymir-uqice, lgpsf, lgpsf-hessian and
ellipsoid_tree, recorded in every run's manifest.
- `paper-det-A` (2026-09-18, "solver frozen"): ymir-uqice `c52a569f` (branch psf-hessian),
  lgpsf `9be5af7`, lgpsf-hessian `904439b`, ellipsoid_tree `b96414c`.  The Newton runs
  R1 / R2 / R3 / R5 are made from it.  The smoke reference `smoke/n1_reference_2026-09-17`
  is at ymir `bbb4bc3a`; the two later commits (`6c22da52`, `c52a569f`) do not touch the
  pencil path it exercises.
- `paper-det-B` (2026-09-22, "drivers"): ymir-uqice `640c264f` (branch psf-hessian: the
  I4 spectral hook with the lanczos / pcg / slq modes `63c0011f`, the I6 timing mode
  `2a496c83`, the I3 dump `85925d45`, the I7 impulse `640c264f`); lgpsf `9be5af7`,
  lgpsf-hessian `f5c575c
a0f31c0` (RE-POINTED 2026-09-22 before any tag B build existed: the fit dump
  v6 writes the mode table per rank, a dump-only change inert without LGH_FIT_DUMP; tag A
  stays at `904439b`), ellipsoid_tree `b96414c` (unchanged).  The post-processing runs (I3, I7, R6-R8, R10) are made from it.  The solver
  path is identical to A by construction and by measurement: the golden PIG smoke run on
  this binary matches `smoke/n1_reference_2026-09-17` to the digit apart from wall-clock
  lines; the reference is refreshed as `smoke/n1_reference_2026-09-22`.
- `paper-det-C` (2026-09-26, the H1EXP configuration): ymir-uqice `7f197cc8` (branch `h1exp`:
  heat-flux scale, -9999 fill, `[CONFIG]`, the CHOLMOD pencil prior `--pencil-zsolve 4`, the
  spectral fixes), lgpsf-hessian `a5b92b7` (CHOLMOD prior), lgpsf / ellipsoid_tree unchanged.
  Bring-up 40-42; worktrees `-C`.  Wave A (A1, A2, A3) ran on it.
- `paper-det-D` (2026-09-28): ymir `7ecb4c63`, lgpsf-hessian `aec8b7e` (CHOLMOD tiling, the
  adaptive sketch, the GLR time breakdown, B save/load).  Bring-up 43-45; DEV1 ran on it.
- `paper-det-E` (2026-09-29): ymir `750e22d6`, lgpsf-hessian `cc7930e` (the balanced / blocked
  sparse matvec).  Bring-up 46-48; DEV2 and the first A4 ran on it.
- `paper-det-F` (2026-09-30): ymir `1a789a93` (the adjoint solve's tolerance is no longer loosened
  on a warm start: `ismip_solve_adjoint`), lgpsf-hessian `ac89624` (the extension border formed in
  128-column panels instead of one replicated ell2 x k_new block).  Bring-up 49-51; worktrees `-F`;
  the paper's runs from the gate rerun onward.  The golden n = 1 smoke reference is refreshed as
  `smoke/n1_reference_2026-09-30` (the adjoint solves now take more Krylov iterations, so the
  fingerprint differs from tag B's by design).
- `paper-det-G` (2026-10-03): ymir `7d48212c` (`example/antarctica` only: the a-priori ellipsoid
  options `--apriori-ratio` / `--apriori-fallback`, the calibration convention (plain c^2), the ladder
  cap `--pencil-wedge-ellmax`, the selected surrogate kernel only, the `[CONFIG]` fields), lgpsf
  `72d1c3b` (one-sided Jacobi for every SVD: Eigen 3.4.0's BDCSVD aborted on the uncapped ladder's
  rank-deficient folds), lgpsf-hessian `ac89624` and ellipsoid_tree `b96414c` unchanged (tagged too).
  The paper's configuration: no flow stretch, a = 2 H eta with the surrogate's second moment as is,
  isotropic fallback, window 3.5 sigma, no angular cap (`results_h1exp/common/flags.sh`).  Bring-up
  53-55; worktrees `ymir-uqice-G`, `lgpsf-G` (lgpsf-hessian-F serves).  Wave B ran on it (2026-10-04 / 05) and
  waves C and D run on it
  (tag F's wave B jobs were cancelled in the queue; its records are the `*_tagF` directories).  The
  golden references are refreshed (`smoke/n1_reference_2026-10-03`, `G0_gate/golden_tagG_n4.fp`,
  `cholmod_laptop_n4.ref`): the fit changes at round-off with the SVD, and the ninth-mesh run with the
  new a-priori ellipsoids.
- **`paper-det-H` (2026-10-11, THE TABLE; the campaign of `CAMPAIGN-PLAN-2026-10-10.md` on albmap_40):** ymir
  `8d0f2efd` (`h1exp`, `example/antarctica` only: the row-fit options `--pencil-ladder-table`,
  `--pencil-ladder-patience`, `--pencil-apriori-mean`, `--pencil-k-step`, `--pencil-tau-assemble`,
  `--pencil-frame-floor` / `-ceiling`, `--pencil-reject-inadmissible`, the `[PENCIL-TABLE]` line and the
  `[CONFIG]` fields; every option off by default = tag G), lgpsf `fef583e` (`LadderScope::Table` and
  `PerGuess`, `fit_operator(..., mu_prior)`, containment counting the centre's displacement, the frame
  floor at each guess's own centre, `reject_inadmissible`), lgpsf-hessian `534f3b4` (`ladder_table`,
  `ladder_patience`, `k_step`, `ladder_per_guess`, `lgh_fit_set_prior_center`, `rows_guess_skipped`),
  ellipsoid_tree `b96414c` (unchanged, tagged too).  The same commits R11 (the validation run of
  2026-10-10) was built from as the `-R` worktrees (environment/56-58).  The paper's configuration is
  `results_h1exp/common/flags.sh` `FLAGS_PENCIL` at this tag: window 4 sigma, assembly cut 4 sigma,
  coarsening above 250 points at eps 0.3, probe rungs in steps of 15, the table with the a-priori guess at
  the surrogate mean and circles h / sigma / 3 sigma, floor 0.3 quadrature spacings, no ceiling.
  Bring-up 60-62; worktrees `ymir-uqice-H`, `lgpsf-H`, `lgpsf-hessian-H`.  The gate references are
  refreshed (`G0_gate/golden_tagH_n4.fp`, `cholmod_laptop_n4.ref`; tag G's kept as `cholmod_laptop_n4_tagG.ref`).
  Production mesh albmap_40 (1,190,403 basal nodes) on 24 nodes / 1152 ranks for the Newton runs (REG: 12
  nodes); the albmap_75 runs of tags A-G are the record (`*_tagG` directories after `retire_tagG.sh`).
- **Heads after `paper-det-G` (2026-10-04; NOT a paper tag, nothing on Stampede3 is built from them):**
  ymir h1exp `3eaf64d6` (`--pencil-frame-ceiling`, `--pencil-frame-floor`, both off by default; a
  `[PENCIL-CLAMP]` line; two more `[CONFIG]` fields), lgpsf-hessian `aeb26ab` (the two options passed
  through, off by default; `rows_clamped` in the report; the lgpsf pin moved to `f7478df`), lgpsf
  `f7478df` (the row fit's frame bounds, ON by default in lgpsf itself; `assemble_sparse` keeps a row's
  smooth part and spike together).  With the options off such a binary is tag G within run-to-run noise
  (checked on the ninth mesh), except in a build that hits a non-finite fitted covariance, where the new
  assembly keeps the row's cancelling pair whole.  The laptop solver is built from these heads.  If a
  later paper tag is cut from them, add `pencil-frame-ceiling=0 pencil-frame-floor=0` (or the chosen
  values) to `lga_check_config` in `results_h1exp/common/env.sh`.
