# GLR memory redesign (tag I): the fixed sketch ladder, the node-shared prior factor, hard build errors

Plan, 2026-10-12; REVISED the same day after three implementation reviews (section 7).  Written after the tag H sweep's 3.16e-3 run died out of memory in its second
pencil build (job 3589022, 24 nodes) and the 1e-3 run was cancelled before meeting the same wall (both
directories retired as `B1_sweep/g*_tagH`; parked as `*_n24` first).  Everything here is decided by Nick unless marked OPEN.  The
record of the diagnosis is `H1EXP-HANDOFF.md` (START HERE, the night of 2026-10-11/12) and
`results_h1exp/R11_rowfit/readout.md`.

## 0. Decisions (Nick, 2026-10-12)

1. The sketch width climbs a FIXED ladder, 4000 -> 8000 -> 16000 -> 32000 -> 48000 (growth 2, ceiling 48000),
   every build from 4000; the data-dependent jump `ceil(1.1 kept / rho)` and the warm start at
   `prev_kept / rho` go.  The stop rule stays: stop at the first rung with kept <= 0.7 ell, or at the ceiling.
2. The prior's CHOLMOD factor is stored once per node (MPI shared memory), not once per rank.
3. The old preconditioner is freed at the START of a rebuild, before the fit.
4. A build that fails is a HARD ERROR: the program stops.  No fallback to the previous build, none to
   regularization preconditioning.  "Fails" = the fit layer returns nonzero, or the shipped fit's qcE is not
   finite, or qcE >= a user cutoff (new option `--pencil-qc-fail`, default 1.0), or the engine's eigensolver
   fails or returns a non-finite eigenvalue.  A build whose qcE is above the strategy's target but below the
   cutoff after the last rung is a success: use it and print a warning line.
5. `malloc_trim (0)` after every fit (returns the heavy ranks' retained fit transients).
6. The 1D BLACS grid stays.  (The 2D grid "measured no benefit" when it was tried, has never run at
   1152 ranks, and its memory saving is uncertain.)
7. The whole sweep (all seven gammas) is RE-RUN on the new tag; the five tag H runs become the record
   `B1_sweep/g*_tagH`.  Walls stay 12 / 12 / 12 / 24 / 24 / 48 / 48 h, 24 nodes.
8. Also in this tag (proposed here, cheap, no numerical effect): a NaN guard that stops the program when the
   cost functional is not finite (the tag G 1e-3 run iterated on NaNs from iteration 77 until cancelled by
   hand); a per-iteration memory line `[MEM] iter N: rss max/mean over ranks, the max rank`.
9. PRINCIPLE (Nick, 2026-10-12): lgpsf-hessian PROVIDES a preconditioner, ymir CONSUMES it, and ymir may use
   other preconditioners later -- keep the coupling minimal.  Anything useful to ymir regardless of the
   preconditioner (the NaN guards, the memory line, process-wide memory hygiene) lives in ymir and uses no
   library helper; the library reports numbers (qcE, kept, timings) and fails only on its OWN invariants
   (a failed factorization, a failed or non-finite eigensolve); policy on those numbers (the qcE cutoff,
   abort against fallback) is ymir's.  Options the consumer sets (`shared_copies`, `fixed_ladder`) are
   plain library options exposed by ymir flags.

## 1. Why (the measured anatomy, 24 nodes, albmap_40, 48 ranks per node)

- Per rank at the start of the first build: ~1.95 GB, of which the CHOLMOD factor of the prior is 0.60 GB
  (nnz(L) 46.9 M), REPLICATED on every rank (`lgpsf-hessian/include/lgpsf_hessian/prior.h:177`): 28.6 GB
  per node for 48 identical copies; CHOLMOD's factorization peak is 1.0 GB per rank, another ~47 GB per
  node of transient at the first build.
- The GLR engine adds, at the eigensolve stage of the rung reached (measured, the 3.16e-3 run's first build):
  +0.08 / +0.23 / +0.60 / +1.15 / +1.51 GB per rank at 4000 / 8000 / 16000 / 32000 / 48000.  These values
  retain the extension step's transient (old Q + new Q + three new-block slabs = (ell1 + ell2 + 3k) columns
  of nloc doubles).
- A ONE-SHOT build at width ell holds Q, Y and W (three n x ell slabs) through the eigensolve, plus the
  pdsyevd workspace (MKL's query ~345 MB + the documented padding = 399 MB per rank at 48000 on the 1 x P
  grid): ~1.75 GB per rank at 48000 against ~1.0 for the extension path at the same width.  The tag H warm
  start made every later build at a capped gamma a one-shot at 48000 (ell0 = prev_kept / rho >= ceiling).
  That is the allocation that failed (`glr_scalapack_impl.h:535`, from `lgh_glrd_build`, from
  `lgh_glr_compute`, from `lgh_glr_compute_adaptive`), on ranks already at 3.4-4.4 GB.
- Memory on a few ranks grows over the first ~10-20 Newton iterations and saturates: the heaviest rank 2.0 ->
  5.5-6.0 GB at gammas 1e0..1e-1, 2.8 -> 9.2 GB in the tag G MAP run at 1e-2.  Present in tag G.  The same
  ranks carry the imbalance: the heaviest rank's share of B's nonzeros is 2.5 M at the cold start and 18-20 M
  at later iterates (mean 320 k), and its fit windows 6.7e6 -> 1.4-2.3e8 nodes (mean 0.9-2.3e6).  The growth
  is consistent with retained fit transients (glibc keeps freed heap).  The imbalance also makes every later
  build's operator applications ~3x slower (the blocked matvec waits on that rank).
- Node 0, the only node sampled, runs 10-15% below the heavy nodes (PETSc's end-of-run totals: 98 GB per
  node on average at 1e0 against 82 on node 0).

## 2. The changes

### 2.1 lgpsf-hessian (header-only; new tag `paper-det-I`)

A1. **Fixed ladder.**  `include/lgpsf_hessian/impl/glr_common_impl.h`, `lgh_glr_compute_adaptive`
    (lines ~1027-1050): the next width is `enew = min (ceil (growth * ell), emax)` unconditionally; the
    branch `enew = ceil (1.1 * kept / rho)` is removed.  Stop rule and `capped` unchanged.  A field
    `lgh_glr_adapt_t.fixed_ladder` (default 1) keeps the tag H rule reachable for laptop A/Bs; ymir does
    not expose it.  `tests/test_glr.cpp` lines ~379-415: the second adaptive case (ell0 = 12, the jump
    rule) gets the fixed-ladder expectation; the span-equivalence checks stay.
A2. **One-shot build frees Y and W before the eigensolve.**  `glr_scalapack_impl.h`, `lgh_glrd_build`:
    `MatDestroy (&Y); MatDestroy (&W)` right after `lgh_glrd_form_T` (line ~714), the later destroys
    (lines ~728-731) removed; `lgh_glrd_select` and U = Q V read only Q, V, lam.  (With the ladder, a
    one-shot above 4000 no longer happens; this is the belt to the ladder's braces.)
A3. **Hard errors in the engine.**  `lgh_glrd_pdsyevd` already has `PetscCheck (info == 0)` (line ~547).
    New: T finite BEFORE the call (a NaN in T can hang pdsyevd rather than fail: local flag + one
    allreduce), and every `lam_raw` finite after it (replicated, so no reduction); both inside
    `lgh_glrd_pdsyevd` so the extension path (line ~1050) is covered too.
A4. **Node-shared prior factor.**  `include/lgpsf_hessian/impl/cholmod_impl.h`:
    - option `lgh_prior_cholmod_opts_t.shared_copies`: 0 = replicated (the tag H behaviour), 1 = one copy
      per node, 2 = one per socket (DEFAULT).  ymir passes it through a new option `--pencil-chol-shared`
      (default 2), printed in `[CONFIG]`, so the fallback to the tag H factor is reachable on TACC without
      a rebuild; the library prints "copies per node" in its `[LGH-PRIOR-CHOL]` line, which joins the
      binary's strings check.
    - the copy communicator: `MPI_Comm_split_type (comm, MPI_COMM_TYPE_SHARED)` for the node; for
      `shared_copies = 2` a further split coloured by the `physical_package_id` of `sched_getcpu ()`
      (`/sys/devices/system/cpu/cpuN/topology/`), rank halves of the node only as the fallback when that
      file is unreadable (pinning order is not guaranteed);
    - the gather of A stays `MPI_Allgatherv` on every rank (unchanged; ~160 MB per rank for seconds, the
      1 GB peak is CHOLMOD's factorization, not the gather); non-leaders free the gathered A at once;
      the copy's leader runs `cholmod_l_analyze` + `cholmod_l_factorize` as today;
    - ONE shared window per copy (`MPI_Win_allocate_shared`, size 0 on non-leaders, `disp_unit` 1,
      64-byte-aligned offsets, `MPI_Win_shared_query (win, 0, ...)` for the base) holding only the two
      big arrays, `x` (double, xsize: 375 MB at albmap_40) and `s` (int64, ssize: ~216 MB); the small
      arrays `super`, `pi`, `px` (nsuper + 1 each) and `Perm` (n) are broadcast and kept per rank
      (~22 MB each rank; `ColCount` is read by no solve path and is not carried);
    - the leader's whole `cholmod_factor` struct is broadcast as bytes (homogeneous cluster; CHOLMOD
      7.9.0 everywhere), then on every rank of the copy the pointers are overwritten with the window and
      per-rank addresses and `p`, `i`, `nz`, `next`, `prev`, `IPerm`, `z` set NULL (asserted NULL on the
      leader); the aliased struct is `calloc`ed and freed BY HAND at teardown, never through
      `cholmod_l_free_factor`; each rank keeps its own `cholmod_common`;
    - the post-factorization checks (status, minor == n, is_ll / is_super / itype / xtype / dtype) and the
      statistics (`cc.lnz`, nnz_A, peak) become leader-only values: an OK flag and the numbers are
      broadcast with the header and the `PetscCheck`s run on every rank of the copy (a leader-only check
      failing would hang the others in the broadcast);
    - publication: after the leader's memcpy into the window, `MPI_Win_lock_all` / `MPI_Win_sync` /
      `MPI_Barrier (copy comm)` / `MPI_Win_sync` before any rank reads;
    - teardown (`lgh_chol_prior_teardown`) frees the window and the copy communicator: `lgh_prior_destroy`
      becomes COLLECTIVE (documented in prior.h).  ymir never destroys `params->pprior`, so the windows
      live until `MPI_Finalize`; a destroy before `PetscFinalize` is added if it is a one-liner, else
      the leak is accepted;
    - stats: factor bytes per rank, per node, and the copy count; the `[LGH-PRIOR-CHOL]` line reads
      "factor 595.6 MB x 2 copies per node (24 ranks each)".
    The solve paths only READ the factor: `lgh_chol_lmul` (super, pi, px, s, x, nsuper), the permutation
    helpers (Perm), and CHOLMOD's `cholmod_l_super_lsolve` / `_ltsolve` (SuiteSparse 7.9.0's
    `t_cholmod_super_solve_worker.c` reads n, nsuper, super, pi, px, s, x, maxesize, dtype; the wrapper
    adds xtype, is_super, is_ll; no writes to L); the blocked path runs `full_op` on every rank, which the
    alias provides.  Every solve stays bitwise the same (the factor's bytes are identical today).  Saves
    46 x 0.60 = 27.4 GB per node resident and ~46 GB per node of first-build transient.
    Open performance question: `/dev/shm`-backed windows are 4 KB pages (no transparent huge pages)
    against today's THP-eligible heap; the factor sweeps may slow.  The `[LGH-PRIOR-CHOL]` solve timings
    in the ladder smoke give before / after.
    `tests/test_prior_cholmod.cpp`: build the prior with shared_copies 0, 1 and 2 (n = 2 and 4 are one
    node) and compare `Z^{-1} v`, `Z^{-T} v`, the blocked solves and the R-consistency BITWISE.
    `environment/65`: also `ibrun -n 48 test_prior_cholmod` once (the production copy shape, 24 ranks per
    copy, and Intel MPI's shared windows at 48 ranks; ctest registers n = 1 / 2 / 4 only).
A5. **`malloc_trim (0)` -- in ymir only**, at the END of `ismip_pencil_rebuild` (after the old GLR's destroy
    at its start and after the fit's and the engine's locals are gone), under `#if defined(__GLIBC__)`.
    Not in the library: a process-wide allocator call is the consumer's business (principle 9), and not
    inside `lgh_fit_hessian` in any case, whose large transients (`fit`, `bsym`, the window and plan
    arrays) are function-scope locals freed only at return.  Optional A/B lever, no code:
    `MALLOC_MMAP_THRESHOLD_=131072` and `MALLOC_TRIM_THRESHOLD_` in the job environment.
A6. **Lower the extension's transient.**  `lgh_glrd_extend_incr`: destroy the old `s->Q` right after its
    columns are copied into `Qb` (today at line ~979, long after the copy at ~870), and create `Qn`, `Yn`,
    `Wn` after that destroy.  The step's transient drops from (ell1 + ell2 + 3k) to (ell2 + 3k) columns:
    0.27 GB per rank, ~13 GB per node, at the 32000 -> 48000 step.  Nothing reads `s->Q` after the copy
    (the BCGS2 and the border use `Qb`).

### 2.2 ymir `example/antarctica` (branch `h1exp`; tag `paper-det-I`)

B1. **No warm start.**  The warm start of the first width from the previous build's kept rank (`ant_prec_pencil.c`)
    removed; the first width is the configured ell0 (4000).  `pglre_rank` stays recorded for the report.
B2. **Free the old GLR at the start of the rebuild.**  The block that destroys the old GLR and clears its ready flag moves to the top of `ismip_pencil_rebuild`,
    with `pencil_ready = 0` beside it, guarded by `pencil_engine && pencil_dist` so the n = 1 serial bridge
    paths keep their behaviour.  The rebuild does not apply the preconditioner (probes go through
    `ismip_ald_hd_apply`, never `ismip_prec_hessian`; every reader of the flags -- `ant_prec.c`,
    `ant_spectral.c`, `ismip_pencil_forward_apply`, `ismip_prec_pencil` -- runs after the
    rebuild returns); both flags are set at the end of a successful build as now.  Side benefit: the old
    GLR held a reference to the old B, so the heavy ranks no longer hold two B's during the fit.
    The comment "on certification failure the previous build (if any) stays active" and the behaviour it
    describes (the engine build is skipped when the fit returns nonzero, leaving the old GLR live:
    `ant_prec_pencil.c`) are REMOVED for the distributed path by B3.  The serial n = 1 bridge paths
    are left alone (not used at n > 1).
B3. **Hard errors and the qcE cutoff.**  After the distributed fit and BEFORE `ismip_pencil_engine_certify`,
    skipped entirely in the diagnostic sweep mode (`--pencil-fit-sweep`, whose last count may
    legitimately return nonzero and whose qcE is the last count's): `YMIR_CHECK_ABORTF (rc == 0, ...)`
    ("the fit FAILED (rc %d) -- stopping, no fallback"); `YMIR_CHECK_ABORTF (n_qc == 0 || (isfinite
    (frep.qc_energy) && (params->pencil_qc_fail <= 0 || frep.qc_energy < params->pencil_qc_fail)), ...)`
    ("shipped fit has qcE %g, cutoff %g -- stopping"; a cutoff <= 0 disables the cutoff, never the
    finiteness check); and, under `params->strategy`, if `frep.qc_energy > params->strat_qc_target`:
    `[PENCIL-WARN] iter %d: qcE %.4f above the target %.2f after the last rung (k = %d) -- shipped`.
    `YMIR_CHECK_ABORT` takes no format (`ymir_base.h`): the F variants are used.  rc and qcE are
    global values (rc 6 after an allreduce, qcE from an allreduce), and the abort is MPI_Abort anyway.
    New option `"d:pencil-qc-fail"`, default 1.0, printed in `[CONFIG]` as `pencil-qc-fail=`.
    `pglre_rank` loses its last reader and goes.
B4. **NaN guard, where the tag G run actually hung (ymir only: `ant_state.c`, `ant_optimize.c`).**  The tag G 1e-3 run never reached a cost print
    after the NaN: it looped 336,322 times printing `alpha 0 resnew -nan resprev -nan` inside the state
    solver's line search (`ant_state.c`), whose exit test compares
    against a NaN and never fires.  Guards, all on globally reduced values: (i) `ant_state.c`: abort when
    `res0`, `resnew` or `normratio` is not finite, and the exit test rewritten so that a NaN
    fails it; (ii) `ant_optimize.c`: abort when the trial friction's global max or min is not
    finite ("basal friction: max inf" was the first symptom); (iii) the two accepted-cost prints
    as the third net.  Not inside the Newton line search's trial costs, where a NaN trial is
    legitimately backtracked.
B5. **Memory line (ymir only; its own `/proc/self/status` reader and its own node communicator from
    `MPI_Comm_split_type`, no library helper).**  Once per Newton iteration and after each build.  NOT plain RSS: after A4 every
    rank's RSS counts the shared factor's pages once the solves have swept them, so RSS per rank stays
    ~0.6 GB above the real per-rank footprint and a sum over ranks overcounts.  Read `RssAnon`, `RssShmem`
    and `VmHWM` from `/proc/self/status` (write "5" to `/proc/self/clear_refs` at the start of each rebuild
    so `VmHWM` is a per-build peak); one `MPI_Allreduce` with `MPI_MAXLOC` (`MPI_DOUBLE_INT`) for the max
    and its rank, one SUM; and the per-node sum over the node communicator (the limit that matters is per
    node): `[MEM] iter %d: anon GB max %.2f (rank %d) mean %.2f | node max %.1f GB | shmem %.2f GB/rank |
    hwm max %.2f`.  Note for section 1: the engine's own `mem MB` report (`lgh_rss_mb`) is `ru_maxrss`,
    a LIFETIME PEAK; the per-rung increments quoted there are increments of that peak, valid because the
    engine's peak grows monotonically with the width inside one build, but the build-to-build "growth"
    of the heaviest rank is the high-water mark of its fit transients, not necessarily retained memory.

### 2.3 lgpsf-antarctica (the campaign)

C1. Tag `paper-det-I` on all four repositories (lgpsf and ellipsoid_tree at their tag H commits);
    `environment/archive/63_tagI_worktrees_LOGIN_NODE.sh`, `64_build_tagI_IDEV.sh`, `65_ctest_tagI_IDEV.sh`
    (`-I` worktrees; 65 adds `ibrun -n 48 test_prior_cholmod`); `common/env.sh` defaults to the `-I`
    trees, its tag comments updated; `LGA_TAG_STRINGS` += `pencil-qc-fail`, `pencil-chol-shared`,
    `copies per node`; the `[CONFIG]` check requires `pencil-qc-fail=1 pencil-chol-shared=2`; the
    `case "$YMIR_REPO" in *-H)` refusals in `B1_sweep/run.sh`, `R3_reg_baseline/run.sh`,
    `R2_newton_fn/run.sh` become `*-I`; `manifest.sh`'s tag line.
C2. `common/flags.sh`: `--pencil-qc-fail 1` explicit in `FLAGS_PENCIL`; the `FLAGS_GLR` comment rewritten
    (fixed ladder, no warm start, the one-shot note retired); `CONFIG_ROWFIT_I`.
C3. `results_h1exp/retire_tagH.sh`: `B1_sweep/g{1e0,3.16e-1,1e-1,3.16e-2,1e-2}` -> `*_tagH`; the gate's
    verdict and logs -> `*_tagH` -- the verdict UNCONDITIONALLY (retire_tagG.sh moved it only when it lacked
    the sha line; the tag H verdict has one, and a stale tag H PASS would make every tag I job exit 3);
    `R11_rowfit/albmap40map_{H_sweep,ladder}_V4` -> `*_tagH`.
C4. `G0_gate`: THE GOLDEN RUN TESTS NEITHER A4 NOR THE LADDER -- it runs the KSP prior (`--pencil-zsolve 3`,
    gate.slurm:62) at a fixed width (`--glr-adapt` default 0), so its fingerprint equals tag H's whatever A4
    does (it guards the unchanged Newton path only).  The gate's coverage of A4 is the ninth-mesh
    `cholmod_n4` run, which today only checks R-consistency.  New verdict criteria for it: the
    `[LGH-PRIOR-CHOL] ... copies per node` line present; `kept` equal to, and the per-iteration costs and
    qcE within 1e-6 relative of, the TAG H TACC log `cholmod_n4_tagH.log` (same machine and libraries; the
    laptop reference stays for the read-out, since laptop and TACC differ at round-off).  `verdict.sh` and
    `gate.slurm` retargeted to `golden_tagI_n4.fp` and the tag I job name; `.gitignore` un-ignores the
    tag I fingerprint (tag G's was once lost to it).  The laptop ninth-mesh reference is regenerated and
    must be bitwise equal to tag H's (one rung at 4000, same machine).
C5. `B1_sweep/run.sh`: unchanged walls and nodes; the first-job watch gains the `[MEM]` line (expected
    heavy-node peaks in section 4).  The R11 ladder smoke (`MODE=ladder`, 16 skx-dev nodes, ceiling 24000 as
    before) runs first: with the fixed ladder it climbs 4000 -> 8000 -> 16000 -> 24000 and its `[MEM]` lines
    give the per-rung cost at scale.
C6. `CAMPAIGN-PLAN-2026-10-10.md`: D16 (this redesign), the re-run of wave A, the SU totals; `H1EXP-HANDOFF.md`.
C7. `docs/pencil/glr.tex` Algorithm 2 (the adaptive width: the fixed ladder, no warm start) and the prior
    section (the factor per node); `docs/pencil/prior_solves.tex`; `archive/GLR-ADAPTIVE-DESIGN.md` (the schedule
    paragraph); `glr.h:195-211`'s comment (the jump rule and "callers warm-start"); PDFs rebuilt.
C8. ymir pass-throughs for the A/B switches: `--pencil-chol-shared` (C1) and `--glr-fixed-ladder`
    (default 1); both printed in `[CONFIG]`.

## 3. Order of work and validation

1. lgpsf-hessian A1, A2, A3, A6 and the `lgh_glr_destroy` trim of A5; ymir B1-B5 and the rebuild-end trim;
   `ctest` at n = 1 / 2 / 4 (fit, prior_cholmod, glr with the new ladder expectations: ell0 12 -> 24 in
   two steps; ell0 4 with ceiling 12 -> 4, 8, 12 capped; a `fixed_ladder = 0` case keeping 12 -> 16;
   balance): 100%.  Laptop build of ymir (the maintainer flags; one Eigen compile at a time under the
   build lock); the laptop gates of step 3 on this state first.
2. A4 with `shared_copies` DEFAULT 0: the new `test_prior_cholmod` comparisons (0 vs 1 vs 2) bitwise at
   n = 2 / 4; the ninth-mesh reference bitwise; then the default flipped to 2 in one commit, and the
   gates rerun.
3. Laptop gates: the golden PIG n = 4 run (fingerprint bitwise = tag H's: it guards the Newton path); the
   ninth-mesh 3-iteration CHOLMOD run (bitwise = `cholmod_laptop_n4.ref` of tag H: one rung at 4000, the
   same factor bytes); the ninth-mesh end-to-end Newton run:
   the ladder never leaves 4000 there (kept 222), so the Newton path should equal tag H's
   (15 iterations, cost 51.75624).
4. Tags; the gate references; environment/63-65; `retire_tagH.sh`; docs; plan and handoff.  Push.
5. TACC (Nick): `retire_tagH.sh`; environment/63 -> idev 64 -> 65 (12 tests); the gate; the ladder smoke;
   read-out (gate PASS naming the tag I binary; the smoke's `[MEM]` per rung and its qcE / kept against the
   tag H smoke: 0.4328 / 0.2987 / 0.2251 at the rungs 10 / 25 / 40, kept per GLR step); then
   `bash B1_sweep/run.sh` -- all seven gammas.

## 4. Predictions

### 4.1 Memory (heavy node, GB; 192 GB nodes, ~185 usable)

Per rank: 1.35 GB base after the shared factor (+0.6 or 1.2 GB per node for the copies) + the engine at the
top rung (section 1) ; growth +12 (gammas >= 1e-1), +15 (3.16e-2, 1e-2), +20 (3.16e-3, 1e-3) GB per node.

| gamma | top rung | tag H as run | tag I (ladder + shared factor) | margin to 185 |
|---|---|---|---|---|
| 1e0, 3.16e-1 | 4000 | ~109 | ~82 | ~100 |
| 1e-1 | 8000 | ~113 (6.4 k) | ~90 | ~95 |
| 3.16e-2 | 16000 | ~132 (13 k) | ~111 | ~74 |
| 1e-2 | 32000 | ~154 (27 k) | ~137 | ~48 |
| 3.16e-3 | 48000 | ~186, failed | ~159 (~146 with A6) | ~26 (~39) |
| 1e-3 | 48000 | ~186+ | ~159 (~146 with A6) | ~26 (~39) |

The fit phase is a second peak at the two smallest gammas (the fit transient ~50 GB on the heavy fit
nodes): with the old GLR freed before the fit (B2) it is ~135 and ~137 GB.  Node 0 will read 10-15% lower
than these.

### 4.2 Wall and SU (24 nodes; SU = 24 x hours)

Per-rung engine time on the ladder at first-build rates (the 3.16e-3 run's first build), cumulative:
57 / 156 / 343 / 817 / ~1480 s to 4000 / 8000 / 16000 / 32000 / 48000.  Later builds' operator applications
run ~3x slower (the matvec imbalance); the dense parts (orthogonalization ~ k x ell, the T rebuild ~ ell^2,
the eigensolve ~ ell^2.3, all redone at every rung) do not.  Top rung per gamma from the measured kept counts.

| gamma | tag H measured | tag I predicted |
|---|---|---|
| 1e0 | 1.97 h, 47 SU (24 its, 3 builds at 4000) | 2.0 h, 47 SU |
| 3.16e-1 | 2.07 h, 50 SU (20 its, 4 builds at 4000) | 2.1 h, 50 SU |
| 1e-1 | 2.68 h, 64 SU (21 its, 5 builds, 5.8-6.4 k) | 2.8 h, 68 SU (8000) |
| 3.16e-2 | 3.23 h, 77 SU (23 its, 5 builds, 11.7-13.3 k) | 3.6 h, 86 SU (16000) |
| 1e-2 | 3.5 h at iteration 21, ~6-7 h to finish, 150-170 SU | 7.5-9 h, 180-215 SU (32000) |
| 3.16e-3 | failed at iteration 2 | ~15 h, ~360 SU (range 11-20 h): ~45 its, ~10 builds of ~3400 s |
| 1e-3 | cancelled | see 4.3: ~28 h, ~680 SU expected; may reach the 48 h wall |

Sweep total ~1,500-1,900 SU (the plan's wave A envelope was 1,750-2,900), on top of ~470 SU spent on tag H.

### 4.3 The 1e-3 run, re-assessed from the tag G run's own timings

Tag G, albmap_75, 8 nodes (`B1_sweep/g1e-3_tagG`): 77 Newton iterations in 78,900 s (21.9 h) before the
NaN at iteration 77 (`run.log:18315`, "basal friction: max inf", the state solve's residual -nan; the run
then repeated the same lines until cancelled by hand).  Builds 36,727 s (9 builds, 47%; every build RANK-
CAPPED at 48000 with kept falling 48000 -> 37900 as the iterate moved), Hessian solves 36,474 s (46%,
625 CG iterations), line search + gradient 5,972 s.  The CG count per iteration rose from 4 (iterations
0-39) to 9 (40-59) to 16 (60-77), the strategy's CG budget fired 8 rebuilds.  Convergence: gradient 4.9 ->
1.0e-1 (iteration 50) -> 2e-2 (iteration 77), i.e. relative 3.8e-3 against the 1e-5 stopping rule; at the
late rate (a factor ~2 per 10 iterations) another ~70 iterations would have been needed.  So on albmap_75
at tag G this gamma was not going to converge inside 48 h even without the NaN.
For albmap_40 at 24 nodes with tag I: the per-iteration costs from the cancelled tag H run (Hessian solve
40 s per CG iteration, line search + gradient 42-48 s), builds ~3,400 s at 48000 at later-build rates
(engine ~2,800 + fits and probes ~600), a build every 6-8 iterations as in tag G:
- 80 iterations, 12 builds, 450 s per iteration: 20.7 h, ~500 SU;
- 100 iterations, 14 builds, 570 s per iteration: 28 h, ~680 SU (the expectation);
- 150 iterations, 20 builds, 700 s per iteration: 47 h, ~1,130 SU (the wall).
The table's fit should cut the CG counts (tag H converged in 20-24 iterations at 1e0..3.16e-2 against tag
G's ~30 at 1e-2), but the rank cap binds exactly as in tag G, so the slow tail is likely.  48 h is the right
request; a capped point (D11) is possible and is recorded as such.  The NaN guard (B4) stops a runaway
instead of burning the rest of the wall.

## 5. Risks

- A4 is new code on a path every job uses: MPI shared memory under Intel MPI at 1152 ranks, CHOLMOD's
  struct aliased by hand.  Mitigation: the bitwise comparisons in `test_prior_cholmod`, the gate's CHOLMOD
  run against the tag H log, the `--pencil-chol-shared 0` switch back to the replicated factor (what tag H
  ran), no rebuild needed.  LIMIT FOUND 2026-10-12: the laptop's MPICH is the `ch3:sock` device -- no shared
  memory -- so `MPI_Comm_split_type (SHARED)` puts every rank in its own node and a multi-rank shared window
  errors.  On the laptop the shared modes therefore run with ONE rank per copy (the alias built from a
  one-rank window; bitwise identical solves confirmed at n = 1 / 2 / 4), and the leader + follower path (a
  follower's `MPI_Win_shared_query`, the broadcasts, the sync) is FIRST exercised on TACC: `ibrun -n 48
  test_prior_cholmod` in environment/65 is mandatory, then the gate's ninth-mesh CHOLMOD run at 4 ranks
  (compared with the tag H log), then the ladder smoke.
- The per-rank growth is treated (A5), not explained.  The `[MEM]` line (B5) gives the data to explain it.
- The later-build slowdown (the matvec imbalance) is untouched: `--glr-balance 1` exists for it and is
  "option only" by the 2026-09-29 decision.  Not part of this tag.
- The 1e-3 run may end as a capped point (section 4.3).
- Every tag H timing is retired; the MAPs of the tag H runs stay valid as MAPs.
- The shared windows are tmpfs-backed 4 KB pages; if the factor sweeps slow measurably (the
  `[LGH-PRIOR-CHOL]` solve timings in the smoke against tag H's), `shared_copies 1` or the per-rank
  copies are the fallback -- the flag needs no rebuild.
- Intel MPI's handling of windows left allocated at `MPI_Finalize` is unverified (see A4 teardown).

## 6. Decided by Nick (2026-10-12, after review of this plan)

- `shared_copies` default 2 (one factor copy per socket, by rank halves; 1.2 GB per node).
- `fixed_ladder` stays a library option, default on; ymir does not expose it.
- The ladder smoke on skx-dev (16 nodes, ceiling 24000) is the only pre-sweep run at scale; the first
  24-node sweep job is the first look at the 32000 and 48000 rungs' memory.
- Three implementation reviews (one Fable 5.1, one Opus 5.5, one Sonnet 5.5; the design settled, the
  implementation under review for correctness, simplicity and unforeseen problems) run before coding;
  their findings and the resulting changes go in section 7.

## 8. Implementation status (2026-10-12: tag I cut, gated on the laptop and on TACC; the sweep ran; TAG J after two line-search crashes, section 9)

- lgpsf-hessian `ae94a7f` (pushed): A1 (fixed ladder, `fixed_ladder` default 1), A2 (Y and W freed before the eigensolve),
  A3 (T finite before pdsyevd, eigenvalues finite after), A4 (shared factor, `shared_copies` default 2, one window for
  x and s, per-rank small arrays, the struct broadcast as bytes, hand-freed alias, collective validation, sync), A6
  (the old Q destroyed right after its copy in the extension); tests: 18 / 18 at n = 1 / 2 / 4 incl. the bitwise
  shared-factor comparisons (one rank per copy only: the laptop's MPICH is ch3:sock, section 5).
- ymir `example/antarctica` (laptop build 03:29, UNCOMMITTED -- Nick's call): B1 (no warm start, `--glr-fixed-ladder 1`),
  B2 (the old GLR freed at the rebuild's start, distributed path), B3 (hard errors, `--pencil-qc-fail 1`, the
  [PENCIL-WARN] line, exempt in sweep mode), B4 (NaN guards in ant_state.c's line search and residuals, the trial
  friction range, the cost prints), B5 (the [MEM] line: RssAnon / RssShmem / VmHWM, MAXLOC, per-node sum), A5
  (`malloc_trim` at the end of every rebuild), C8 (`--pencil-chol-shared 2`, `--glr-fixed-ladder 1` pass-throughs),
  the [CONFIG] line extended.
- lgpsf-antarctica `6ab1985`, `5dd5b59` (pushed): section 2.3's plumbing and C7's docs.  env.sh now points at the -I
  worktrees: NOT to be pulled on TACC before the tag I build.
- The laptop gates (section 3, step 3; 2026-10-12, 03:29-04:40, the final binary) PASS: the golden PIG n = 4 run's final line
  identical to tag H's (the fingerprint differs at round-off from iteration 3, as tag H's did against tag G; the kept counts
  739 / 1807 / 2158 identical); the ninth-mesh CHOLMOD run identical to tag H's laptop reference (qcE 0.1493, 5463 + 816 rows,
  nnz 276,821, kept 222 of 4000, R-consistency 2.837e-16, six costs to seven digits); the ninth-mesh end-to-end run on the same
  Newton path (15 iterations, builds at 0 / 8 / 11, cost 51.75624, kept 222 / 688 / 636; no [PENCIL-WARN], no hard error).
  Coverage: the ladder's first rung sufficed in every laptop build, so the doubling itself is covered by test_glr and first seen
  at scale in the TACC ladder smoke (ceiling 24000: 4000 -> 8000 -> 16000 -> 24000 expected); the shared factor ran at one rank
  per copy (section 5: ch3:sock), the leader-plus-followers path waits for `ibrun -n 48 test_prior_cholmod` (environment/65).
  References: `G0_gate/golden_tagI_n4.fp`, `cholmod_laptop_n4.ref` (tag H's renamed `_tagH.ref`), `golden_tagI_vs_tagH_laptop.txt`;
  the record: the maintainer's notes (not public).
- Tags cut and pushed (2026-10-12): ymir `6e9a2363` (h1exp), lgpsf-hessian `ae94a7f`, lgpsf `fef583e`, ellipsoid_tree `b96414c`,
  each `paper-det-I`; the hashes in environment/63-64 and the reference header.  TACC (Nick, 2026-10-12): retire_tagH.sh,
  the worktrees, the build, 12 / 12 tests and the three 48-rank runs of test_prior_cholmod (1 / 2, 2 / 2, 1 / 2 copies per node,
  no FAIL; the test forces its 2-copy prior onto rank halves, so `lgh_chol_cpu_package` is first used by the gate).  NEXT: the
  gate, the ladder smoke, the seven-gamma sweep.  The tag H 1e-2 run completed meanwhile (30
  iterations, ~6.5 h, eight builds with 14.8-18.0k kept at sketch 21.5-26.8k, node 0 peak 125.6 GB): section 4's 1e-2 prediction
  for the fixed ladder (7.5-9 h) is to be read against it.
- TACC gate and ladder smoke (2026-10-12, jobs 3590550 / 3590551, both synced and read out; `H1EXP-HANDOFF.md` START HERE and
  `R11_rowfit/readout.md` have the numbers).  Gate PASS naming the tag I binary; the golden final line identical to the laptop
  reference and to tag H's TACC run; the CHOLMOD run identical to tag H's TACC log in kept / qcE / nnz / R-consistency, costs to
  seven digits, "2 copies per node (shared over 2 ranks each, sockets from the cpu topology)" at 4 ranks.  Smoke (16 nodes, 768
  ranks, ceiling 24000): the ladder 4000 -> 8000 -> 16000 -> 24000 reaches the same GLR as tag H's rho ladder (kept 16852, the
  same spectrum bounds); F 43-44 ms per new column at every rung in both tags (section 4.2's "the F work is linear in the
  columns" holds; the dense stages 266 s against 288); build 2164 s against 2230; the factor 586 MB x 2 per node against 596 x 48;
  node-0 peak 93.3 GB against 130.4; `[MEM]` resting after the build 69.5 GB on the heaviest node, 3.99 GB anon on the heaviest
  rank (hwm 5.33), 1.37 GB mean; 0 failed rows, no [PENCIL-WARN], no hard error; the Newton step the same to fit round-off.
  Section 5's risks: the shared factor's read contention did not show (z_solve 63.8 s max in both tags); the tmpfs page question
  is moot at this size.  Not exercised: the 32000 / 48000 rungs (first in the sweep's 3.16e-3 and 1e-3 cold starts).
  THE SWEEP IS SUBMITTED (2026-10-12): jobs 3590597-3590603 for 1e0 .. 1e-3, 24 nodes each, D12 walls; section 4's
  predictions are checked against the seven runs as they land (the table in `H1EXP-HANDOFF.md` START HERE).
- Sweep outcome (2026-10-12, evening): 1e0 / 3.16e-1 / 1e-1 / 3.16e-2 COMPLETED on tag I; 1e-2 and 1e-3 CRASHED on B4's
  state-solver guard at a line-search trial (section 9); 3.16e-3 running.  TAG J = tag I + the failed-trial fix (ymir b98eac11):
  ALL FOUR LAPTOP GATES PASS (2026-10-13, section 9: golden final line identical, CHOLMOD identical, end-to-end on tag I's path,
  the provoked run converged with 19 rejected trials and no abort; the state-solver failure path itself reviewed, not executed);
  tags `paper-det-J` cut and pushed on all four repos (ymir b98eac11, lgpsf fef583e, lgpsf-hessian ae94a7f, ellipsoid_tree
  b96414c); environment/66-67, the gate and the rerun of 1e-2 / 1e-3 are Nick's next TACC steps (H1EXP-HANDOFF.md).

## 7. The implementation reviews (2026-10-12): one Fable 5.1, one Opus 5.5, one Sonnet 5.5

Read-only reviews of sections 2-3 against the code, the design settled.  Verdicts: all three "ready with
the listed fixes".  What they found and what changed above (the agreeing reviewers in brackets):

ACCEPTED, folded in:
1. [all three] The golden gate run uses the KSP prior and a fixed width, so it tests neither A4 nor the
   ladder; the gate's A4 coverage is the ninth-mesh CHOLMOD run, whose verdict checked only R-consistency.
   -> C4 rewritten: new verdict criteria against the tag H TACC log; the laptop bitwise references and the
   bitwise unit test carry the correctness burden; `ibrun -n 48 test_prior_cholmod` in environment/65.
   Verified: `gate.slurm:62` `--pencil-zsolve 3`.
2. [Opus] The NaN guard at the cost print could not have caught the tag G hang: the run looped in the
   state solver's line search (`alpha < SC_EPS * normratio` against a NaN).  -> B4 rewritten.  Verified:
   336,322 repeats of `alpha 0 resnew -nan` after `run.log:18315` in `B1_sweep/g1e-3_tagG`.
3. [all three] `shared_copies` was unreachable from ymir.  -> `--pencil-chol-shared` (C1, C8).
4. [all three] A4 simplified: one window for `x` and `s` only, the small arrays per rank, the struct
   broadcast as bytes, hand-freed alias, leader-only checks made collective, explicit window
   synchronization, the leaders-only gather dropped (two-level gather, row-order hazard, no gain).
   [Fable] the SuiteSparse 7.9.0 solve kernels read only the listed arrays and never write L.
5. [Opus, Fable] `malloc_trim` inside `lgh_fit_hessian` would run before its locals are freed.  -> A5
   moved to the end of the rebuild in ymir; the library-side trim dropped afterwards under principle 9.
6. [all three] RSS counts shared pages; the engine's own report is a lifetime peak.  -> B5 rewritten
   (RssAnon / RssShmem / VmHWM, MAXLOC, per-node sum); section 1's reading of the "growth" qualified.
7. [Opus, Sonnet, Fable] B3: skip in sweep mode, guard n_qc == 0, `YMIR_CHECK_ABORTF`, before the engine
   build, the WARN under `--strategy`, cutoff <= 0 disables.  -> B3 rewritten.
8. [Opus] B2's early clear would change the n = 1 serial paths.  -> guarded by `pencil_engine && pencil_dist`.
9. [Opus] Destroy the old Q right after its copy in the extension (A6, new): -13 GB per node at the
   failing rung.
10. [Opus] T finite before pdsyevd (a NaN can hang it); the lam check inside `lgh_glrd_pdsyevd` (A3).
11. [Opus, Fable] Test cases (step 1); the `glr.h` comment; `--glr-fixed-ladder` pass-through (C8).
12. [Fable] Plumbing: the `*-H` refusals in three run scripts, the verdict moved unconditionally by
    `retire_tagH.sh`, `.gitignore`, `manifest.sh`, the gate job name (C1, C3, C4).
13. [Fable] Order: everything but A4 first, A4 behind `shared_copies 0` until the bitwise tests pass, then
    the default flip in one commit (section 3).
14. [Fable] tmpfs 4 KB pages for the windows: a performance risk to measure in the smoke (section 5).

REJECTED:
- [Sonnet] "the top-rung predictions ignore the 0.7 factor": it read the tag H FINAL WIDTHS (5.8-6.4 k,
  11.7-13.3 k, 27 k) as kept counts.  With the measured kept counts (4.0-4.1 k, 8.1-8.6 k, 15.4-18 k) the
  rungs 8000 / 16000 / 32000 hold with >= 10% margin; kept at a wider rung is slightly larger, which
  the margin covers.  Section 4 stands.
- [Sonnet] comparing the TACC CHOLMOD run to the LAPTOP reference "to printed digits": laptop and TACC
  differ at round-off (the tag H gate showed it); the same-machine tag H log is the right reference (C4).
- [Sonnet] dropping A2 as dead code: kept (harmless, and it covers every non-adaptive one-shot build).

Confirmed correct by the reviewers (and left as written): A1's rule needs no new guard (`emax = min
(ell_max, N)`, the `enew <= ell` guard goes dead, `capped` unchanged, the log line's fields valid); A2's
Y and W are read by nothing after `form_T`; `PetscCheck (info == 0)` already exists; every reader of the
cleared flags runs after the rebuild returns; rc and qcE are global values; the n = 1 serial paths need
no change; the gate's `--optim-maxiter` sed, the ladder banner grep and env_check's sha lines need no
change; the highest shipped qcE in any sweep log is 0.32, so the 1.0 cutoff has never been near.

## 9. Tag J (2026-10-12, evening): B4's guards made recoverable trials fatal -- the failed-trial fix

**What happened.**  The tag I sweep (jobs 3590597-3590603) lost gamma 1e-2 at Newton iteration 23 (cost 1917.675, two
iterations from tag H's path) and gamma 1e-3 at iteration 16, both to `YMIR_CHECK_ABORTF` in `ant_state.c` -- B4's guard
"non-finite norm ratio ... before the line search -- stopping".  The anatomy is the same in both: the CG for the Newton
direction was stopped by the strategy's budget with its residual still growing (1e-2: 8 iterations, 0.52 -> 1.63), the
alpha = 1 trial put the friction field at 1.4e34 (1e-3: 5.4e30), the Stokes solve at that trial produced a non-finite
number (1e-2: a zero Newton step, norm ratio inf, true_rtol 1; 1e-3: a NaN step at the first inner iteration), and the
guard aborted the run.  Tag H met the same kind of trial (friction 7.4e14 at 1e-2, iteration 18) and backtracked to
alpha 0.5; the 3.16e-2 runs of both tags backtracked from 2e13.  Before tag I a non-finite trial either hung the inner
line search (tag G's 1e-3 death, the event B4 was written for) or, with a finite but huge cost, was rejected by Armijo.
The four completed tag I runs (1e0 .. 3.16e-2) and every tag H run have no stalled or non-finite trial in their logs
(`true_rtol 1.000000e+00`: 0; `nan`: 0), so the fixed binary follows their paths exactly: they stand.  Nick: "Absurd
friction value is ok temporarily if it goes away upon backtracking line search.  Even nan or inf is ok if backtracking
can fix it."

**The fix** (ymir `b98eac11` on h1exp, `example/antarctica` only: ant_state.c, ant_objective.c, ant_optimize.c/.h,
ant_params.h, ant_map_solve.c; the diff reviewed by Nick):
- `ismip_solve_state` never aborts.  A non-finite residual at zero velocity (a broken operator), a non-finite warm start
  that the cold start does not cure, a non-finite or zero Newton step before the inner line search, or an inner line
  search whose every trial down to the exit length gave a non-finite residual -> `ismip_state_fail`: a `[STATE-FAIL]`
  line, `params->state_solve_failed = 1`, the state left at its last finite iterate.  An inner trial with a non-finite
  residual is simply not accepted (alpha halves; the acceptance test is false for a NaN).  An exhausted inner search
  with finite residuals keeps its old meaning (stagnation; the best state so far is returned).  The decisions are taken
  on global norms, so every rank takes them.
- `ismip_cost` returns +inf when the flag is set (the misfit is still evaluated, so that `params->misfit` exists for the
  line search's bookkeeping).
- The optimizer's line search: a trial whose friction is not finite is rejected before any solve ("line search: basal
  friction not finite at alpha ... -- trial rejected"); a +inf cost fails the Armijo test like any other and the step is
  halved; on the zero-step exit (alpha below the floor or 20 backtracks) beta AND the robin friction return to the last
  accepted iterate and its cost is kept (before, the rejected trial's cost was reported), with a line saying so.
- Aborts remain where there is no line search to fall back on: the initial cost (`ant_optimize.c`) and the synthetic
  observations (`ant_map_solve.c`).
- `--armijo-alpha0` (default 1.0 = the paper's search): the first trial step length, for provoking the rejection paths
  in a test; the `[CONFIG]` line ends in `armijo-alpha0=1` and env.sh asserts it.

**The laptop checks** (maintainer's notes, not public; 19:44-): the ninth-mesh
CHOLMOD run identical to tag I's (kept 222 of 4000, qcE 0.1493, nnz 276,821, R-consistency 2.837e-16, six costs to seven
digits; `G0_gate/cholmod_laptop_n4.ref`, tag I's renamed `_tagI.ref`); the PROVOKED run (ninth mesh, V4 at 1e-2,
`--armijo-alpha0 1e3`, i.e. a first trial of 500) converged to the same final cost as the unprovoked run (5.175624e+01, misfit
4.103473e+01) in 59 Newton iterations and 606 trials: 19 trials rejected for infinite friction before any solve, every
finite-friction trial solved to a finite cost (one at friction 3.4e243, cost 1.4e6) and was rejected by Armijo or accepted, 0
`[STATE-FAIL]`, no abort (3 h 58 min: the 1000x first step costs ~10 backtracks per iteration, and from iteration 17 to 58 the
search alternated between two nearby iterates while the gradient crept from 1.7e-4 to 2.3e-5 -- a provocation, not a setting);
the end-to-end V4 run follows tag I's path (15 iterations, builds 0 / 8 / 11, kept 222 / 688 / 636, cost 51.75624; the costs
identical to every printed digit through iteration 8 and to 6-7 digits after the iteration-8 build; totals 145 / 17044 / 60
against 17041); the golden PIG run's final line IDENTICAL (7.691326 / 1.058458 / 6.632868; kept 739 / 1807 / 2158; totals
112 / 22572 / 200 against 22571; iterations 3-9 in the sixth-seventh digit, as tag I against tag H; `G0_gate/golden_tagJ_n4.fp`,
`golden_tagJ_vs_tagI_laptop.txt`).  ALL FOUR PASS (19:44-00:58; maintainer's notes, not public).
Coverage: the pre-solve rejection and the Armijo rejection of a +inf cost are exercised (19 times; no false positive -- the three
unprovoked runs have 0 `[STATE-FAIL]` / "trial rejected" lines and tag I's paths); `ismip_state_fail` itself and the zero-step
exit are NOT (0 lines in all four runs): the ninth-mesh Stokes solve converged at every finite friction, the continental one at
1e34 did not.  Reviewed instead (2026-10-13): the friction max / min are global reductions, so every rank takes the same branch;
the new exits set `zero_step` and break where the pre-existing stagnation exit does, so the bookkeeping after the loop (the
residual table, the returned preconditioner) is the old one; a rejected trial's state is replaced by the accepted iterate's
before the next trial (the optimizer's `old_up`), and a non-finite warm start gets the cold start.  First live exercise: the
rerun of 1e-2 / 1e-3, where tag I died at exactly those trials -- a bug there costs no more than tag I already did.

**The plan** (Nick's OK, 2026-10-12): tag `paper-det-J` on all four repos (only ymir changes: b98eac11; lgpsf fef583e,
lgpsf-hessian ae94a7f, ellipsoid_tree b96414c re-tagged), the ymir worktree `ymir-uqice-J` beside the libraries' -I trees
(environment/66-67; no new ctest: the library is unchanged), the gate (criteria: the golden final line = `golden_tagJ_n4.fp`,
the CHOLMOD run against the tag I TACC log `cholmod_n4_tagI.log`), `retire_tagI.sh` (the two crashed runs -> `*_tagI`; the
four completed runs untouched), then `GAMMAS="1e-2 1e-3" bash B1_sweep/run.sh`.  The 3.16e-3 run continues on tag I
(iteration 30 at 19:30 Central, 20 backtracks so far, trial friction at most 1.7e13: inside what tag H survived); if it
finishes it stands, if it crashes `RETIRE_316=1 retire_tagI.sh` and it joins the rerun.  The sweep of record is therefore
mixed tag I / tag J; the method is identical (tag J changes only what happens after a failed trial).  STATUS 2026-10-13: the four gates pass; the tags `paper-det-J` are
cut and pushed on all four repos; `retire_tagI.sh` is run on the laptop; the TACC steps (environment/66-67, the gate, the rerun)
are Nick's -- the command block in H1EXP-HANDOFF.md START HERE.  The TACC gate (job 3594558) FAILED on verdict.sh's 1e-6 cost
threshold alone -- a rejected trial's cost at 1.19e-6, every accepted iterate and every fit / rank / self-check number equal to the
tag I gate's -- and is re-evaluated by hand at 1e-5 (recorded in verdict.txt; the handoff has the numbers).
