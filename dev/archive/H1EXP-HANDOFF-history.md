# H1EXP handoff history (archived 2026-10-22)

The handoff's blocks from before tag K, newest first: 2026-10-19 (ELPA adopted) back to the tag C era.  The current handoff is
`dev/H1EXP-HANDOFF.md`.  Paths in these blocks are as they were then: the root plans are now under `dev/` or `dev/archive/`,
the old build scripts under `environment/archive/`.

## >>> START HERE (2026-10-19, night). ELPA IS ADOPTED AND VALIDATED (lgpsf-hessian main cf58071, ymir h1exp 8674d44f; the three laptop gates identical to tag J's; `ELPA-ADOPTION.md` is the handoff for the next tag, which also carries the delta and rebuild-strategy changes made in another context).  THE 1e-3 INDEFINITE_PC IS SOLVED: J1 (job 3611326) indicted MKL pdsyevd (V non-orthonormal from n = 32000 on 1152 ranks, Q clean, the flag reproduced at its 11) and THE ELPA ARM (job 3614147) FIXES IT (V and U orthonormal to 2e-13, the same solve CONVERGED in 53 its; REPORT.md 0.3).  NEXT: ADOPT ELPA (Nick's decision of 2026-10-18) -- the plan is in the block below.  Decision of 2026-10-18: ADOPT ELPA with a 2D grid default; the lgpsf-hessian ELPA backend IS IMPLEMENTED AND TESTED (probe-eigsolver 311d24b, tag `diag-elpa-N`); the ELPA arm's TACC scripts are ready (environment/74-76, `R11_rowfit/elpa_ab.sh`) <<<

**What we have learned (the review in the maintainer's notes, not public, 2026-10-16..18):**
1. The flag is a gross negative direction of the APPLIED preconditioner (1e-2..1e-1 relative), not roundoff, not the matrix: every
   long CG solve of the run dies at 11-13 its with the Ritz minimum walking to zero.  INDEFINITE_MAT is the full Hessian's negative
   curvature and is expected.
2. The kept basis U = Q V is non-orthonormal by 2e-2 in low-|lam| columns at every 48k build of the 1e-3 run (defl0, defl1 and
   the oneMKL 2025.1 arm all show it; the stiffest columns, the Z sandwich and the symmetry are exact).  Whether that defect alone
   makes Phi indefinite depends on its structure (one 2e-2 entry low x lam >= 2.5e3, or coherence over >= 40 columns): the
   Gershgorin fields of the probe-eigsolver branch measure it.
3. The library's own code is clean as far as the laptop can tell: the block-cyclic indexing equals NUMROC/INDXL2G at every size,
   AddressSanitizer passes the tests and the production model, BCGS2/CholQR2 cannot produce 2e-2 on well-conditioned panels.
4. MKL's pdsyevd is not the reference algorithm: it discards our grid, re-grids to 36 x 32 with nb 48 and runs its own
   two-stage reduction (the routine family of the 2026-10-04 crash); Intel has acknowledged a wrong-result P?GEMM bug in 2024.0
   (and 2025.0) on offset submatrices (Intel Community forum, "ScaLAPACK P?GEMM subroutines return wrong results under specific conditions", Nov 2024 - Jan 2025) (pdstedc's back-transformation is such calls); valgrind caught pdsbrdb_back reading the word
   before IWORK; the oneMKL 2025.1 arm did NOT remove the defect, so the MKL VERSION is not the mechanism.  The reference
   ScaLAPACK D&C was audited sound for this configuration.
5. The probes never ran a solve at the run's tolerance (iteration 0 at cg-rtol-init 0.5; ITS counts the state solve): fixed in
   ymir h1exp 9470ee09 (restart iteration 0 at the forcing's rtol) and in run.sh (CAP=0.02, ITS=3).
6. ELPA (2026.02.002): builds with GNU + MKL, C API maps 1:1 onto Tloc/Vloc, the standard solve
   uses only BLAS/LAPACK + MPI, orthonormal to 1e-14 on the laptop like every solver there; ELPA REFUSES a process column that owns
   no block column (nb (np_cols - 1) < na required), so the 1 x 1152 grid is rejected -> a 2D grid (opts.grid2d) is the default for
   it, with a sub-communicator of the owning ranks as the fallback for 1 x P.  ELPA2 scales where MKL stalls (literature).
**The plan (Nick, 2026-10-18):** J1 answers Q or V.  V -> the ELPA arm at iterate 77 (lgpsf-hessian eigsolver = ELPA, 2D grid;
TACC: build ELPA from the tarball with AVX-512 + MKL, relink the antarctica example; ymir `--glr-eigsolver 2`), then adopt.
Q -> the BCGS2 block named by [GLR-DIAG].  After the diagnosis: simplify the Newton loop and the rebuild strategy (Nick).

**THE ELPA ARM (job 3614147, synced 2026-10-19 evening; `bash R11_rowfit/orth_verdict.sh R11_rowfit/g1e-3_it77_elpa_probe_V4_nb64_cap0.02_eig2`;
REPORT.md 0.3 has the table):** the same build (kept 43868 / 48000, raw [-415, 1.76e8], 1403 negative) with ELPA two-stage on
the automatic 32 x 36 grid: V orthonormal at every rung (2.5e-13 at 48000 against MKL's 1.95e-2; 1.6e-13 at 32000 against
5.5e-2), U'U - I 2.2e-13 (against 1.9e-2), Q clean, and the solve at rtol 0.02 CONVERGED_RTOL in 53 iterations with 0 negative
applies where J1's diverged at 11.  Cost: the dense phase +14% over the ladder (945 -> 1080 s; slower at 32000, faster at
48000), the whole build 5003 s against 5698 (fit noise), memory identical, ~45 s per CG iteration in both.  The ~95,000
"Warning in merge_systems: l_rows= 0" and 3,289 "max_strip = 128" lines are ELPA's `debug` prints (benign: a process row
without rows in a D&C sub-block), which the backend had switched on under diag_orth -- removed in lgpsf-hessian after 311d24b.
**ADOPTION DONE (Nick agreed to 1-2 on 2026-10-19; 3-4 are superseded: every run will be redone on a later tag that also carries
the regularization shift delta ~2e-7 and the wall-time rebuild strategy, both made in another context):** lgpsf-hessian main
cf58071 (= probe-eigsolver merged: eigsolver default 2 under LGH_WITH_ELPA), ymir h1exp 8674d44f (--glr-eigsolver default 2
under -DLGH_WITH_ELPA).  VALIDATED on the laptop: the three tag J gates
with the ELPA-default binary -- golden final line IDENTICAL (112 PC applies, 22573 vs 22572 Krylov), the CHOLMOD gate and the
ninth-mesh end-to-end run identical to the printed digits; test_glr PASS n = 1..8 (ELPA) and n = 2 (no ELPA, ASan).  The
write-up for the other agent: `ELPA-ADOPTION.md` (sections 3-6: per-repo changes, the tag checklist, interactions, validation).
Also fixed 2026-10-19: lgpsf-hessian's GitHub CI, red since 2026-10-09 on a stale lgpsf FetchContent pin (7b81e91: f7478df ->
fef583e); green again.  The original plan, for the record:
**ADOPTION PLAN (for Nick to confirm):** (1) lgpsf-hessian: `eigsolver` defaults to 2 when built with LGH_WITH_ELPA (0 without),
grid2d -1 stays; merge `probe-eigsolver` into main; tests.  (2) ymir: `--glr-eigsolver` default 2 in an ELPA build (the option
stays for A/Bs).  (3) TACC: a new tag of record (K) on the four repos, built with -lelpa (environment/74-76 are the template),
the gate G0 (the golden final line will move at rounding level -- a different eigensolver on a different grid -- judged at
1e-5 as on 2026-10-13), the ladder smoke, then the 1e-3 run on 24 nodes.  (4) Nick's call: whether the six converged sweep
runs are repeated on tag K for the paper's tables (their V was presumably defective at 32000 / 48000 too; their
preconditioners stayed positive by the structure of the defect; their MAPs are unaffected, their CG counts may be).

**PARKED (Nick, 2026-10-19): the MKL bug report.**  `tools/pdsyevd_orth/` holds a standalone, distributed reproducer for the
pdsyevd defect (the synthetic production-shaped spectrum, pdsyevd / pdsyev / pdsyevr, 1 x P or 2D grid, the orthonormality /
eigenvalue / residual checks), the TACC build + job + submit scripts for a 24-node scan (16k / 32k / 48k + variants) and a
4-node scan, and the draft report for the Intel Community oneMKL forum (README).  Nothing has run on TACC yet; whether the
synthetic matrix reproduces the defect is unknown.  Resume AFTER the campaign and the paper: README's STATUS block.

**J1 COMPLETE (synced 2026-10-19; `bash R11_rowfit/orth_verdict.sh R11_rowfit/g1e-3_it77_orth_probe_V4_nb64_cap0.02`; REPORT.md 0.1c):**
Q clean (10 BCGS2 calls, 1e-16); V DEFECTIVE (pdsyevd 1e-14 at 4000-16000, 5.5e-2 / 0.235 at 32000, 1.95e-2 / 0.132 at 48000);
U inherits it exactly ([GLR-BASIS] diag 1.949e-2 at kept column 37930, lam 1.539 = pdsyevd's worst raw column's lam; stiffest-8
1.5e-14; the apply and symmetry checks pass); THE FLAG: rtol 2e-2, [PC-WATCH] apply 11 NEGATIVE, DIVERGED_INDEFINITE_PC at its 11
-- the run's own pattern, in a probe for the first time.  The causal chain is closed.  Side findings: (a) the probe ran ONE
Newton iteration under --optim-maxiter 3: with --forcing-g0 the loop's convergence test `gradnorm < orignorm * rel_tol` uses the
run's |g0| as orignorm and the probe had the ini's optim-rtol 1e-3 (the run: 1e-5), so a restart near the run's convergence
"converges" at once; run.sh probe mode now passes the run's --optim-rtol 1e-5 (OPTIM_RTOL= overrides); the ELPA arm, queued
before this, will do one solve, which is enough for its verdict; (b) every rank aborts at shutdown with libsc's `Memory balance
(ymir)` AFTER "Done optimizing" (exit code 1) -- the months-old "known finalize leak", FIXED 2026-10-19 in a separate session
(maintainer's notes, not public): five vectors ant_map_solve never destroyed (ymir h1exp
5f2b3687, example/antarctica) and a scratch matrix in ymir core's face stiffness (b9e07aa3, src/, Nick's OK); teardown only, the
golden numbers identical; binaries from b9e07aa3 on exit 0.  Every TACC binary through diag-elpa-N (9ecacc5a) still ends with
the abort until rebuilt, so the ELPA arm's job will too -- harmless; an abort at ymir_finalize from a NEWER binary is a new leak.

**J1 PARTIAL (2026-10-19, the nb 64 job running; Nick's paste of its [GLR-DIAG] lines): V, NOT Q.**  Every BCGS2 block of the
ladder (build, every extension's power and border pass) is orthonormal to 1e-16 / 1e-17; MKL pdsyevd's V is orthonormal at
4000 / 8000 / 16000 (1e-14) and defective at 32000 (max |v^T v - 1| 5.5e-2, |V^T V x - x| / |x| 0.235) and 48000 (1.95e-2,
0.132 -- the kept-basis 2e-2 of every earlier probe).  The boundary is MKL's two-stage dispatch at 1152 ranks (n >= 650 sqrt(P)
= 22,062; REPORT.md 0.1b).  Not a power-of-two effect (no rung is one; 32000 fails), not the extension (its Q blocks are
measured clean, and an eigensolver's V must be orthonormal for any finite symmetric T).  => the ELPA arm: ymir h1exp 9ecacc5a IS COMMITTED AND TAGGED `diag-elpa-N` (Nick's OK,
2026-10-19), so the whole block below runs: environment/74 (fetch, then build in idev), 75, 76, elpa_ab.sh.  74 DONE (Nick, 2026-10-19): ELPA 2026.02.002 at $WORK/elpa-install, MKL 2024.0 sequential + Intel MPI 2021.9, no OpenMP; ELPA's own two-stage validation on 48 ranks at n 4000 orthonormal to 2.7e-14; the AVX-512 kernels present (elpa2_print_kernels lists AVX512_BLOCK2/4/6).  75 / 76 / elpa_ab.sh need not wait for J1.  76 on c454-001 (2026-10-19) hit that node's Lmod tree AGAIN (impi/21.9 and suitesparse/7.9.0 refused; the fourth incident): 76 now falls back on the environment/59 snapshot like env.sh does, so `git pull` and rerun it in the same idev session (or exit and take another node).  76 DONE (Nick, 2026-10-19, on c454-001 through the snapshot): the -N binary sha256 4c327b2c..., every string present (glr-eigsolver=, elpa_eigenvectors), libelpa resolved, exactly one libcholmod; the ldd's MKL layers (intel_lp64 + sequential from ymir, gf_lp64 + gnu_thread from PETSc's BLAS config) are the status quo of every tag (environment/44, 50; the jobs pin OMP/MKL threads to 1).  NEXT: `DRY=1 bash R11_rowfit/elpa_ab.sh`, then without DRY.

**DONE 2026-10-18 (evening), the ELPA backend:**
- lgpsf-hessian `probe-eigsolver` 311d24b (tag `diag-elpa-N`, pushed; NOT merged into main): `opts.eigsolver = 2` = ELPA
  (`elpa_eigenvectors` on the same block-cyclic T -- a copy, ELPA destroys its input -- V back in Vloc's layout, eigenvalues
  ascending and replicated; `opts.elpa_solver` 2 = two-stage (default) or 1); `opts.grid2d` is now -1 = AUTOMATIC by default
  (the near-square grid for ELPA, 1 x P for pdsyevd / pdsyev -- bitwise the old behaviour for them); when the grid still has
  rows or columns owning no block of T (1 x P with P > ell / nb) ELPA runs on the sub-communicator of the owning ranks and the
  idle ranks take the eigenvalues by a broadcast; `-DLGH_WITH_ELPA=ON` + `ELPA_ROOT` (or pkg-config); nb must be a power of two.
  test_glr PASS at n = 1, 2, 4, 8: ELPA two-stage and one-stage give pdsyevd's kept count, spectrum (1e-10) and solve (1e-8),
  an extension 30 -> 40 under ELPA equals the one-shot build, the sub-communicator path (1 x 4 and 1 x 8 at ell 10) matches;
  eigenvectors orthonormal to 2e-15 on every grid.  test_balance / test_deflate / test_prior_cholmod PASS.  docs/architecture.md.
- ymir `example/antarctica`: `--glr-eigsolver 0|1|2`, `--glrd-grid2d` default -1, `[CONFIG] glr-eigsolver=`; IN THE WORKING
  TREE until 2026-10-19, now COMMITTED on h1exp as 9ecacc5a and tagged `diag-elpa-N` (pushed; the -N worktree script needs the tag).  The
  laptop binary is rebuilt with ELPA linked; the ninth-mesh smoke (eigsolver 0 against 2,
  n = 4: ELPA on the 2 x 2 grid) PASSES: the same kept 1628 / 4000, the same raw spectrum and negative count, V orthonormal to
  3e-14 in both arms, the same 39-iteration solve and cost; the pdsyevd arm reproduces the pre-option run exactly (REPORT.md 7.3).
- TACC (Nick; ONLY IF J1 SAYS V):
  ```
  bash $WORK/lgpsf-antarctica/environment/74_elpa_build_IDEV.sh fetch                       # login node: the tarball, sha256-verified
  idev -N 1 -n 48 -m 60; bash $WORK/lgpsf-antarctica/environment/74_elpa_build_IDEV.sh build 2>&1 | tee $WORK/build_elpa.log; exit
  bash $WORK/lgpsf-antarctica/environment/75_elpaN_worktrees_LOGIN_NODE.sh
  idev -N 1 -n 48 -m 120; bash $WORK/lgpsf-antarctica/environment/76_build_elpaN_IDEV.sh 2>&1 | tee $WORK/build_elpaN.log; exit
  DRY=1 bash $WORK/lgpsf-antarctica/results_h1exp/R11_rowfit/elpa_ab.sh && bash $WORK/lgpsf-antarctica/results_h1exp/R11_rowfit/elpa_ab.sh
  # read-out (laptop): common/sync.sh R11_rowfit/g1e-3_it77_elpa_probe_V4_nb64_cap0.02_eig2; then orth_verdict.sh on it
  ```
  (one job, 24 nodes, 3 h: J1's replay with `--glr-eigsolver 2`; `EIG=0 bash elpa_ab.sh` is the control on the same binary.)

## (2026-10-18, morning) THE oneMKL 2025.1 ARM SHOWS THE SAME 2e-2 DEFECT: the MKL version is not the mechanism; next J1 on the -M binary (Q or V?) with the probe's tolerance fixed

**Result (job 3608512, `R11_rowfit/g1e-3_it77_mkl_probe_V4_mkl25.1_defl0`, synced; `mkl_verdict.sh`):** the same build (kept
43868, 1404 negative Ritz values) under oneMKL 2025.1 (every libmkl_* verified from /scratch/projects/compilers/intel25.1/mkl/
2025.1/lib; ScaLAPACK sha256 fbe50a5b... vs 2024.0's d96d738c...) has |U^T U - I| diag max 2.302e-2 (kept col 36637), off max
2.129e-2 (36637, 36629), stiffest-8 1.3e-14, symmetry 6e-12, random vectors positive -- the 2024.0 control's picture (2.0e-2 at
38070 / 37313,37228) to within the worst columns' positions.  THE MODULE SWAP IS NOT A FIX.  What is left (REPORT.md 0.1): a
defect in V from MKL's ScaLAPACK DESIGN common to both versions (the two-stage reduction, its pdstedc, its redistributions), or a
defect in Q (a BCGS2 block) / the T path -- i.e. not MKL at all.  Only a direct measurement separates them: J1's in-place V check
after pdsyevd and its per-block Q checks (the -M binary, NOT BUILT yet: environment/72-73).

**A flaw of the probe design, found on this run:** `--forcing-g0` prints the run's reference (4.938964) but iteration 0 of a cold
restart runs at the STAGE CAP (`Optimization iter 0, rtol 5.000000e-01`: the strategy is not consulted at i = 0, ant_optimize.c),
and the run stopped after ONE Newton iteration although ITS=2 was asked, so no solve ran at the run's ~2e-2 and the flag could not
show (2 CG iterations, CONVERGED_RTOL).  The basis check is unaffected.  Fixed in run.sh's probe mode (below): CAP=0.02 lowers
both stage caps so iteration 0 runs at rtol 0.02 like the run's iterations 73-77.

**The restart tolerance is FIXED in ymir (h1exp, 2026-10-18, Nick: "you can fix it now"):** with --forcing-g0, iteration 0 now
takes the stages' power-forcing rule (|g|/|g0|)^p capped by --cg-rtol-init; cold starts bitwise unchanged.  Laptop smoke (ninth mesh,
the gamma 1e-3 MAP bank, reference 0.5434): rel_g 2.0e-7 -> rtol 4.43e-4, CG 39 its converged; cold start 0.5 as before
(maintainer's notes, not public).  Any binary built from ymir h1exp HEAD has
it (the next tag); the -L / -M binaries do not, so the probes keep CAP=0.02 (equivalent in effect: both give iteration 0 the run's
tolerance; with the fix the value is the forcing's own, 0.035 at iterate 77).

**Next (Nick):**
```
cd $WORK/lgpsf-antarctica && git pull
bash environment/72_diagM_worktrees_LOGIN_NODE.sh
idev -N 1 -n 48 -m 120
bash $WORK/lgpsf-antarctica/environment/73_build_diagM_IDEV.sh 2>&1 | tee $WORK/build_diagM.log   # every string count > 0
exit
cd $WORK/lgpsf-antarctica/results_h1exp
DRY=1 NBS=64 CAP=0.02 ITS=3 bash R11_rowfit/orth_ab.sh   # one job; body.sh: --glr-diag-orth 1, --cg-rtol-init 0.02 --strategy-cap2 0.02 --strategy-cap3 0.02, --forcing-g0, nb 64
NBS=64 CAP=0.02 ITS=3 bash R11_rowfit/orth_ab.sh          # ITS counts the initial state solve as iteration 0: ITS=3 = TWO CG solves (job 3608512's ITS=2 gave one)
```
Read-out when it lands: `common/sync.sh R11_rowfit/g1e-3_it77_orth_probe_V4_nb64_cap0.02` then `bash R11_rowfit/orth_verdict.sh`
(Q DEFECTIVE: a BCGS2 block's own Gram >= 1e-10; V DEFECTIVE: the pdsyevd line >= 1e-10) and the solve: INDEFINITE_PC or a NEGATIVE
PC-WATCH at rtol 0.02 = the symptom reproduced.  Then: V defective -> an eigensolve without MKL's ScaLAPACK (netlib over MKL BLAS,
or lgpsf-hessian branch probe-eigsolver's pdsyev); Q defective -> the BCGS2 block (CholQR2 on a degenerate panel: the jitter
counts and min G_ii / max G_ii on the [GLR-DIAG] line say which panel).

## (2026-10-17, done 2026-10-18: the arm ran) THE NEWER-oneMKL ARM: `R11_rowfit/mkl_ab.sh` (two jobs, mkl 25.1 and 26.0, the same replay as J1)

**Why.**  The systematic review of the 1e-3 INDEFINITE_PC (the maintainer's notes,
not public, 2026-10-16/17) concludes: the flag is a gross (1e-2..1e-1) negative direction of
the applied preconditioner, not roundoff; the library's own code is clean (ASan, block-cyclic indexing audit, the reference
ScaLAPACK D&C audited sound); the leading suspect is MKL 2024.0's pdsyevd -- Intel has acknowledged a wrong-result bug in that
version's ScaLAPACK P?GEMM on offset sub-matrices (Intel Community forum, "ScaLAPACK P?GEMM subroutines return wrong results under specific conditions", Nov 2024 - Jan 2025) (the D&C back-transformation inside pdstedc is such calls), and its own
two-stage reduction (pdsyrdb/pdsbrdb, the 2026-10-04 crash's routines) is what runs at n 48000: TACC's libmkl_scalapack_lp64.so.2
is byte-identical to the one examined on the laptop (sha256 d96d738c..., Nick 2026-10-17), and a debugger's backtrace showed that it discards the caller's
1 x 1152 / nb 64 grid, re-grids to 36 x 32 with nb 48 and takes the two-stage path (so J2's nb 32 tests only the redistributions).
Stampede3 has `mkl/25.1` and `mkl/26.0` (2025.1 is the release after Intel's promised fix).  The arm: the SAME binary, the same
iterate-77 replay as orth_ab.sh's nb-64 job, with the newer oneMKL's libraries first on LD_LIBRARY_PATH at run time (the
sonames are stable; the binary has no MKL RPATH).  No rebuild.  24 nodes, skx, 3 h each, ~75 SU each.

**Mechanics** (common/oneshot.sh `ONESHOT_ENV`, run.sh `MKLVER`/`MKLLIB`): the override is applied after env.sh's module chain
(which loads mkl/24.0) and BEFORE lga_env_check, so env_check.txt records the resolved libraries; the job stops before ibrun
unless EVERY libmkl_* line of ldd resolves from the override directory (a mixed MKL would be worse than either).  The slurm
.out shows "MKL override: <dir>" and "MKL override OK".  The binary: the -M probe trees by default (environment/72-73; if not
built yet, build them, or point MKL_YMIR_REPO / MKL_LGH_REPO at the -L trees: then [GLR-BASIS] and [PC-WATCH] decide, no [GLR-DIAG]).

```
cd $WORK/lgpsf-antarctica && git pull
# the library directories (2026-10-17: /opt/intel/oneapi/mkl holds only 2024.0; mkl/25.1 lives under gcc/15.1.0, mkl/26.0 under
# gcc/16.1.0 -- find them in SUBSHELLS, loading gcc/15 in the submitting shell would unload impi/21.9):
( module load gcc/15.1.0 mkl/25.1 >/dev/null 2>&1; echo "25.1: $TACC_MKL_LIB"; ls $TACC_MKL_LIB/libmkl_{scalapack_lp64,blacs_intelmpi_lp64,intel_lp64,sequential,core,gf_lp64,gnu_thread}.so.2 )
( module load gcc/16.1.0 mkl/26.0 >/dev/null 2>&1; echo "26.0: $TACC_MKL_LIB"; ls $TACC_MKL_LIB/libmkl_{scalapack_lp64,blacs_intelmpi_lp64,intel_lp64,sequential,core,gf_lp64,gnu_thread}.so.2 )
# the -M binary, if not built yet: bash environment/72_diagM_worktrees_LOGIN_NODE.sh; idev -N 1 -n 48 -m 120;
#   bash $WORK/lgpsf-antarctica/environment/73_build_diagM_IDEV.sh 2>&1 | tee $WORK/build_diagM.log; exit
cd $WORK/lgpsf-antarctica/results_h1exp
# 2026-10-17: 25.1 = /scratch/projects/compilers/intel25.1/mkl/2025.1/lib (every layer present; the driver's default now);
# 26.0 (/scratch/projects/compilers/intel26.0/mkl/2026.0/lib) lacks libmkl_gf_lp64 / gnu_thread / sequential .so.2 -> NOT a
# run-time swap, dropped.  ONE job:
# the -M binary is not built (2026-10-17): run the arm on the -L binary of the defl A/B (the deflation pinned to 0 = the defl0 control):
export MKL_YMIR_REPO=$WORK/ymir-uqice-L MKL_LGH_REPO=$WORK/lgpsf-hessian-L
DRY=1 bash R11_rowfit/mkl_ab.sh      # one dir g1e-3_it77_mkl_probe_V4_mkl25.1_defl0; body.sh: the override block before lga_env_check, --glr-extend-deflate 0, --forcing-g0 4.938964e+00
bash R11_rowfit/mkl_ab.sh
unset MKL_YMIR_REPO MKL_LGH_REPO
bash R11_rowfit/orth_ab.sh           # OPTIONAL but recommended: NBS=64 -> the 2024.0 control at the run's rtol (the defl0 probe is the control otherwise)
```
SUBMITTED 2026-10-17 (Nick): job 3608512, `R11_rowfit/g1e-3_it77_mkl_probe_V4_mkl25.1_defl0` (the -L binary d994b28f / 6182183,
deflation pinned to 0, oneMKL 2025.1 = /scratch/projects/compilers/intel25.1/mkl/2025.1/lib, its libmkl_scalapack_lp64.so.2
sha256 fbe50a5b... against 2024.0's d96d738c...), 24 nodes, skx, 3 h, pending on priority.  At job start the .out must show
"MKL override OK: every libmkl_* resolves from /scratch/.../2025.1/lib" and env_check.txt the 2025.1 paths.
When it lands: `common/sync.sh R11_rowfit/g1e-3_it77_mkl_probe_V4_mkl25.1_defl0` (and `_orth_probe_V4_nb64` if run), then
`bash R11_rowfit/mkl_verdict.sh`.  Criteria (fixed now): CLEAN = [GLR-BASIS] diag and off max <= 1e-11 AND no INDEFINITE_PC AND
no NEGATIVE at the run's rtol -> MKL 2024.0's pdsyevd convicted, the production fix is the module swap + a rerun of the affected
sweep points (g1e-3; g3.16e-3's basis is then suspect too); DEFECT = ~2e-2 at the same ranks -> the version-specific candidates
are dead, next the pdsyev arm (lgpsf-hessian branch `probe-eigsolver` c91f7c4: opts.eigsolver, the per-column V listing, the
Gershgorin positivity fields; needs the ymir option `--glr-eigsolver`) or netlib ScaLAPACK over MKL BLAS; env check FAILED on an
unresolved libmkl_* -> that oneMKL lacks a layer the binary links: relink the antarctica example with that module, or the other version.


## >>> START HERE (2026-10-16, evening). THE KEPT-BASIS DEFECT PROBE IS READY: `R11_rowfit/orth_ab.sh` (tag `diag-orth-M`), two jobs, Q or V? <<<

**What it decides.** The kept basis is U = Q V. At iterate 77's build it has a 2e-2 defect (the block of 2026-10-16 below).
Two factors could carry it:
- **Q**, within a BCGS2 block: the old x new block measured clean, the blocks' own Gram never was;
- **V**, from MKL pdsyevd at n 48000 on 1 x 1152 (402 ranks own no block of T).

The laptop reproduces neither.

**The binary `diag-orth-M`** (ymir 0bf9810c on h1exp, lgpsf-hessian e51ac18; lgpsf fef583e, ellipsoid_tree b96414c unchanged;
the extension at tags G-J's default):
- `--glr-diag-orth 1` prints [GLR-DIAG]:
  - after every BCGS2 call: the block against itself and against the columns before it (streamed), plus the CholQR jitter
    events, which are otherwise silent;
  - after every pdsyevd: the eigenvector columns' norms and |V^T V x - x|, in place.
- [GLR-BASIS] now also prints the eigenvalues at the worst columns.
- Validated on the laptop:
  - it catches a known 1.8e-11 cross-block defect (equal to check_extend's);
  - test_glr exercises it (18 / 18 pass);
  - a ninth-mesh smoke with every knob prints all lines.
- The "Memory balance" abort at ymir_finalize after "Done optimizing" in one-iteration laptop runs is pre-existing.

**The jobs** (`R11_rowfit/orth_ab.sh`): the replay of iterate 77 (seed 20260882, FULL=0, one build at 48k, the basis check over all
kept columns, ITS = 2 with [PC-WATCH]), now WITH THE RUN'S FORCING. MODE=probe passes `--forcing-g0` from the run's own log
(4.938964), so the solves run at rtol ~2e-2 like iterations 73-77, not at the cap 0.5 that limited the L probes to 2 CG its.
- nb 64 (production): Q or V?
- nb 32 (1500 blocks >= 1152 ranks, none empty): does the layout matter?

24 nodes, skx, 3 h each, ~150 SU at most.

```
cd $WORK/lgpsf-antarctica && git pull
bash environment/72_diagM_worktrees_LOGIN_NODE.sh
idev -N 1 -n 48 -m 120
bash $WORK/lgpsf-antarctica/environment/73_build_diagM_IDEV.sh 2>&1 | tee $WORK/build_diagM.log   # every string count > 0
exit
cd $WORK/lgpsf-antarctica/results_h1exp
DRY=1 bash R11_rowfit/orth_ab.sh      # first line: ymir-uqice-M (0bf9810c), lgpsf-hessian-M (e51ac18); two dirs _nb64 / _nb32
bash R11_rowfit/orth_ab.sh
```

The dry run should show, in each body.sh: `--forcing-g0 4.938964e+00`, `--glrd-block 64` / `32`, `--glr-diag-orth 1`,
`--load-beta ...it77`, and no `--glr-extend-deflate`.

When they land:
```
common/sync.sh R11_rowfit/g1e-3_it77_orth_probe_V4_nb64
common/sync.sh R11_rowfit/g1e-3_it77_orth_probe_V4_nb32
bash R11_rowfit/orth_verdict.sh
```
Criteria, fixed now; a clean factor is ~1e-14:
- Q DEFECTIVE if a BCGS2 block (own diag / off, or against the columns before) is >= 1e-10. The line names the call (build /
  extension, power / final / bordering), its columns and its jitter count.
- V DEFECTIVE if a pdsyevd line is >= 1e-10.
- A V defect that disappears at nb 32 points at ranks owning no block of T.
- The symptom is read on PC-WATCH / INDEFINITE_PC at the run's rtol.

## >>> (2026-10-16) THE 1e-3 INDEFINITE_PC: THE EXTENSION DIAGNOSIS IS REFUTED; a 2e-2 defect in the kept basis is CONFIRMED at scale, its source OPEN; Fix 1 is OPT-IN again. <<<

**The A/B (jobs 3603262 defl0 / 3603264 defl1, `R11_rowfit/g1e-3_it77_probe_V4_defl{0,1}/`; read on TACC 2026-10-16):**
- **The replay is faithful.** Build 1 of defl0 reproduces the production build at iteration 77: kept 4000 / 7998 / 15981 /
  31788 / 43868 per rung (production 4000 / 7998 / 15982 / 31791 / 43868); t_F per rung within 2%.
- **D1 FAILS:** the old x new block of Q^T Q is 5e-17 .. 1.2e-16 at every rung, in BOTH arms. The extension mechanism of the
  2026-10-15 block below is NOT what happens at scale.
- **But the kept basis IS defective,** in both arms (lgh_glr_check_basis over all kept columns):
  - defl0: |U^T U - I| diag max 2.0e-2 (col 38070), off max 2.0e-2 (37313, 37228);
  - defl1: 2.4e-2 (37930), 2.0e-2 (37779, 37930);
  - the stiffest 8 columns are clean (1e-14); the 10 kept-direction forms through the full apply are exact (1e-8 / 1e-7);
    the random-vector checks are exact (Z / Z^T consistent).
  The defect sits in the low-|lam| Ritz columns (|lam| rank ~37-38k of 43.9k), at the same ranks in both arms. Deflation
  changes nothing about it.
- **The replay could not show the symptom.** The probe passes no `--forcing-g0`, so its solves ran at the cap rtol 0.5
  (2 CG its), against production's ~2e-2 (g0 = 4.938964). That was a flaw of the probe mode, which I reused unchecked.
  The rerun needs `--forcing-g0 4.938964`.
- The deflated arm's overhead measured as predicted: +325 s per 48k build.

**The laptop campaign of 2026-10-16** (maintainer's notes, not public):
- **Nothing reproduces the 2e-2 defect.** The real library with the CHOLMOD prior (delta 1e-8) at lam_max 1.78e8 was run at
  N 1e4 -> 4e4 and ladder to 3000 at production's kept/ell 0.91. It was also run with ranks owning no ScaLAPACK block (2 of 8,
  4 of 16, via a large nb), with the reference and with MKL ScaLAPACK. Everywhere: Q and U orthonormal to ~1e-14, Phi exactly
  SPD, CG with no negative r'Pr, and no CholQR jitter in any orthogonalization (instrumented copy).
- **pdsyevd alone is clean** (MKL and reference, n <= 2400, up to 64 ranks incl. empty ones, tight eigenvalue clusters):
  V orthonormal to ~1e-14.
- **Retracted:** an apparent pdsyevd failure at >= 32 ranks was an artifact of my test program's gather to rank 0.
  pdsyevd's own columns were exact when checked locally.
- **The prior's shift (Nick's question):**
  - delta 1e-8 enters only through lam_max (which sets the margin c / sqrt(lam_i lam_j)), not through the measured
    defect: U^T U involves Q and V only.
  - The prior's numerics were measured clean in the probe.
  - Tag G (also delta 1e-8; albmap_75, 8 nodes) reached lam_max 1.5e9 with no flag.
  - So delta is an amplifier, not a source.

**Code:** Fix 1 is OPT-IN again: lgpsf-hessian a53199a (extend_deflate default 0; tests 18 / 18), ymir 1dc2eeae
(`--glr-extend-deflate` default 0).  The -L test binary (tag diag-defl-L) keeps default 1, but the probe passes the setting
explicitly.  The binary of record stays tag J.

**ADOPTED (Nick, 2026-10-16): D5a, delta = 2e-7 km^-2** (= mu_2 / 2, mu_2 = 4.18e-7 on albmap_40; the decision and its
reasoning in H1EXP-PLAN.md D5a).
- At 1e-8 the near-constant mode was the pencil's top eigenvector (lam_max ~ 1/delta; ninth mesh 5.9e8 -> 3.0e7).
- Prepared on branch `config-delta-2e-7` (600e457: the ini, env.sh's delta check, the docs, D5a). It merges at the next
  tag, with ymir's example copy of the ini.
- main stays at 1e-8 until then, so probes can replay the runs of record.
- A new configuration: the B1 sweep and everything downstream rerun at 2e-7.

**OPEN (undecided; Nick):**
- (1) THE SOURCE of the defect: Q within a rung's block (CholQR) or V (MKL 2024 pdsyevd at n 48000 on 1 x 1152, Intel MPI,
  the real T).  Proposed: two build-only probes submitted together (~70 SU):
  - J1: nb 64 with instrumentation -- each block's own |Q^T Q - I| and jitter count per BCGS2, a cheap V check after
    pdsyevd (column norms + |V^T V x - x|), plus `--forcing-g0`;
  - J2: the same with nb 32 (1500 blocks >= 1152 ranks, no rank empty).
- (2) The SPD-for-any-basis apply (the earlier thread's two-projection filter) as a guard, independent of (1).
- (3) The B1 redo question: the block "IF THE A/B CONFIRMS" below was conditioned on the extension diagnosis and is MOOT as
  written; it returns once the defect's source is known.

---

## (SUPERSEDED 2026-10-16 -- the A/B refuted this diagnosis; kept for the record) START HERE (2026-10-15, afternoon). THE 1e-3 INDEFINITE_PC: DIAGNOSIS = the GLR's INCREMENTAL EXTENSION; FIX 1 (deflated extension) is implemented, ON by default, and READY FOR ITS TACC A/B (`R11_rowfit/defl_ab.sh`, tag `diag-defl-L`).

**Diagnosis (a fresh investigation, from the code and laptop experiments; maintainer's notes,
not public):** the applied preconditioner Z^-T M^1/2 [f_c I + U diag(f - f_c) U^T] M^1/2 Z^-1 is SPD for ANY
orthonormal U and lam >= 0; the CHOLMOD Z solves and the filter's rounding are orders too small to flip it, so the question is U's
orthonormality (a defect above ~c / sqrt(lam_i lam_j) between two kept directions makes it indefinite).  What separates the failing
run from every clean one is not rank or lam_max but HOW THE BASIS IS BUILT: tag G at gamma 1e-3 / 3.16e-4 / 1e-4 (lam_max up to
1.3e9, all rank-capped at 48k) built ONE-SHOT after iteration 0 and never flagged (CG solves up to 65 its); tag J climbs the fixed
ladder 4k -> 8k -> 16k -> 32k -> 48k by INCREMENTAL EXTENSION in every build (tag I's memory redesign).  Within the tag J run the
flags switch on as the last rung (32k -> 48k) turns to noise: Ritz values below the cut at 48k 123 -> 311 -> 1537 -> ~4100 over
builds 2 -> 5+, flags 0 / 0 / 1 of 12 / nearly every solve, lam_max flat at 1.7-1.8e8.  Mechanism, REPRODUCED WITH THE TAG'S OWN
CODE on the laptop (lgpsf-hessian ae94a7f, CHOLMOD A_IS_R prior with delta 1e-8, lam_max 1.78e8): an extension's power pass runs on
the new block alone, F orth(F Omega_new) is dominated by the modes the old basis already holds, and with this near-singular prior
F's rounding lands in exactly those stiff directions -- so the new columns are numerically inside span(Q_old), and BCGS2 leaves
|Q_old^T Q_new| at 2.3e-9 (one-shot: 3.6e-15), concentrated against the STIFFEST old column.  Deflating the power pass against the
old basis (fix 1) or a third BCGS sweep (fix 2) both bring it to 8e-17.  NOT shown on the laptop: the sign flip itself (at that
size the defective columns couple too weakly; production's N x 120, ell x 40 and ~12k kept columns in the last rung are the gap) --
the A/B below decides it.  Consistent with the record: the tag I 3.16e-3 run also extended to 48k but at lam_max 5.9e7 never
flagged (the margin scales steeply with lam_max); albmap_75's 48k / 64k builds (tags F / G) were one-shot.

**Fix 1, implemented (Nick, 2026-10-15: "do Fix 1, an option, on by default"):** lgpsf-hessian `lgh_glr_opts_t.extend_deflate`
(DEFAULT 1: each power pass of the new block is projected twice against Q_old before its orthonormalization -- a block-Krylov
extension, no longer span-equivalent to the one-shot build; 0 = tags G-J) and `check_extend` (default 0: max |Q_old^T Q_new| after
the rung, `report->ext_orth_max`); docs (glr.h, architecture.md); tests: test_glr's extension checks in both modes (deflated: the
old x new block < 1e-12), test_balance's exact-equivalence check pinned to extend_deflate = 0; 18 / 18 PASS at n = 1 / 2 / 4.  ymir
(`example/antarctica`): `--glr-extend-deflate` (default 1), `--glr-check-extend` (default 0; "ext |Q_old^T Q_new|" on the
`[PENCIL-GLRD-ADAPT]` step line), `[CONFIG]` gains `glr-extend-deflate=` (appended; env.sh's checks match fields anywhere).
Laptop: the patched library with deflation OFF reproduces the tag code bit for bit (kept 562, ext 2.299e-9 at the last rung); ON:
ext 2-4e-16 at every rung, the same kept rank and CG counts.  Cost at production scale: two more projection sweeps of the new block
per rung, ell1 / (ell1 + k_new) of the rung's own orthogonalization time (2/3 at 32k -> 48k): ~+300-350 s per 48k build, ~7%
(from iteration 73's [PENCIL-GLRD-TIME] orth rows; first written here as ~5%).  The campaign's binary of record stays tag J (the
sweep of record is unchanged); the fix enters the next tag.

**THE TACC TEST (`R11_rowfit/defl_ab.sh`; two jobs, the -L binary):** the replay of job 3602137 (iterate 77 of B1_sweep/g1e-3, its
probe seed 20260882, FULL=1: two builds at the 48k ceiling each followed by lgh_glr_check_basis over every kept column, 4 Newton
iterations with [PC-WATCH]) in two arms that differ only in `--glr-extend-deflate`: defl0 (tags G-J; the control, where the defect
and the flag should appear) and defl1 (the fix); both with `--glr-check-extend 1`.  24 nodes, skx, 4 h each.  Job 3602137 (the -K
binary, the same replay as defl0 without the extension check) was CANCELLED by Nick (2026-10-15); defl0 supersedes it.  Tags
`diag-defl-L` pushed 2026-10-15: ymir d994b28f (h1exp), lgpsf-hessian 6182183; lgpsf fef583e and ellipsoid_tree b96414c unchanged
(the -I trees).  Criteria (fixed before the runs; `R11_rowfit/defl_verdict.sh` prints the numbers and the guide verdicts):
DIAGNOSIS CONFIRMED by defl0 when D1 ext at the last rung >= 1e-11, D2 [GLR-BASIS] stiffest-8 >= 1e-9 or a kept-direction form off
by > 1e-3 or NOT POSITIVE, D3 (the symptom) INDEFINITE_PC or a NEGATIVE [PC-WATCH] (absence in only 4 solves does not refute);
FIX CONFIRMED by defl1 when F1 ext <= 1e-13 at every rung, F2 [GLR-BASIS] off max <= 1e-11 and every form within 1e-4 (a clean build shows ~eps lam/c), F3 no
INDEFINITE_PC and no NEGATIVE, F4 kept and lam_max within 5% of defl0's and comparable CG counts; REFUTED if defl0 is clean (ext
<= 1e-13, [GLR-BASIS] clean) and still flags.
```
cd $WORK/lgpsf-antarctica && git pull
bash environment/70_diagL_worktrees_LOGIN_NODE.sh
idev -N 1 -n 48 -m 120
bash $WORK/lgpsf-antarctica/environment/71_build_diagL_IDEV.sh 2>&1 | tee $WORK/build_diagL.log   # every string count > 0
exit
cd $WORK/lgpsf-antarctica/results_h1exp
DRY=1 bash R11_rowfit/defl_ab.sh                    # look: two jobs, _defl0 / _defl1, --glr-extend-deflate 0 / 1
bash R11_rowfit/defl_ab.sh
```
SUBMITTED 2026-10-15 (Nick): jobs 3603262 (defl0, submitted first) and 3603264 (defl1), 24 nodes, skx, 4 h, pending on priority
(each run directory's manifest.md has its job id).  The first dry run had refused the -K binary: a shell still exporting
LGA_YMIR_REPO=...-K won over defl_ab.sh's default; fixed in c9b26ec (defl_ab.sh sets the -L trees unconditionally).
When they land: `common/sync.sh R11_rowfit/g1e-3_it77_probe_V4_defl0` and `_defl1`, then `bash R11_rowfit/defl_verdict.sh`, and I
read them.

**(MOOT as written, 2026-10-16: the A/B refuted the diagnosis this block was conditioned on; see the block of 2026-10-16.)
IF THE A/B CONFIRMS: REDO THE B1 SWEEP -- UNDECIDED (Nick's reasoning and my SU assessment, 2026-10-15; nothing decided, nothing
queued).**  Nick's reasoning:
- (1) The L-curve's gamma is settled at 1e-2. Every run but g1e-3 converged to rel_g 1e-5, and g1e-3 went far enough that the
  L-curve will not move appreciably. So the runs blocked on gamma can be queued once the fix is verified.
- (2) B1 is also the timing and scaling record. So g1e-3 must be redone with the fix. g3.16e-3 must be too: it reached the same
  48k ceiling by extension, and although it never flagged, an impaired performance cannot be ruled out.
- (3) g1e-2 carries the highest bar: it is the L-curve run everything depends on and the one the two planned repeats are
  compared with. Impaired performance there would confound that comparison, so it is redone.
- (4) 1e0 .. 3.16e-2 are cheap: redo them for consistency.

SU (1 SU = 1 skx node-hour; 24 nodes as before; from each run's mem_node0.txt span and run.log):

| run | as run | SU charged | redo estimate | basis |
|---|---|---|---|---|
| g1e0 | tag I, 25 its, 2.0 h | 48 | ~48 | the ladder never reaches its last rung |
| g3.16e-1 | tag I, 23 its, 2.4 h | 57 | ~57 | " |
| g1e-1 | tag I, 19 its, 2.8 h | 68 | ~69 | " |
| g3.16e-2 | tag I, 24 its, 3.8 h | 91 | ~92 | " |
| g1e-2 | tag J, 32 its, 8 builds, 8.6 h | 206 | ~210 | builds stop at the 32k rung; +~1 min each |
| g3.16e-3 | tag I, 51 its, 9 builds, 14.3 h | 344 | ~360 | 9 builds at the 48k ceiling, +~6 min each |
| g1e-3 | tag J, 48 h wall at ~80 its, not converged | 1,152 | 590 / 840 / 1,152 | below |
| total | | 1,966 | ~1,430 / ~1,680 / ~1,990 | |

g1e-3 is the uncertain one:
- 35.6 of its 42.5 logged hours were 26 GLR builds. From iteration 36 on it rebuilt after almost every flagged solve, and from 67
  at every iteration, at ~1.3 h per ceiling build. Without the flags, expect one build per ~8 iterations, as in g3.16e-3 and tag
  G's 1e-3.
- But gamma 1e-3 converges slowly regardless. Tag G's 1e-3 on albmap_75 had no flags and was still at |g| 1.9e-2 after 78
  iterations, with 28 operator negative-curvature exits. Tag J's run was at 2.5e-3 at 75 and needs 4.9e-5. g1e-3 and g3.16e-3
  tracked each other through iteration ~45 at the same wall time.
- Scenarios, at ~1.4 h per ceiling build (fix included) and ~0.13-0.14 h per iteration for solve and line search:
  - ~80 its / 10 builds: ~24.5 h, ~590 SU. Optimistic: neither gamma 1e-3 run on record converged by ~80.
  - ~110 its / 14 builds: ~35 h, ~840 SU. The central estimate.
  - >= ~150 its: the 48 h wall, 1,152 SU, a capped point again.
- Plus the gate for the new tag: 1 skx-dev node, <= 2 h, <= 2 SU.

Open decisions (UNDECIDED):
- (a) A new binary of record with the fix (e.g. `paper-det-K`): the four tags, the laptop gates, a TACC gate reference. The
  downstream runs blocked on gamma build at 1e-2 through the same extension path, so they would wait for this tag, not only for
  the A/B.
- (b) If g1e-3 caps again: accept a capped point (D11), or continue from its bank (~+300-600 SU). Decide before submission,
  since g1e-3 is in the sweep for timing.
- (c) --glr-check-extend in the redo. My lean: off (a GEMM sweep per rung inside the timings that go in the paper; the A/B
  measures the defect directly). On for g1e-3 alone would be a cheap witness at the gamma where it mattered, at the price of a
  slightly inconsistent timing record.
- (d) Whether to redo the whole sweep as in (1)-(4) at all: Nick's reasoning above, not yet confirmed.

## >>> START HERE (2026-10-12, evening). TAG J (`paper-det-J`) = tag I + the failed-trial fix: two tag I sweep runs (1e-2, 1e-3) were ABORTED by tag I's own NaN guard at a line-search trial; the fix is in ymir `b98eac11`, gated on the laptop (ALL FOUR GATES PASS, 2026-10-13) and TAGGED `paper-det-J` on all four repos; 1e-2 and 1e-3 are RERUN on tag J, the four completed tag I runs stand, 3.16e-3 runs on. <<<

**The sweep's outcome on tag I (jobs 3590597-3590603, 2026-10-12):** 1e0, 3.16e-1, 1e-1, 3.16e-2 COMPLETED (synced); 1e-2 (job
3590601) DIED at Newton iteration 23 and 1e-3 (3590603) at iteration 16, both with "Abort: state solve: non-finite norm ratio ...
before the line search -- stopping" -- B4's guard in `ant_state.c`; 3.16e-3 (3590602) still running (iteration 30 at 19:30 Central,
cost 1546.8 at iteration 15, 20 backtracks so far, trial friction at most 1.7e13).  The anatomy (`GLR-MEMORY-REDESIGN.md` section 9):
the CG for the Newton direction stopped by the budget with its residual still growing (1e-2: 8 iterations, 0.52 -> 1.63), the
alpha = 1 trial's friction field at 1.4e34 (1e-3: 5.4e30), the Stokes solve at that trial non-finite (a zero Newton step / a NaN
step), the guard aborted the run.  Tag H met the same kind of trial (friction 7.4e14 at 1e-2, iteration 18) and backtracked to
alpha 0.5.  The four completed runs and every tag H run have no stalled or non-finite trial (`true_rtol 1.000000e+00`: 0, `nan`: 0),
so the fixed binary follows their paths exactly: THEY STAND.  Nick: "Absurd friction value is ok temporarily if it goes away upon
backtracking line search.  Even nan or inf is ok if backtracking can fix it."

**The fix (ymir `b98eac11` on h1exp, pushed; `example/antarctica`: ant_state.c, ant_objective.c, ant_optimize.c/.h, ant_params.h,
ant_map_solve.c; reviewed by Nick):** the state solve never aborts; a non-finite entry residual, Newton step or exhausted inner
line search sets `params->state_solve_failed` (a `[STATE-FAIL]` line; the state stays at its last finite iterate); `ismip_cost`
returns +inf; the Armijo search rejects the trial and halves the step; a trial whose friction is not finite is rejected before any
solve; an exhausted outer search keeps the last accepted iterate and its cost.  Aborts stay only at the initial cost and the
synthetic observations.  `--armijo-alpha0` (default 1 = the paper's search) starts the search at a chosen step, to provoke the
rejection paths in a test; `[CONFIG]` ends in `armijo-alpha0=1` (env.sh asserts it; the binary must contain `STATE-FAIL`).

**Laptop checks (maintainer's notes, not public):** ninth-mesh CHOLMOD run IDENTICAL to tag
I's (kept 222 of 4000, qcE 0.1493, nnz 276,821, R-consistency 2.837e-16, six costs to seven digits; `G0_gate/cholmod_laptop_n4.ref`
rewritten, tag I's kept as `_tagI.ref`); the PROVOKED run (`--armijo-alpha0 1e3`: a first trial of 500) CONVERGED to the same final cost as the unprovoked run, 5.175624e+01 (misfit 4.103473e+01), in 59 Newton iterations and 606 line-search trials: 19 trials rejected for infinite friction
before any solve, every finite-friction trial (one at 3.4e243) solved to a finite cost and was rejected by Armijo or accepted, 0
`[STATE-FAIL]`, no abort (3 h 58 min: the 1000x first step costs ~10 backtracks per iteration); the end-to-end V4 run follows tag
I's path (15 iterations, builds 0 / 8 / 11, kept 222 / 688 / 636, cost 51.75624; the costs identical to every printed digit through
iteration 8 and to 6-7 digits after the iteration-8 build; totals 145 / 17044 / 60 against 17041); the golden PIG run's final line
IDENTICAL (7.691326 / 1.058458 / 6.632868; kept 739 / 1807 / 2158; totals 112 / 22572 / 200 against 22571; `G0_gate/golden_tagJ_n4.fp`,
`golden_tagJ_vs_tagI_laptop.txt`).  ALL FOUR GATES PASS (chain 19:44-00:58; maintainer's notes, not public).  NOT
exercised on the laptop: the state-solver failure path itself (`ismip_state_fail`, the +inf cost from the flag; 0 `[STATE-FAIL]` in all
four runs) -- the ninth-mesh Stokes solve converged at every finite friction, where the continental one at 1e34 did not.  Reviewed
instead: the friction max / min are global reductions (every rank takes the same branch); the new exits set `zero_step` and break
where the old stagnation exit does, so the bookkeeping after the loop is unchanged; a rejected trial's state is replaced by the
accepted iterate's before the next trial, and a non-finite warm start gets the cold start.  Its first live exercise is the rerun,
where tag I died at exactly those trials: a bug there costs no more than tag I already did.  TAGS `paper-det-J` CUT AND PUSHED
2026-10-13 on all four repos (ymir b98eac11, lgpsf fef583e, lgpsf-hessian ae94a7f, ellipsoid_tree b96414c); `retire_tagI.sh` run on
the laptop's synced copies (g1e-2 / g1e-3 -> `*_tagI`, the tag I gate outputs -> `*_tagI`).

**Plumbing (lgpsf-antarctica, this commit):** environment/66 (the `ymir-uqice-J` worktree; the libraries' -I trees re-tagged, no
new ctest), 67 (the build; checks `STATE-FAIL`, `armijo-alpha0`, "trial rejected"); env.sh -> `ymir-uqice-J`, the string and
`[CONFIG]` checks extended; flags.sh `CONFIG_ROWFIT_J`; B1 / R2 / R3 refuse a tree other than `-J`; `retire_tagI.sh` (the two
crashed runs -> `*_tagI`, the tag I gate's outputs -> `*_tagI`; the four completed runs UNTOUCHED; `RETIRE_316=1` adds 3.16e-3);
verdict.sh compares with `golden_tagJ_n4.fp` and the tag I TACC CHOLMOD log `cholmod_n4_tagI.log`; README (the mixed-tag sweep).

**TACC, in this order (Nick); the tags exist (cut and pushed 2026-10-13):**
```
cd $WORK/lgpsf-antarctica && git pull
bash results_h1exp/retire_tagI.sh                                   # g1e-2 / g1e-3 -> *_tagI, the tag I gate outputs -> *_tagI; the four completed runs stay
bash environment/66_tagJ_worktrees_LOGIN_NODE.sh                    # ymir-uqice-J at b98eac11 tagged paper-det-J; lgpsf-I / lgpsf-hessian-I / ellipsoid_tree-I carry both tags
idev -N 1 -n 48 -m 120
bash $WORK/lgpsf-antarctica/environment/67_build_tagJ_IDEV.sh 2>&1 | tee $WORK/build_tagJ.log   # the three new strings > 0, one libcholmod, the sha256
exit
cd $WORK/lgpsf-antarctica/results_h1exp/G0_gate && sbatch gate.slurm                             # skx-dev; verdict PASS naming the tag J binary
squeue -u $USER                                                     # 3590602 (3.16e-3) still running? let it
cd $WORK/lgpsf-antarctica/results_h1exp && GAMMAS="1e-2 1e-3" bash B1_sweep/run.sh             # the rerun, 24 nodes, 24 h / 48 h; self-gated on the new verdict
```
If 3.16e-3 crashes the same way: `RETIRE_316=1 bash results_h1exp/retire_tagI.sh` and `GAMMAS="3.16e-3" bash B1_sweep/run.sh`.
Read-out as before (`sync.sh B1_sweep/g<gamma>`), plus a grep for `STATE-FAIL` / "trial rejected" lines: each is a trial the
old binary would have died on.

**Status 2026-10-13 (Nick ran the block):** `retire_tagI.sh`, 66 OK; the first idev session, on c454-001, FAILED AT ONCE at the module load, before
anything was built -- Lmod: "These module(s) or extension(s) exist but cannot be loaded as requested: impi/21.9, suitesparse/7.9.0"
-- and a second idev on c454-023 built fine (c454-001's module tree again: the 2026-10-09 launch failure of job 3586156 and the tag I gate 3590550, which ran there
on env.sh's snapshot fallback; a third incident on the same node, booted 2026-09-29 -- worth a TACC ticket).  Queued: THE GATE
3594558 on skx-dev -- ON c454-001 AGAIN (the snapshot fallback carried 3590550 there; watch its slurm out for "module load failed" /
"modules from: snapshot" and `verdict.txt` for PASS naming the `ymir-uqice-J` binary); the rerun 3594559 (1e-2, 24 nodes) and
3594560 (1e-3) pending on Priority, each self-gated on the verdict at start (newton_run.sh: PASS for this binary's sha256 runs,
PASS for another binary or FAIL refuses, a verdict still RUNNING or absent runs anyway); 3590602 (3.16e-3, tag I) at 11 h 17 min.

**The TACC gate 3594558 (c454-001, on the snapshot fallback) said FAIL -- on my threshold, not on the method (2026-10-13, synced):**
the golden run's final line IDENTICAL (7.691326 / 1.058458 / 6.632868, 11 iterations as always); the CHOLMOD run: kept 222 of 4000,
|lam|max 2.5179e+06, qcE 0.1493, nnz 276,821, R-consistency 2.874e-16, the shared factor "x 2 copies per node", `[CONFIG]` OK, 0
`[STATE-FAIL]` / "trial rejected", the same 5 line-search trials -- all equal to the tag I gate's run; the four ACCEPTED iterates'
costs equal to every printed digit (494.2159 / 319.1502 / 209.8756 / 191.6764); five of the six cost lines identical; the sixth, the
REJECTED trial at alpha 0.25 in iteration 0, 2.514506e+03 against 2.514509e+03 = 1.19e-6 relative against verdict.sh's 1e-6 (set on
one sample: tag I against tag H, 4.8e-7); and one row of 6279 moved from a fitted to a fixed frame (fit 5462 / fallback 817 against
5463 / 816; nnz and qcE unchanged -- a cross-validation tie at round-off).  Mechanism: the ymir tree was recompiled (libymir's sha256
differs), and with FMA contraction a changed translation unit rounds differently at the last bit; the n = 4 solves amplify that to
1e-7-1e-6, most in a wild rejected trial.  verdict.sh (97258c8) now prints the measured maximum and takes `LGA_GATE_COST_TOL`;
the re-evaluation by hand, recorded in verdict.txt: `cd $WORK/lgpsf-antarctica && git pull && cd results_h1exp/G0_gate &&
LGA_GATE_COST_TOL=1e-5 bash verdict.sh` -> PASS naming the tag J binary (sha256 ee613695...), on which the queued 3594559 / 3594560
self-gate.  PROPOSED for the next tag (Nick's call): the gate compares the ACCEPTED iterates' costs at 1e-6 (the path) and reports
the trials' maximum only.

**DONE 2026-10-13 07:41 UTC (Nick): verdict PASS by hand** ("PASS job none (re-evaluated by hand) ... binary sha256 ee613695... max rel
diff 1.19e-06 over 6 costs ... tol 1e-5"); Nick: "This is just roundoff."  The rerun 3594559 (1e-2) / 3594560 (1e-3) stays queued on
Priority and self-gates PASS at start; 3590602 (3.16e-3, tag I) at 12 h 19 min.  The proposal is ADOPTED (Nick) and IMPLEMENTED in
verdict.sh for the next gate: the accepted iterates ("Optimization cost functional") within `LGA_GATE_COST_TOL` (1e-6) and equal in
number; every cost line, the rejected trials included, compared and REPORTED ONLY (dry test on the synced logs: tag J vs tag I
accepted 0.00e+00 over 4, all lines 1.19e-06 over 6; tag I vs tag H 4.76e-07 / 4.76e-07).  A trap met on the way: `common/sync.sh
G0_gate` copies TACC's whole G0_gate directory over the laptop's, tracked scripts (verdict.sh, gate.slurm) included -- after a sync,
`git status` and `git checkout --` the clobbered scripts before editing them.

**READ-OUT 2026-10-14 (all synced but 1e-3; `B1_sweep/g*`; the sweep of record, MIXED tag I / tag J):**

| gamma | tag | Newton | CG | wall | cost (misfit, regul.) | node-0 peak | plan 4.1 / 4.2 |
|---|---|---|---|---|---|---|---|
| 1e0 | I | 24 | 113 | 2.0 h | 7023.709 (4717.135, 2306.573) | -- | -- |
| 3.16e-1 | I | 22 | 116 | 2.4 h | 4797.645 (3231.141, 1566.504) | -- | -- |
| 1e-1 | I | 18 | 112 | 2.8 h | 3342.048 (2350.365, 991.683) | -- | -- |
| 3.16e-2 | I | 23 | 127 | 3.8 h | 2445.374 (1848.693, 596.681) | -- | -- |
| 1e-2 | J (rerun 3594559) | 31 | 204 | 8.6 h | 1915.721 (1571.429, 344.292) | 98.8 GB | 137 GB / 7.5-9 h |
| 3.16e-3 | I (3590602) | 50 | 412 | 14.3 h | 1615.607 (1423.554, 192.053) | 109.6 GB | 146 GB / -- |
| 1e-3 | J (3594560) | running: iteration 56 at 16 h, cost 1447.569 (1340.010, 107.559), gradient 2.1e-2 | | | | | 159 GB / ~28 h |

Every final cost EQUALS the tag H run's to all seven printed digits (1e0 .. 1e-2: 7023.709 / 4797.645 / 3342.048 / 2445.374 /
1915.721), with different iteration counts (3.16e-1: 22 vs 20; 1e-1: 18 vs 21; 1e-2: 31 vs 30) -- the MAP is reproducible, the
path is not, as on the laptop.  No run has a `[STATE-FAIL]`, "trial rejected" or `true_rtol 1.000000e+00` line: THE REPAIRED
PATH HAS STILL NOT EXECUTED ANYWHERE -- the tag J rerun of 1e-2 took a different path from the crashed tag I run (its trials reached
friction 7e16 and backtracked, as tag H's did at 7e14).  Node-0 peaks well under the plan's heavy-node predictions (98.8 GB
against 137 at 1e-2 -- tag H's 1e-2 was 122.6 GB by the same measure, the memory redesign's gain -- 109.6 against 146 at 3.16e-3).
Walls: 1e-2 at the top of its 7.5-9 h window.  THE L-CURVE (`figures/archive/isaac2015/fig_reg_sweep/lcurve_h1exp_tagIJ_2026-10-14.pdf`, lcurve.py
with the new `--point` for the 1e-3 run quoted from the queue): max curvature at gamma 1e-2, leave-one-out 1e-2 / 1e-2 / 1e-2 /
3.16e-2; the turning per unit arc length rises monotonically to 1e-2 (4.7, 13.4, 18.7, 20.2 deg) -- a bend, not a corner, as
with tag G; the 1e-3 point continues the flat tail.  Read-out A (the choice of gamma) is Nick's when 1e-3 lands.
With the provisional 1e-3 point INCLUDED in the spline (Nick's question, 2026-10-14): the max-curvature point moves from 1e-2 to
0.0083 (an interpolated location between the 1e-2 and 3.16e-3 samples, nearer 1e-2), and returns to 1e-2 as soon as the 1e-3 point
moves along its tail by any amount (misfit -1 % / J_r +2 % up to -8 % / +20 %: corner 0.0100 in every case); leave-one-out with
seven points 0.0083 / 0.0316 / 0.0091 / 0.0116 / 0.0100; the discrete turning per unit arc length now PEAKS at 1e-2 (20.2 deg against
15.3 at 3.16e-3), where before 1e-2 was the last interior point; the last segment's slope -0.106 (1 % of misfit for 10 % of J_r).
It does not change the choice of 1e-2; it closes the tail that made 1e-2 look open-ended.
Refined with the 1e-3 run's convergence history (Nick pasted its 88 cost lines, 2026-10-14): 57 accepted iterates, 31 backtracks;
the tail converges linearly (level fits cost = c + a r^k over windows of 10-30: r 0.81-0.93, 0.07-0.7 of cost left); the misfit's
mean decrement halved from -0.24/it (last 20) to -0.12 +- 0.10/it (last 12); the regularization term is stationary (+0.03 +- 0.08/it).
The end position, bounded by the cost that can only fall (1442-1447.5 by the two models; the pessimistic end = the current decrements
persisting to the 48 h wall, ~112 more iterations at 17 min each): misfit 1332-1340.3 (now 1340.0), regul 107.5-110.4 (now 107.56).
Over that whole box the spline's max curvature lies at gamma 0.0072-0.0100 (0.0083 now): 1e-2 is the nearest sampled gamma in every
case; the discrete turning at 1e-2 (20.2 deg) does not involve the 1e-3 point at all, and the turning at 3.16e-3 is 13.6-15.4 deg in
every case.  Consistency: the chord 3.16e-3 -> 1e-3 has slope -0.106, between the tangent slopes -0.135 and -0.080 that optimality
fixes at its ends (d log J_d / d log J_r = -regul / misfit at a minimizer), so the current iterate already sits where the curve says.
VERDICT: the choice of 1e-2 is insensitive to how the 1e-3 run ends; its completion only locates the spline corner within a quarter
decade, below the sweep's half-decade sampling.  A walltime end (unconverged) would not change this; it would be a T3 entry.

**The 531-impulse gallery is reusable at the MAP of record (Nick's question, 2026-10-14):** `I7_impulse/albmap40_map` computed
phi = M^-1 H_d M^-1 e_i of the GAUSS-NEWTON MISFIT Hessian (`--full-hessian 0`, no pencil; gamma enters only through beta) at
`R9_mesh/albmap40_newton/beta/beta.petsc`, the tag G MAP run at 1e-2 on albmap_40 (33 iterations, gradient 4.6e-7), whose final
cost 1915.721 (misfit 1571.429, regul. 344.292) equals the sweep's tag J 1e-2 run's to all seven digits (and tag H's): the same
optimum to solver tolerance, no bistable spot between them.  So if gamma = 1e-2 holds: the gallery (maintainer's notes, not public)
serves the SELECTION of the paper's impulse points with no new computation; for the M-figures' "true impulse" column the chosen
handful can be recomputed at the sweep run's own beta beside R4c (one short `--spectral impulse` job, a few SU) so that the true and
the fitted columns share one beta exactly -- optional, Nick's call.  Wave D's `impulse` part (I7 on albmap_75 from I3's points) is
therefore reduced to that option; it was the albmap_75 design.  If another gamma were adopted, the gallery would be at the wrong beta.

**The 1e-3 run's DIVERGED_INDEFINITE_PC exits (Nick's question, 2026-10-14; OPEN):** PETSc 3.21's CG raises INDEFINITE_PC when r'Br
changes sign between consecutive iterations and INDEFINITE_MAT when p'Ap does (cg.c lines 218 / 253): the operator enters only the
second test, so an indefinite full Hessian cannot be misattributed to the preconditioner -- and the run's own log excludes it
anyway: the first PC exit is at Newton iteration 31, before the full-Hessian switch at 34 (Gauss-Newton operator, positive
definite), and at iterations 50 / 54 / 65 the GAUSS-NEWTON FALLBACK solve after a MAT exit is the one that ends on the PC flag.  So
the preconditioner AS APPLIED (lgh_glr_solve: the whitened filter f_c I + U diag(1/(lam+c) - 1/c) U^T, lam <- |lam|, c = 1 +
mu/gamma) returned r'Br < 0 on residuals at CG steps 5-13.  Facts: |lam|max 1.75-1.83e8 at the 48,000 ceiling (kept ~43,900), so
the positivity margin in the stiffest directions is c/lam_max = 5.6e-9 of the preconditioner's norm, against rounding of the apply
at ~1e-13 and a CholQR2 / BCGS2 basis -- a plain rounding account does NOT reach the sign change (my first explanation, retracted);
the record: never at 48,000 or 64,000 columns on albmap_75 (tag F / G: g1e-3, g1e-4, g3.16e-4, the ell64k runs), never in the
3.16e-3 run at the same ceiling (margin 1.7e-8, 11 MAT exits, 0 PC), ONCE before in tag G's R2 rep3 (ell 28k, the repeat that ended
at the other bistable state).  Events (Newton iteration: CG its): 31:7, 43:8, 50:9, 51:6, 54:8, 55:5, 56:12, 61:13, 65:11, 66:7,
67:12; MAT exits at 36-65 (16); the first solve after each build never flags PC.  Consequence: ymir requests a rebuild on
INDEFINITE_PC (ant_optimize.c, "the preconditioner itself is not SPD") -- 8 of the 14 builds (at the ceiling, the most expensive)
followed PC exits and could not help; 27 of the 34 solves since iteration 34 ended on a flag; that is the slow tail (cost -0.05 per
iteration).  Mechanism unknown from the laptop.  DIAGNOSTIC (after the run; Nick's call, needs a small ymir addition = a tag): one
build at the run's latest bank with (a) the library's streamed orthonormality check on (ymir knob `glrd_gate2`), (b) a probe of
v'Bv against 1/(lam_j + c) along the top-lam directions (v = Z^T M^-1/2 u_j) and along random vectors, (c) a symmetry probe
u'Bv - v'Bu; and the one-shot `-opt_ksp_error_if_not_converged` form of the Newton solve, whose abort message prints beta and
betaold (their ratio says rounding-level or O(1)).  Also worth a grep now: the [LM] mu at the flagged iterations (c = 1 + mu/gamma).
Independent of the mechanism: a rebuild on this flag is wasted; treating INDEFINITE_PC like INDEFINITE_MAT (no rebuild) is a one-line
ymir change for the next tag, if Nick agrees.

**THE DIAGNOSTIC IS WRITTEN (Nick: "go ahead and write it", 2026-10-14; tag `diag-basis-K` on ymir f1b16381 (h1exp) and
lgpsf-hessian 4aba39a, both pushed; NOT a binary of record):** lgpsf-hessian `lgh_glr_check_basis` (glr.h): at a shift c, (1) the kept
basis's orthonormality |U^T U - I| over the first ncols columns against every kept column, in panels of 64 through the block
primitives, the maxima over the stiffest columns separately; (2) the applied H(c)^-1 along the 8 stiffest + 2 lowest kept
directions, r_j = Z M^-1/2 u_j making the exact form 1/(lam_j + c): the deviation through the whitened filter alone and through
the full apply, and the minimum of q (lam + c); (3) 4 hashed-Gaussian vectors: r'H^-1 r (CG's beta) against the whitened form (the
Z-transpose consistency), its sign, the symmetry over pairs.  test_glr asserts all of it for both backends at n = 1 / 2 / 4 (PASS).
ymir: `--pencil-basis-check N` (after each build, N stiffest columns, -1 = all; two `[GLR-BASIS]` lines) and `--pencil-pc-watch 1`
(`[PC-WATCH]` r'Br / r'r at every apply, NEGATIVE flagged); both off by default.  LAPTOP (ninth mesh, n = 4, the gate's 3-iteration
run, kept 222, lam_max 2.5e6, c = 1, margin 4.0e-7): orthonormality diag 1.9e-14 / off 8.4e-15; the kept-direction forms within
4.4e-9 (whitened) / 4.1e-9 (full) of 1/(lam + c), min q(lam+c) = 1.000000; random q1 = q2 to the bit, min q1/r'r 47.7; symmetry
1.2e-10; 7 applies watched, min ratio 87.8, none negative; 0.8 + 0.6 s.  Knobs off: the six costs equal the tag J reference
(`cholmod_laptop_n4.ref`) but for the known last digit of the rejected trial (2.514458e+03 vs 2.514459e+03; the knobs-on run
gives 2.514459e+03), kept / qcE / nnz identical.  Plumbing: environment/68 (the -K worktrees) and 69 (the build; checks GLR-BASIS,
PC-WATCH, pencil-basis-check, pencil-pc-watch), `R11_rowfit/run.sh MODE=probe` (one production build at the ceiling from a sweep
run's iterate, the check over BCHECK columns (-1 = all), ITS = 3 Newton iterations with the watch; needs the -K trees through
LGA_YMIR_REPO / LGA_LGH_REPO and refuses a binary without the strings).

**TACC (Nick), after the 1e-3 run has written an iterate deep in the flagged region (it flags nearly every iteration from 50 on):**
```
cd $WORK/lgpsf-antarctica && git pull
bash environment/68_diagK_worktrees_LOGIN_NODE.sh
idev -N 1 -n 48 -m 120
bash $WORK/lgpsf-antarctica/environment/69_build_diagK_IDEV.sh 2>&1 | tee $WORK/build_diagK.log   # the four new strings > 0
exit
awk 'NR>1{if($2>m)m=$2} END{printf "node-0 peak %.1f GB\n", m/1024}' $WORK/lgpsf-antarctica/results_h1exp/B1_sweep/g1e-3/mem_node0.txt
ls $WORK/lgpsf-antarctica/results_h1exp/B1_sweep/g1e-3/beta/ | tail -3          # the latest iterate NN
cd $WORK/lgpsf-antarctica/results_h1exp
export LGA_YMIR_REPO=$WORK/ymir-uqice-K LGA_LGH_REPO=$WORK/lgpsf-hessian-K
MODE=probe GAMMA=1e-3 IT=<NN> WALL=03:00:00 bash R11_rowfit/run.sh               # 24 nodes, skx (DRY=1 looks first)
```
CHOOSING NN (2026-10-15, Nick's correction of my first advice): the flag is a property of the pencil in use, and from iteration 67
on this run REBUILDS AT EVERY ITERATION and that fresh pencil's first solve flags at 11-13 CG steps (iterations 67-77 all do), so
every such iteration is a build-and-flag pair at one iterate: probe it_k with PSEED = 20260805 + k (the run's probe seed at k) to
replay the flagged build itself -- IT=77 PSEED=20260882 FULL=1 (build 1 = the run's build at 77, solve 1 with it; build 2 at the
probe's iteration 1 carries seed 20260883 = the run's at 78; solves 2-3 full-Hessian).  Not it78 (no result known yet).
SUBMITTED 2026-10-15 (Nick): job 3602137, 24 nodes, skx, 3 h, `R11_rowfit/g1e-3_it77_probe_V4/` (after two driver fixes of mine:
the R9 bank default and the skx-dev default were set before the probe case and shadowed its own -- ad95cfb, 36eaca7).  The 1e-3 run
(3594560) was at 1 d 19 h 42 min then: it reaches its 48 h wall before the probe runs and ends as a CAPPED point (D11); sync it
when it ends (`common/sync.sh B1_sweep/g1e-3`), then the probe.
skx-dev (16 nodes, 2 h) only if the peak x 1.5 fits in ~185 GB: `PARTITION=skx-dev NODES=16 WALL=02:00:00`.  Cost: one build at
the ceiling + the check over ~44,000 columns (minutes) + three Newton iterations: ~1.5-2 h on 24 nodes.  READ-OUT
(`R11_rowfit/g1e-3_it<NN>_probe_V4/run.log`): the two `[GLR-BASIS]` lines -- the orthonormality maxima against the printed margin
c/lam_max (5.6e-9); the kept-direction forms' deviation and `full min q(lam+c)` (negative = the apply is not positive in a kept
direction); random `|q1-q2|/|q2|` (non-zero = the two Z solves are not transposes), `min q1/r'r`, the symmetry; then `[PC-WATCH]`
over the three solves (any NEGATIVE, the minimum ratio) beside the `[KSP] opt solve` reasons.  Then `common/sync.sh
R11_rowfit/g1e-3_it<NN>_probe_V4` and I read it.

**The formula's stability, analysed and measured (Nick's question, 2026-10-15; maintainer's notes,
not public):** the master formula `f_c w + U diag(f - f_c) U^T w` IS the Woodbury identity
for (cI + U Lam U^T)^{-1}, in the same subtractive arrangement.  Along a kept direction its value c/lam_j survives a cancellation
of two O(1/c) terms, so the applied operator is POSITIVE ONLY WHILE THE BASIS DEFECT |U^T U - I| STAYS BELOW c / lam_max (5.6e-9
at the 1e-3 run; 1.7e-8 at 3.16e-3; 5e-8 at 1e-2); rounding alone (eps lam/c ~ 2e-8) cannot flip it.  A synthetic whitened
problem (N 1500, kept 150, lam log-spaced to the cut, c = 1) with an injected defect and a PETSc-3.21 CG reproduces the
run's flag exactly: at lam_max 1.8e8 the production arrangement raises INDEFINITE_PC at 2-4 CG steps once the defect reaches
3e-9 (column norms) / 1e-8 (mixing), the threshold c/lam_max to a factor 2 at every lam_max tried (1e4 .. 1e12); a defect
ten times below it already doubles or quadruples the CG count.  The two-projection arrangement `U (f o U^T w) + f_c P(P w)`,
P = I - U U^T, is a sum of a positive-diagonal quadratic and a squared norm: SPD FOR ANY BASIS (never flipped, 2 CG its at
every defect), two more rank-sized products per apply, no new memory; Woodbury with the actual Gram (a kept x kept
capacitance Cholesky per build) is the exact alternative, heavier.  RECOMMENDED (Nick's call): (1) lgpsf-hessian
`lgh_glr_filter_core` -> the two-projection form (every spectral function becomes SPD regardless of the basis); (2) ymir: no
rebuild on INDEFINITE_PC; (3) keep `--pencil-basis-check` as the gate's witness at the ceiling.  The probe decides whether the
basis defect is really there (1e-13 would exonerate the formula).

## 2026-10-12 (morning). TAG I (`paper-det-I`): the GLR memory redesign is implemented, tested, gated on the laptop AND ON TACC (gate PASS, ladder smoke clean); THE WHOLE SWEEP IS RE-RUN on tag I -- SUBMITTED 2026-10-12, jobs 3590597-3590603 (24 nodes each).

**Why (2026-10-11/12, night).**  The tag H sweep on 24 nodes: 1e0 (24 Newton iterations, 1.97 h, cost 7023.709), 3.16e-1 (20,
2.07 h), 1e-1 (21, 2.68 h) and 3.16e-2 (23, 3.23 h) converged; 1e-2 (job 3589021) converged as well, after the fix had been decided: 30
iterations, ~6.5 h, cost 1915.721 (misfit 1571.429, regul. 344.292), eight builds (iterations 0 / 5 / 13 / 17 / 19 / 22 / 25 / 28;
sketch 21.5-26.8k, kept 14.8-18.0k), 446 CG iterations, node 0 peak 125.6 GB -- synced, `B1_sweep/g1e-2_tagH`; 3.16e-3 (job 3589022) DIED OUT OF MEMORY in its second build -- the warm start
asked for a one-shot 48,000 sketch and the dense eigensolver's workspace (399 MB per rank) failed on ranks already at 3.4-4.4 GB;
1e-3 was cancelled (both directories are now `B1_sweep/g*_tagH` beside the five converged runs; parked as `*_n24` first).  Nick: NOT 48 nodes ("forfeits all scaling
comparisons"); "fix this properly".  The anatomy (24 nodes, 48 ranks per node): the CHOLMOD prior factor REPLICATED on every rank,
596 MB x 48 = 28.6 GB per node; the engine 0.08 / 0.23 / 0.60 / 1.15 / 1.51 GB per rank at sketch 4k / 8k / 16k / 32k / 48k; later
builds 3x slower and a few ranks 2-3x heavier from the fit-window imbalance (heaviest rank 18-20 M nnz against a mean of 320 k).
THE PLAN, reviewed by three agents and decided by Nick: `GLR-MEMORY-REDESIGN.md` (section 0 decisions, 2 changes, 4 predictions,
6 his answers, 7 the review record, 8 status).

**What tag I changes** (every new option defaults to the paper's value; `flags.sh` passes them explicitly and env.sh's `[CONFIG]`
check requires `pencil-qc-fail=1 glr-fixed-ladder=1 pencil-chol-shared=2`):
- lgpsf-hessian `ae94a7f` (pushed): the sketch climbs a FIXED doubling ladder 4000 -> 8000 -> 16000 -> 32000 -> 48000 in every
  build (no warm start, no `1.1 kept / rho` jump; `fixed_ladder`); the prior's CHOLMOD factor lives in ONE MPI shared-memory window
  per socket (`shared_copies` 2: 2 copies per node instead of 48, -27 GB per node); Y and W freed before the eigensolve; T checked
  finite before pdsyevd and the eigenvalues after; the old Q freed right after its copy in the sketch extension (-13 GB per node at
  48k).  18 / 18 tests at n = 1 / 2 / 4 incl. bitwise shared-against-replicated comparisons.
- ymir `example/antarctica` (Nick commits; ant_map_solve.c, ant_optimize.c, ant_params.h, ant_prec_pencil.c, ant_state.c, +166 / -16):
  `--glr-fixed-ladder 1`; the old GLR preconditioner freed at the START of a distributed rebuild; a failed build is a HARD ERROR
  (fit rc != 0, non-finite qcE, qcE >= `--pencil-qc-fail` 1.0; exempt in `--pencil-fit-sweep`), qcE above the strategy target at
  the last rung = `[PENCIL-WARN]` and the build is used; NaN guards in `ant_state.c`'s line search and residuals (tag G's 1e-3 run
  looped 336,322 times there on a NaN), in the trial friction range and the cost prints; a `[MEM]` line per Newton iteration and per
  build (RssAnon max rank / mean, the heaviest node's sum, RssShmem, VmHWM; VmHWM cleared before each rebuild, `malloc_trim` after);
  `--pencil-chol-shared 2`; the `[CONFIG]` line extended.
- lgpsf-antarctica: env.sh -> the `-I` worktrees (DO NOT `git pull` on TACC before the four tags exist), flags.sh, the `*-I`
  refusals in B1 / R3 / R2, `retire_tagH.sh`, the gate (criteria: the golden final line = `golden_tagI_n4.fp`; the CHOLMOD run
  against the tag H TACC log `cholmod_n4_tagH.log`: kept equal, costs within 1e-6, the "copies per node" line present),
  environment/63-65 (65 adds `ibrun -n 48 test_prior_cholmod` three times -- sockets from the topology, forced 2 slices, forced
  1 slice: the FIRST multi-rank test of the shared factor, since the laptop's MPICH is ch3:sock and every rank is its own node),
  docs (`docs/pencil/glr.tex` Algorithm 2, `prior_solves.tex`, the READMEs).

**Laptop gates (2026-10-12, 03:29-04:40, the final binary; the record: the maintainer's notes, not public):**

| gate | tag H | tag I |
|---|---|---|
| golden PIG n = 4 (KSP prior, fixed width, 12 iterations) | final 7.691326 (misfit 1.058458, regul. 6.632868); totals 112 / 22563 / 200 | final line IDENTICAL; totals 112 / 22571 / 200; kept 739 / 1807 / 2158 identical; round-off from iteration 3 as tag H against tag G; 45.6 min |
| ninth-mesh CHOLMOD, 3 iterations (`cholmod_laptop_n4.ref`) | qcE 0.1493, 5463 + 816 rows, nnz 276,821, kept 222 of 4000, R-consistency 2.837e-16 | all identical; six costs to seven digits; "2.1 MB x 1 copies per node (shared over 1 ranks each" (one rank per copy on the laptop); 3.1 min |
| ninth-mesh end-to-end V4 at 1e-2 (`ab_ninth.sh`) | 15 iterations, builds at 0 / 8 / 11, switch 11, cost 51.75624, kept 222 / 688 / 636, totals 145 / 17043 / 60 | the same path; totals 145 / 17041 / 60; no `[PENCIL-WARN]`, no hard error; `[MEM]` 0.12 -> 0.39 GB per rank, hwm 0.58; 22.1 min |

Not covered on the laptop: the doubling itself (rung 1 sufficed in every build here; test_glr covers it, the TACC ladder smoke
shows it at scale: 4000 -> 8000 -> 16000 -> 24000 expected at ceiling 24000) and the leader-plus-followers sharing (environment/65;
the TACC gate's line should read "x 2 copies per node (shared over 24 ranks each").

**Tags cut and pushed (2026-10-12, Nick's go):** ymir `6e9a2363` (h1exp, Bitbucket), lgpsf-hessian `ae94a7f`, lgpsf `fef583e`,
ellipsoid_tree `b96414c`, each `paper-det-I`; the hashes are in environment/63-64 and the header of `G0_gate/cholmod_laptop_n4.ref`.
`retire_tagH.sh` has been run on the laptop (the synced copies): all seven tag H sweep attempts, the two smokes and the gate's outputs are
`*_tagH` here; the complete 1e-2 run that Nick synced replaced the partial copy, and the script now removes an identical re-synced
twin of a retired directory (a family sync had re-created four of them) and renames the two `*_n24` attempts.  RUN ON TACC TOO (Nick, 2026-10-12, after
`git pull` to f5da224): the identical listing -- both trees carry the same names, as sync.sh needs; the final banks of the five tag H MAPs stay in
their `beta/` on TACC and can be fetched with `sync.sh B1_sweep/g<gamma>_tagH --map`.

**TACC progress (2026-10-12):** steps 1-5 DONE by Nick -- pull, retire_tagH.sh, the -I worktrees, the build, the 12 tests (100%)
and the three 48-rank runs of test_prior_cholmod (copies per node 1 / 2, 2 / 2, 1 / 2 as expected, no FAIL line; the PASS line was
hidden by the script's grep, fixed since; the re-run printed `PASS test_prior_cholmod`, exit 0 -- the test forces its 2-copy prior
onto rank halves, so the socket detection is first used by the gate).  The gate 3590550 and the ladder smoke 3590551 ran
the same morning (skx-dev), were synced and read out: BOTH CLEAN -- GO FOR THE SWEEP.

**Gate 3590550** (c454-001, 39 min): `verdict.txt` PASS naming the tag I binary (sha256 5b605dbd..., the `ymir-uqice-I` tree; tag H's
was 6110994e...).  The node again lacked impi/21.9 and env.sh's snapshot fallback carried the job ("modules from: snapshot"; stderr
identical to the tag H gate's).  Golden PIG n = 4: the final line 7.691326 / 1.058458 / 6.632868 identical to `golden_tagI_n4.fp` and to
the tag H TACC run; kept 739 / 1807 / 2158 and every CG count identical; round-off from iteration 3 ("full fingerprint DIFFERS", reported
only, as for every tag).  Ninth-mesh CHOLMOD run against the same-machine tag H log: kept 222 of 4000, qcE 0.1493, 5463 + 816 rows,
nnz 276,821, R-consistency 2.874e-16 all identical; the six costs equal to seven digits (2.390636e+06 against 2.390637e+06 and the
like); the prior line "2.1 MB x 2 copies per node (shared over 2 ranks each, sockets from the cpu topology)" -- the socket detection's
first use.  The invocation differs from tag H's only by `--pencil-qc-fail 1 --pencil-chol-shared 2 --glr-fixed-ladder 1` and the worktree.

**Ladder smoke 3590551** (16 skx-dev nodes, 44.6 min, ~12 SU; the table in `R11_rowfit/readout.md`): the doubling ladder 4000 -> 8000 ->
16000 -> 24000 (the smoke's ceiling, RANK-CAPPED; 4 rungs where tag H's rho ladder took 6) ends in THE SAME GLR as tag H's smoke: kept
16852 of 24000, |lam|max 1.8973e+07, 372 negative, raw [-38.5, 1.897e+07].  Engine 1357 s against 1368 (F 1045 against 1039: 43-44 ms per
new column at every rung, the matvec row 158 / 162 / 313 / 310 s of it; dense 266 against 288).  The fit ladder identical (qcE 0.4328 /
0.2987 / 0.2251, 795 guesses not climbed); 996,213 fitted + 194,190 fixed = all 1,190,403 rows, 0 failed (tag H 996,202 + 194,201: the
fit at 768 ranks is not bitwise); nnz 395.76 M; fit wall 456 s; build 2164 s against 2230.  The prior factor "586.1 MB x 2 copies per
node (shared over 24 ranks each, sockets from the cpu topology)": 1.2 GB per node against 28.6.  `[MEM]` after the build: heaviest node
69.5 GB (resting RSS, shared pages counted once), heaviest rank 3.99 GB anon (rank 394; hwm 5.33 GB during the build), mean rank 1.37 GB;
the node-0 sampler's peak 93.3 GB against tag H's 130.4 GB on the same nodes (-37 GB: the factor's 27 GB, fewer rungs, the trim).  The
Newton step the same: CG 2 outer iterations at rtol 0.5 (99.6 s), alpha 0.5, cost 2094.747 -> 1993.453 (tag H 1993.446, fit round-off),
94 incremental solves (4885 Krylov against 4887), "Done optimizing"; no `[PENCIL-WARN]`, no hard error.  The Z-work line's blocked solves
206 s (comm 190) against 345 (327) for the same 110.6 M column-solves is NOT a faster solve (the per-rung z_solve row is 63.8 s max in
both tags): the exchange's slow phase (~70 s per rung on the early rungs, ~23 s later, in both) ran in two rungs instead of four.
Not yet exercised: the 32000 and 48000 rungs at 24 nodes (tag H's 3.16e-3 cold start climbed them with the replicated factor; tag I has
27 GB per node more room there).  Nick's first `bash B1_sweep/run.sh` was REFUSED by the script's own worktree check, which I had
left at `*-H` while moving R2's and R3's to `*-I` (nothing was submitted: the check runs before the loop).  Fixed in the commit after
047cf50 (B1's check and manifest note, R2's note; 399e9de).

**THE SWEEP IS SUBMITTED (2026-10-12, Nick, after `git pull` to 399e9de): wave A on tag I, 24 nodes / 1152 ranks each, skx, D12 walls,
all pending at submission (Priority / Resources).**

| gamma | job | wall | plan section 4 prediction |
|---|---|---|---|
| 1e0 | 3590597 | 12 h | 2.0 h, 3 builds at 4000, heavy node ~82 GB |
| 3.16e-1 | 3590598 | 12 h | 2.1 h, 4 builds at 4000, ~82 GB |
| 1e-1 | 3590599 | 12 h | 2.8 h, builds to 8000, ~90 GB |
| 3.16e-2 | 3590600 | 24 h | 3.6 h, builds to 16000, ~111 GB |
| 1e-2 | 3590601 | 24 h | 7.5-9 h (tag H: 6.5 h), rebuilds to 32000, ~137 GB |
| 3.16e-3 | 3590602 | 48 h | ~15 h (11-20), every rebuild to 48000, ~146 GB |
| 1e-3 | 3590603 | 48 h | ~28 h (20-47; may end as a capped point, section 4.3), ~159 GB |

Every job self-gates on `G0_gate/verdict.txt` (PASS + the tag I binary's sha256) at start.  Read-out, as they land: `sync.sh B1_sweep/g<gamma>`
on the laptop (`--map` for the MAP bank); the first build's `[PENCIL] iter 0:` line (fitted + fixed = 1,190,403, 0 failed), the
`[PENCIL-GLRD-ADAPT]` rungs per build (4000 -> 8000 -> ... stopping at the first rung that meets the tolerance, or 48000 capped),
the `[MEM]` lines (heaviest node and rank per build, against the predictions above), `[PENCIL-WARN]` / hard errors (expect none),
`readout_newton.py` for the Newton table, `wall_breakdown.py` for the build components.  Then read-out A: `make CONFIG=h1exp
lcurve_h1exp beta_maps_h1exp`, Nick names gamma (D4), `common/map.env`, REG on 24 nodes (`R3_reg_baseline/run.sh <gamma>`), waves B-D.

**TACC, in this order (Nick); the four tags exist:**
```
squeue -u $USER      # nothing of tag H should be running (the 1e-2 job 3589021 completed ~03:30 Central)
cd $WORK/lgpsf-antarctica && git pull                              # DONE 2026-10-12 (f5da224)
bash results_h1exp/retire_tagH.sh                                   # DONE 2026-10-12: all seven tag H attempts, the two R11 smokes, the gate's verdict and outputs -> *_tagH
bash environment/63_tagI_worktrees_LOGIN_NODE.sh                    # DONE 2026-10-12; expect 6e9a2363 / fef583e / ae94a7f / b96414c, each tagged paper-det-I
idev -N 1 -n 48 -m 120
bash $WORK/lgpsf-antarctica/environment/64_build_tagI_IDEV.sh 2>&1 | tee $WORK/build_tagI.log   # DONE 2026-10-12
bash $WORK/lgpsf-antarctica/environment/65_ctest_tagI_IDEV.sh 2>&1 | tee $WORK/ctest_tagI.log     # DONE 2026-10-12: 12 tests + ibrun -n 48 test_prior_cholmod x 3
exit
cd $WORK/lgpsf-antarctica/results_h1exp/G0_gate && sbatch gate.slurm                             # DONE 2026-10-12: job 3590550 PASS, the tag I binary (39 min)
cd $WORK/lgpsf-antarctica/results_h1exp && MEMLOG=1 MODE=ladder bash R11_rowfit/run.sh          # DONE 2026-10-12: job 3590551, 44.6 min, clean (read out above)
bash B1_sweep/run.sh                                                 # DONE 2026-10-12: WAVE A submitted, jobs 3590597-3590603 (all seven gammas, 24 nodes, D12 walls)
```
The smoke's lines to read: `[PENCIL-GLRD-ADAPT]` rungs 4000 -> 8000 -> 16000 -> 24000, a `[MEM]` line per build, `[LGH-PRIOR-CHOL]
... x 2 copies per node (shared over 24 ranks each`.  Every sweep job self-gates on the verdict, so submitting the sweep before the
read-out is safe; Nick's order (2026-10-12) is smoke first.  Then `sync.sh G0_gate` and `sync.sh R11_rowfit/albmap40map_ladder_V4
--big` on the laptop; Claude reads them out.  Predictions to check against the sweep (GLR-MEMORY-REDESIGN.md section 4): heavy-node
peaks 82 / 82 / 90 / 111 / 137 / 146 / 159 GB of 192 for the seven gammas; walls 2.0 / 2.1 / 2.8 / 3.6 / 7.5-9 h for 1e0 .. 1e-2,
~15 h for 3.16e-3, ~28 h (20-47) for 1e-3, which may still cap at 48 h.  Read-out A, REG on 24 nodes and waves B-D as in the
block below (unchanged).

## >>> START HERE (2026-10-11, evening). THE TABLE IS ADOPTED (D2); TAG `paper-det-H` IS CUT; the campaign of `CAMPAIGN-PLAN-2026-10-10.md` (albmap_40, the table) is being set up. <<<

**Where things stand (2026-10-11, night).** Nick ran the TACC block below to the end (worktrees, build, 12 tests, the gate, both
smokes) and, on the recommendation of the same evening, submitted the sweep right after it instead of after the read-out:
the skx queue is the critical path, every sweep job self-gates on `G0_gate/verdict.txt` at start (a FAIL or a PASS for another
binary refuses to run; RUNNING or absent runs anyway, the one hole, unlikely to bite because the 1-node gate on skx-dev starts
long before a 24-node skx job), and a pending job is cancelled for free.  QUEUED: skx-dev 3589006 (gate, 1 node), 3589008
(build-only smoke), 3589010 (ladder smoke) -- not chained, serialized by the 16-nodes-per-user cap, any order is fine; skx
3589017 .. 3589023 (the sweep, 1e0 .. 1e-3 in grid order, 24 nodes, walls 12 / 12 / 12 / 24 / 24 / 48 / 48 h).  NEXT: when the
skx-dev jobs land, Nick syncs (`sync.sh G0_gate`; `sync.sh R11_rowfit/albmap40map_H_sweep_V4 --big`;
`sync.sh R11_rowfit/albmap40map_ladder_V4 --big`) and Claude reads them out against the tolerances below; if the gate FAILS or a
smoke is off, `scancel` the seven pending sweep jobs.  Then the first sweep job's watch (`[PENCIL] iter 0:` failed rows).
**THE GATE PASSES (job 3589342, read out 2026-10-11 night): `verdict.txt` = PASS naming the tag H binary (sha256 6110994e...);
the golden PIG run's final line IDENTICAL to the laptop's (7.691326 / 1.058458 / 6.632868), the full fingerprint differing at
round-off from iteration 3 (seventh digit, one Krylov count) as tag G's did; the ninth-mesh CHOLMOD run: `[LGH-LADDER]` banner
`k0 10, step 15, k_max 100, table ladder`, qcE 0.1493 at k = 10, 5463 fitted + 816 fixed rows, 9 guesses not climbed, nnz 276,821,
kept 222 of 4000, R-consistency 2.874e-16 (laptop 2.837e-16), costs equal to six digits, `[CONFIG]` OK.  Its node c454-001 (the
2026-10-09 module-tree node) again lacked impi: the snapshot fallback ran it.  libsc's sha256 f15c9fdb... = the pristine build.
The seven sweep jobs will find this verdict at start.**  **WAVE A IS RUNNING (2026-10-11, 21:15 Central): five of the seven
started within the hour (1e0, 3.16e-1, 1e-1, 3.16e-2, 1e-2); 3.16e-3 at the head of the queue, 1e-3 behind it.  THE WATCH PASSES:
g1e0's first build `[PENCIL] iter 0: qcE=0.2231 nnz=375948073 fit=1091061 fallback=99342` -> 1,190,403 - 1,091,061 - 99,342 = 0 failed
rows at the cold start (the 51 at the MAP were one-node windows); probes 80.6 s, fits 45.0 s; seven Newton iterations in 42 min,
cost 1.857e4 -> 7.098e3, gradient 9.2 -> 1.6.**  **2026-10-11, ~23:30: g1e0 and g3.16e-1 CONVERGED (rtol 1e-5): 1e0 in 24 Newton
iterations, 111 CG, 7093 s, cost 7023.709 (misfit 4717.135, reg 2306.573), builds at 0 / 4 / 18, sketch 4000 with 268-899 kept;
3.16e-1 in 20 iterations, 106 CG, 7455 s, cost 4797.645 (misfit 3231.141, reg 1566.504), builds at 0 / 5 / 14 / 17, 757-1981 kept;
node-0 memory 85 GB.  g3.16e-3 DIED OUT OF MEMORY in its SECOND build (job 3589022, 24 nodes): the first build's sketch ran to the
ceiling, ell 48,000 with 34,114 modes kept (RANK-CAPPED; the engine alone 1,591 s of the 1,727 s build), node 0 at 112 GB with that
preconditioner resident; the second build (iteration 2) refitted (rung 3, qcE 0.19) and then asked for its sketch block, 398.7 MB per
rank = 48,000 columns x 1,038 rows x 8 B, with each rank already at 3.43 GB -> PETSc 'Out of memory' on ranks of two nodes (node 0
was at 154 GB of 192).  CORRECTED DIAGNOSIS (the same night): ymir DOES free the old GLR before the new build; the failing allocation is the
dense eigensolver's workspace (`lgh_glrd_pdsyevd`, MKL's query ~345 MB + the documented padding = 399 MB per rank at ell 48,000 on
the 1 x P grid), asked for in a ONE-SHOT build at 48,000 (the warm start ell0 = prev_kept / rho >= ell_max) when the heavy nodes
were already at ~173 GB.  Two facts make 24 nodes + 48,000 infeasible at these gammas regardless: (1) the per-node baseline is
~84 GB on node 0 but ~98 GB on average (PETSc: total 2.35 TB over 1152 ranks at 1e0; max rank 4.2 GB vs min 1.9), of which the
prior's CHOLMOD factor is REPLICATED on every rank (595.6 MB x 48 = 28.6 GB per node; lgpsf-hessian prior.h); the engine adds
~1.43 GB per rank (69 GB per node) at ell 48,000; (2) memory on a few ranks GROWS over the first ~10 Newton iterations and
saturates (max rank 2.0 -> 5.5-6.0 GB at gammas 1e0..1e-1; 2.8 -> 9.2 GB in the tag G MAP run, 24 nodes, 34 iterations;
node 0's plateau +7 GB) -- present in tag G too, mechanism not identified (rank-dependent: fit windows / B nnz are 7.5x
imbalanced; candidates: allocator retention, MPI buffers).  Nick (2026-10-12): NOT 48 nodes -- it forfeits the scaling
comparisons derived from the sweep.  OPTIONS at 24 nodes: (A) `--glr-ell-max 24000` for 3.16e-3 and 1e-3 (saves ~30 GB per
node at the build; 32,000 is marginal): no new binary, the method capped lower at two points (34k / >48k wanted); (B) a
node-shared prior factor in lgpsf-hessian (-28 GB per node; MPI shared memory), optionally the 2-D BLACS grid (-17 GB at the
eigensolve; never run at scale) -> rebuild, gate, 1-2 days, method and node count unchanged; (D) run (A) now as interim L-curve
points (the MAPs do not depend on the preconditioner) and redo the two timing points if (B) lands.  The running 1e-2 (kept 18k,
ell 27k, node 0 126 GB peak) and 3.16e-2 (kept 8.6k, 106 GB) are inside the tag G MAP run's envelope (124 GB over 34 iterations).**  **Read out 2026-10-11, later that night (`R11_rowfit/readout.md`, the last section): BOTH SMOKES PASS.**  The build-only smoke
reproduces R11 within 1e-5 in qcE, 40 rows, 2e-4 in nnz; its node needed env.sh's module snapshot fallback (fired, ran).  The
51 failed rows are the same 51 gids as R11's and are explained: a-priori sigma_max <= 0.25 h, so the 4 sigma window is the node
alone (43 of 51 on the isotropic fallback at the apriori floor); 0.004%, harmless.  The ladder smoke ran the production ladder
at scale from iterate 10: rungs 10 / 25 / 40, qcE 0.433 / 0.299 / 0.225, target met, 0 failed rows, GLR to the 24,000 cap,
one GN step (cost 2094.7 -> 1993.4), Done optimizing, 130 GB on node 0, 38 min.  THE GATE JOB 3589006 NEVER RAN: Slurm's batch step
was cancelled on c455-024 after 3 min 39 s (sacct ExitCode 0:53) without writing a byte -- not even its own slurm_*.out; the
bad-node launch pattern (no `--exclude`: TACC policy).  Resubmitted by Nick the same night as job 3589342, with `gate.slurm` now cd'ing to its own
directory (c8276bd; the old `HERE=$(pwd)` would have put the verdict wherever sbatch ran).  SOLVED: libsc.so's sha256 differed between the
two smoke jobs because `lga_env_check` APPENDED "env check OK" TO IT -- the library loop added on 2026-10-11 reused `f`, the
report file's variable (13 bytes per job, 777,488 -> 777,514; beyond the ELF section headers, never seen by the loader; every
earlier tree's libsc has its build-time mtime).  Fixed (loop variable `lf`, 4232e66); Nick pulled on TACC before any queued job started
(they source env.sh at start) and restored the file with `truncate -s 777488`: sha256 f15c9fdb... = the first smoke's record of
the pristine build.  DONE.  Every queued job (the gate 3589342, the sweep 3589017-3589023) now runs with the fixed check.

**Decided by Nick 2026-10-11** after the 531-impulse gallery (maintainer's notes, not public; one figure per
impulse): "lock in the new configuration and set up the new campaign".  THE CONFIGURATION: albmap_40 (1,190,403 basal
nodes), the table (`flags.sh` `FLAGS_PENCIL` at tag H: window 4 sigma, assembly cut 4 sigma, coarsening above 250 points
at eps 0.3 with no full-window re-score, probe rungs 10 / 25 / 40 / ... in steps of 15 to `--strategy-kmax` 100 while
qcE > 0.25, the a-priori guess at the surrogate mean + circles h / sigma / 3 sigma, fixed and fitted entries, floor 0.3
quadrature spacings, no ceiling), Newton cap 250, 24 nodes / 1152 ranks (REG 12 nodes).  OLDER DOCUMENTS (WAVES-PLAN,
the tag G blocks below, `results_h1exp/README.md`) DESCRIBE THE ALBMAP_75 CAMPAIGN AND ARE HISTORY.

**Done on the laptop (this block's commit):** tags `paper-det-H` on ymir `8d0f2efd`, lgpsf `fef583e`, lgpsf-hessian `534f3b4`,
ellipsoid_tree `b96414c` (all four pushed; ymir's by Nick on 2026-10-11); `flags.sh` (the table in `FLAGS_PENCIL`, `CONFIG_ROWFIT_H`), `env.sh` (`-H` worktrees, the tag
strings, the `[CONFIG]` fields of the table required, `LGA_TAU_WINDOW` default 4), `newton_run.sh` (`NEWTON_CONN`),
`B1_sweep/run.sh` (seven gammas, D12 walls, 24 nodes, albmap_40), `R3_reg_baseline/run.sh` (12 nodes, albmap_40),
`R2_newton_fn/run.sh` (reps 3 and 4 by default, 24 nodes), `retire_tagG.sh` (B1 / R3 / R2 directories -> `*_tagG`),
`common/map.env` (the iteration fields unset until the tag H MAP run is read out), `G0_gate/gate.slurm` + `verdict.sh`
(tag H references; the Newton-cap sed fixed: it matched the literal 60), environment/60-62, `docs/` (the equation series
at tag H), the gate's laptop references.

**TACC, in this order (Nick):**
```
unset LGA_YMIR_REPO LGA_LGH_REPO LGA_LGPSF_REPO LGA_ELLIPSOID_REPO PARTITION LGA_ROWFIT_CHECK LGA_APRIORI_CHECK LGA_GLR_CHECK LGA_TAU_WINDOW LGA_CONFIG_EXTRA   # the 2026-10-09 -R exports must not leak into tag H jobs (the run scripts refuse a non -H tree)
squeue -u $USER          # no tag G pencil job may still be queued: the pulled env.sh would scancel it at start (its [CONFIG] check wants the table)
cd $WORK/lgpsf-antarctica && git pull
bash results_h1exp/retire_tagG.sh                                   # B1 / R3 / R2 of albmap_75 -> *_tagG (also run on the laptop: done)
bash environment/60_tagH_worktrees_LOGIN_NODE.sh                    # login node (the four tags are on their remotes)
idev -N 1 -n 48 -m 120
bash $WORK/lgpsf-antarctica/environment/61_build_tagH_IDEV.sh 2>&1 | tee $WORK/build_tagH.log
bash $WORK/lgpsf-antarctica/environment/62_ctest_tagH_IDEV.sh 2>&1 | tee $WORK/ctest_tagH.log     # 12 tests pass
exit
cd $WORK/lgpsf-antarctica/results_h1exp/G0_gate && sbatch gate.slurm                             # the gate, skx-dev
cd $WORK/lgpsf-antarctica/results_h1exp && MEMLOG=1 OUT=albmap40map_H bash R11_rowfit/run.sh     # the build-only smoke -> R11_rowfit/albmap40map_H_sweep_V4/ (skx-dev: it queues behind the gate)
# RECOMMENDED by the review (~25 SU): the production LADDER at scale (strategy 1, rungs 10/25/40/.., table, adaptive GLR capped at 24000, one Newton step from iterate 10):
MEMLOG=1 MODE=ladder bash R11_rowfit/run.sh          # -> R11_rowfit/albmap40map_ladder_V4/ (queues behind the other skx-dev jobs)
```
then `sync.sh G0_gate` and `sync.sh R11_rowfit/albmap40map_H_sweep_V4 --big` on the laptop; the gate must say PASS **naming the tag H
binary's sha256** (verdict.txt's second line; a Newton job refuses a PASS earned by another binary), and the smoke must reproduce
R11 within the probe solves' noise (qcE 0.448 / 0.286 / 0.210 within ~0.005; 965,021 fitted / 225,331 fixed rows within ~0.5%;
nnz 345 M within ~1%: the Stokes solves behind the probes are not bitwise across runs).  THEN wave A: `bash B1_sweep/run.sh`
-- THE SWEEP ALONE (Nick, 2026-10-11: the L-curve gates every run that depends on gamma, REG included).

**Read-out A (laptop, when the seven sweep runs have landed; the 48 h ones last):**
```
cd lgpsf-antarctica && for g in 1e0 3.16e-1 1e-1 3.16e-2 1e-2 3.16e-3 1e-3; do results_h1exp/common/sync.sh B1_sweep/g$g --map; done
make CONFIG=h1exp lcurve_h1exp beta_maps_h1exp      # build/h1exp/fig_reg_sweep/lcurve_h1exp.pdf and beta_maps_h1exp*.png (the seven MAP betas: continent, zoom boxes, the step from each gamma to the next)
```
Nick inspects both by eye and names the gamma; then `common/map.env` (LGA_ADOPTED_GAMMA, LGA_FN_ITER and LGA_F5_ITERS from
`tools/readout_newton.py B1_sweep/g<gamma>`), then REG on 24 nodes (`bash R3_reg_baseline/run.sh <gamma>`, 48 h) and waves B-D.
A capped sweep run (no "Done optimizing") is a capped point on the L-curve (D11); its last iterate is not a MAP of record.  (Wave 0.4, the six-agent review, ran on 2026-10-11 on the laptop; its findings
are fixed in the commits after 4becefa -- see the block below this command list.)  Until the tag H sweep's 1e-2 run exists,
every script that calls `lga_map` (R4, R6, I3, I7, I8, R9, waveD) stops with "no MAP bank": that is correct, they are waves B-D.
**Watch on the first sweep job** (the review's item): in its first build's `[PENCIL] iter 0:` line compute n - fit - fallback
(n = 1,190,403); R11 had 51 such FAILED rows (no model, not even a diagonal; the smoke prints their first failure message under
`LGH_QC_DEBUG`).  If the cold start gives more than ~0.1% (1,200 rows), stop the sweep and look (`scancel`).  On the laptop
the ninth-mesh end-to-end Newton run with the table is the
only full run with the table before the sweep: its result is in the block below.

## The pre-submission review (wave 0.4, D14) -- 2026-10-11, six agents on commit 4becefa; what they found and what changed

Two Fable 5.1, two Opus 5.5, two Sonnet 5.5, all at extra-high effort, read the plan, the scripts and the code paths the flags
exercise (ymir `ant_prec_pencil.c`, lgpsf-hessian `fit_impl.hpp`, lgpsf `probe_fit.hpp` / `operator_fit.hpp`), ran the extracted
`[CONFIG]` check on R11's real line, generated a Newton job body with stubs, and checked every flag against ymir's option table.
All six found the flags, the `[CONFIG]` strings, the ladder (rungs 10 / 25 / 40 / ... / 100), the table's rules as documented,
the walls, the node counts and the queue limits correct.  Fixed in the commits 2997a80 .. 0f1224d:
- **The gate's tag H references** (every reviewer's blocker: the handoff said "done" while the laptop runs were still going):
  produced from the rebuilt tag H binary (`make` found it up to date with the tagged sources), n = 4, 2026-10-11 12:50.
  `G0_gate/golden_tagH_n4.fp`: the `final` line is IDENTICAL to tag G's (7.691326 / 1.058458 / 6.632868: the golden command
  passes none of the new options), the full fingerprint differs at round-off in iterations 4-7 (seventh digit of the cost, one
  Krylov count) as tag G's did against tag F -- reported only (`golden_tagH_vs_tagG_laptop.txt`).  `cholmod_laptop_n4.ref`
  (the ninth mesh, 3 iterations, the table): the `[LGH-LADDER]` banner `k0 10, step 15, k_max 100, table ladder`; qcE 0.1493 at
  k = 10 (target met at rung 1; tag G 0.1830), 5463 fitted-frame + 816 fixed-frame rows = all 6279 (no failed row), 9 guesses
  not climbed, nnz 276,821 (tag G 284,187), R-consistency 2.8e-16, delta_eff 1e-8, 184 s.  The `.fp` is un-ignored in `.gitignore`
  (which had kept tag G's out of git until a force-add).
- **The smoke after `retire_tagG.sh`**: `R11_rowfit/run.sh` called `lga_map`, whose anchor was just retired -- removed.
- **`lga_map` accepts only a FINISHED, config-checked MAP run** (ymir banks `beta.petsc` at the start of every iteration, so a
  queued run's bank is a mid-flight iterate); `LGA_MAP_UNFINISHED=1` overrides, loudly.
- **The gate verdict names the binary** (sha256 from the gate job's env_check); a Newton job refuses a PASS without it or for
  another binary; `retire_tagG.sh` moves the tag G verdict and gate logs aside; the gate also asserts lgpsf-hessian's ladder
  banner (`k0 10, step 15, k_max 100, table ladder`) in the cholmod run.
- **Production scripts refuse a non `-H` tree** (a stale `LGA_YMIR_REPO=...-R` export from 2026-10-09 would otherwise run the
  whole campaign on the `-R` worktrees, slated for removal); the TACC block starts with `unset`.
- **PETSc's memory peak over all ranks** (`-memory_view`) in every Newton run's log, not only node 0's samples.
- **R2's seeds 1000 apart** (ymir seeds build i with seed + i: seeds one apart reused one another's probe sets one iteration
  later); R2's wall 24 h until the sweep measures it.
- **R3**: manifest notes were a literal string; self-gated now; its restart glob read `it00..it99` only and matched PETSc's
  `.info` sidecars (SEGMENTS >= 2 only); `tools/plot_beta_iterates.py` likewise.
- **I3** guards before submitting; **environment/60** idempotent with a pinned `ellipsoid_tree-H` worktree (`env.sh`
  `ELLIPSOID_REPO`, the manifest row); `newton_job` defaults 24 / 1152; **R11's record-only arms** restate tag G's row-fit values
  (`FLAGS_PENCIL` carries the table now) and the smokes print the fit layer's failed-row count (`LGH_QC_DEBUG`); `R11 MODE=ladder`
  (the production ladder + adaptive GLR + one Newton step at scale, 16 skx-dev nodes, ~25 SU) added and recommended; the
  `env_check.txt` records the libtool libraries' sha256; stale text in the plan, `flags.sh` and the docs.
- **The 51 rows of R11 with no model** are the fit layer's FAILED rows (status 3 in the dump: no admissible guess at its own centre,
  or a window under two points; a-priori widths 0.1-0.9 km).  A failed row ships nothing, not even its diagonal; tag G's baseline
  guard made that impossible, so this is new.  51 of 1.19 M is harmless for the preconditioner (the GLR takes |Lambda|); the first
  sweep job's first build must be checked for the count (above), and the smoke's `[LGH-FIT-DEBUG]` line gives the cause.

**Decided by Nick after the review (2026-10-11):** REG on 24 NODES, matched with the LGPSF runs for fairness, 48 h (D13 revised);
THE SWEEP GATES EVERY RUN THAT DEPENDS ON GAMMA, REG included: wave A is the sweep alone, and the gamma is chosen after Nick has
inspected the L-curve and the renders of the seven MAP betas (D4, D9).  `R3_reg_baseline/run.sh` defaults to 24 nodes; the plan's
totals carry REG at ~1,150 SU.

**The end-to-end check the review asked for (laptop, 2026-10-11, maintainer's notes, not public):** the
ninth-mesh Newton run with the tag H binary and the production block, cold start, gamma 1e-2, n = 4, against the tag G run of
2026-10-03: the SAME Newton path (15 iterations, builds at 0 / 8 / 11, the full-Hessian switch at 11, the converged cost 51.75624
to every digit); qcE per build 0.149 / 0.181 / 0.193 against 0.183 / 0.228 / 0.210; nnz 25-30% lower; the k-step 15 ladder lands
on 25 fit probes where tag G stopped at 20 (75 applies against 65); CG 60 against 56 iterations; no failed row at any build.  The
stage-3 switch, the CG-budget rebuilds and CG on the table's operator work end to end.

**Still open for Nick:**
3. **Memory at the 48,000 sketch ceiling on 24 nodes**: three independent estimates put the 3.16e-3 and 1e-3 runs at ~150-160 GB of
   192 GB per node (the tag G MAP run peaked at 121-124 GB at a 22-26k sketch).  Thin but positive; the plan's risk 4.  Nothing
   guards it beyond the memory log; a lower `--glr-ell-max` for those two gammas would be a recorded deviation.
4. **The account details** are to be removed before publication (not before the sweep; done 2026-12).
5. (done) The ymir tag `paper-det-H` is on Bitbucket (Nick pushed it on 2026-10-11).

## >>> START HERE (2026-10-11). I7 LANDED (job 3587035) and is synced; the table is being inspected on its 531 impulses. <<<

The laptop gallery (maintainer's notes, not public; one figure per impulse: the whole
continent and a zoom, the table's fits at 10 / 25 / 50 / 100 probes beside the truth; lgpsf's own operator layer under the V4
configuration, production probes over the whole mesh, exact data).  Checked against the R11 dump at the same nodes: the a-priori
`Sp` and the window `W` agree, and ymir's `--apriori-floor` (eigenvalues >= 0.25 x the node mass, applied after the I8 dump is
written) is now in the harness.  The first ten rows (NOTE.md, last section): resolved rows converge (Pine Island trunk 0.50 ->
0.10 over the counts), the 10-probe rung ships needles or fixed entries (errors 0.5-2, three rows above 1), rows whose surrogate
width is below the spacing ship the fixed h circle with the truth beyond the window.  Nick inspects, then more rows, then D2.

## >>> START HERE (2026-10-10). R11 RAN: the table at the albmap_40 MAP is robust, better and cheaper per fit than tag G's ladder; I7 died at launch (a node) and is resubmitted as job 3587035. <<<

**THE REVISED CAMPAIGN PLAN is `CAMPAIGN-PLAN-2026-10-10.md`** (for Nick's review; the three cuts of 2026-10-10, waves 0-D with SU per run,
~5,100-6,200 SU in all, the [REVIEW] items D12-D14).  The cost arithmetic: the maintainer's notes (not public).

**R11** (`R11_rowfit/readout.md` has the full read-out): qcE 0.448 / 0.286 / 0.210 at K = 10 / 25 / 40 against 50 held out, the MAP
run's own ladder 0.479 / 0.291 / 0.223 (its own 5 held out per rung); no rung blew up, zero clamped fallbacks, 19% of rows shipped a
fixed-frame entry, 0.23% had a guess not climbed; nnz 345 M against 467 M (-26%, as predicted); the K = 40 fit 231 s on 16 nodes
against ~635 s per rung on 24 nodes in the MAP run (a quarter of the rank-seconds; the mechanism of the gain is not pinned down --
the work proxy says the table does 24% MORE kernel arithmetic -- see readout.md (c), and READ `[PENCIL-FIT]` RIGHT: it covers one
fit call, i.e. the MAP run's whole seven-rung ladder but only the sweep's last fit; the sweep's windows are 26% LARGER per row, not
smaller).  Head node 77 GB on 16 nodes; the sweep 26 min.  The dump's frames: readout.md, last section.  Build components (readout.md (d)): per build the fits fall from 72% to ~20%, the GLR becomes dominant (~60%, the B matvecs), the
MAP run's 15.2 h would be ~8.3 h.  **Nick (2026-10-10): STRONG LEAN TOWARDS ADOPTION; the FINAL DECISION WAITS FOR I7** (job 3587035,
the 531 impulses; then the R11 dump's rows and the table through the bindings against them).  On adoption: tag the four repos, flip
`FLAGS_PENCIL` to V4 with the ladder 10 / 25 / 40, validate the Newton pipeline on the new flags.
**I7** (job 3579250, 24 nodes, two days in the queue) started 2026-10-10 15:59 UTC on c481-033 and failed the env check within
seconds: `ldd` printed no library line for the tag G binary whose sha256 matched the MAP run's and I8's (libcholmod 0, no BLAS,
no MPI).  Nothing in the run; the node's view of the binary.  `env.sh` now retries `ldd` for up to 10 min (`ac0f640`).  Resubmitted
plainly by Nick as **3587035** (`FORCE=1 PARTS=impulse bash R9_mesh/map40.sh`; the failed manifest kept as
`manifest_3579250_failed.md`).  WHEN IT LANDS: `sync.sh I7_impulse/albmap40_map --big`, then the R11 dump's rows (and the table
through the Python bindings with the I8 a-priori) against the 531 impulses.
**Launch-failure lessons of the night (all in `env.sh` / `submit.sh`):** three jobs died at launch on three different head nodes'
problems (a module tree without impi under gcc/13.2.0; my own too-strict env check; a node where ldd saw no libraries).  The job
start is now defended in depth: the module-chain snapshot fallback (environment/59), the libtool-aware library check, the ldd
retry.  TACC policy (docs, 2026-06-12): no node exclusion without staff approval -- `LGA_EXCLUDE` is retired.  `tools/fitdump.py`
pads per-rank record widths (a 768-rank v6 dump has a different largest mode set per rank).

## >>> START HERE (2026-10-09, late evening). THE TABLE (ROWFIT-REDESIGN.md change 8) is implemented, tested and smoked; ONE validation run on albmap_40 is next. <<<

**2026-10-09, night -- R11's first attempt (job 3586156) died 77 s after it started, before `ibrun`: "module load failed 5 times".**
On compute node c454-001 the module tree had NO Intel MPI under `gcc/13.2.0` (impi left inactive by the compiler swap; `impi/21.9`
known to Lmod only under `intel/23.1` and `intel_sysgcc/23.1`), while on the login node the same `module load gcc/13.2.0` swaps
`impi/21.11 => impi/21.9` as it always has (environment/57 built fine in idev only because the login shell already had the chain
loaded; it does no `module reset`).  The same `env.sh` ran I8 on skx-dev the day before.  Not yet known whether one node's tree
was stale (a mount, a rolling image) or TACC changed the tree.  FIX (`common/env.sh`): after the five attempts the job falls back on
the environment recorded on the login node by `environment/59_env_snapshot_LOGIN_NODE.sh` (`common/tacc_env_snapshot.sh`,
gitignored); `lga_env_check` records "modules from: chain | snapshot", the resolved `libmpi`, `ibrun`, and refuses unresolved
libraries or no launcher.  Every queued job (I7!) sources `env.sh` at START, so the pull + snapshot protect I7 too.  TACC POLICY
found on the way (docs, 2026-06-12): do not request or exclude specific nodes without staff approval -- `LGA_EXCLUDE` is retired
(`common/submit.sh`).  The snapshot (173 variables, incl. `TACC_MPI_GETMODE`) is in place on TACC since 2026-10-10 02:25 UTC.
ATTEMPT 2 (job 3586220, head node c454-004): the module chain WORKED there ("modules from: chain"), so the first failure was
c454-001's alone (booted 2026-09-29, not drained, cause unknown) -- but the new env check REFUSED the binary for ymir's own libtool
libraries (libymir, libmangll, libp4est, libsc are "not found" by ldd of the `.libs` binary and put on the library path at run time
by the wrapper script ibrun launches; the old check never looked at them).  Fixed: a library is unresolved only if the build tree has
no copy of it either.  ATTEMPT 3 is the plain `FORCE=1` resubmit after `git pull` (save the manifest first:
`cp manifest.md manifest_3586220_failed.md` in `R11_rowfit/albmap40map_sweep_V4/`); `env_check.txt` should end "env check OK".

Nick wrote down his mental model of the row fit; the code differed in five places (one baseline per row at the node, not per guess;
a 0.05 certificate stopping every ladder; the counting rule counting the spike; the top circle rung ON the containment bound;
coarse scores inside the ladder with a full-window re-score only at the guard).  He decided from first principles ("the simplest,
most easily justified method that still performs well") that the method is the table: the a-priori ellipsoid at the surrogate mean
and circles h / sigma / 3 sigma at the node; every guess whose own frame is admissible climbs its own cold LG ladder AND contributes
a fixed-frame entry at every level; the best cross-validation entry of {guesses} x {levels} x {fixed, fitted} ships, ties to fewer
fitted parameters; the counting rule counts what each entry fits; no certificate, no separate baseline, no full-window re-score
(the coarsened window is all the fit sees); the floor 0.3 spacings of the quadrature at each guess's own centre (the companion rule
that makes coarse-only scoring safe); a guess whose own frame fails the rules is not climbed.  `ROWFIT-REDESIGN.md` change 8 has
the paragraph and his choices on the open points.  Implemented behind flags (every option OFF = tag G): lgpsf `fef583e`
(`LadderScope::Table`, `table_rungs`), lgpsf-hessian `534f3b4` (`ladder_table`, `ladder_patience`, `rows_guess_skipped`), ymir
h1exp `8d0f2efd` (`--pencil-ladder-table`, `--pencil-ladder-patience`, `[PENCIL-TABLE]`, two `[CONFIG]` fields).  Tests: lgpsf
246 / 246, the MPI gate bitwise at n = 1 / 2 / 4 (a table pass added), lgpsf-hessian test_fit at n = 1 / 2 / 4.  Ninth-mesh smoke
(maintainer's notes, not public; V4 / V4_pat / V4_f01): rung 1 qcE 0.296 (V3 0.309, tag G
0.327), 0.190 at 25 probes (V3 0.192), nnz 463k (-1.5% vs V3, -26% vs tag G), the cancelling pairs GONE (|c| max 0.28 / 1.4 against
V3's 2.6e9 / 6.6e8; 0 rows outside the window, 0 below the floor), a fixed-frame entry won on 11.6% of rows, 11 rows had a guess not
climbed; the floor at 0.1 brings the pairs back and is worse at rung 1 (0.305); patience off is neutral and costs 6%; fit wall 22.6 s
= tag G's 22.8, above V3's 16.9 (LM evaluations +4% only; the rest is the fixed column's two basis evaluations per entry -- reusing
them in its CV would recover ~2 s, noted, not done).  `flags.sh` `FLAGS_ROWFIT_V4`; `R11_rowfit/run.sh` ARM=V4 is the default.
**Nick, on TACC, in order:**
```
# login node: the three worktrees at the 2026-10-09 late-evening heads (ymir-uqice-R, lgpsf-R, lgpsf-hessian-R); if the -R
# worktrees from the afternoon exist, remove them first (git worktree remove $WORK/<repo>-R) or set LGA_ROWFIT_* / adjust
bash $WORK/lgpsf-antarctica/environment/56_rowfit_worktrees_LOGIN_NODE.sh
# idev -N 1 -n 48 -m 120 : the build (the strings check at the end must show every count > 0), then lgpsf-hessian's tests
bash $WORK/lgpsf-antarctica/environment/57_build_rowfit_IDEV.sh 2>&1 | tee $WORK/build_rowfit.log
bash $WORK/lgpsf-antarctica/environment/58_ctest_rowfit_IDEV.sh 2>&1 | tee $WORK/ctest_rowfit.log
# login node: point the campaign at the new worktrees for THIS job only (env.sh keeps tag G's by default), then THE run:
# the table (ARM=V4, the default) at the albmap_40 MAP, sweep 10 / 25 / 40 against 50 held-out probes, the fit dump
export LGA_YMIR_REPO=$WORK/ymir-uqice-R LGA_LGH_REPO=$WORK/lgpsf-hessian-R LGA_LGPSF_REPO=$WORK/lgpsf-R
cd $WORK/lgpsf-antarctica/results_h1exp && MEMLOG=1 bash R11_rowfit/run.sh          # skx-dev, 16 nodes, 2 h
# when done: bash common/sync.sh R11_rowfit --big   (the fit dump: the laptop's bounds_check.py / bigc.py / floor_touch.py)
```
Read-out against the MAP run's own production ladder (R11's header): no rung blows up, the dump obeys the rules, qcE at 25 / 40
within a few percent of production's at the same counts, the fit wall per rung comparable, nnz lower -> ADOPT (tag the four repos,
flip FLAGS_PENCIL to V4).  `[PENCIL-TABLE]` gives the fitted-frame / fixed-frame split and the guesses not climbed.  I7 / I8 at the
albmap_40 MAP are still queued (skx normal).  The column-owner plan (change 6) is PARKED.  The `docs/` equation series is at tag G and
does not describe the table yet.  Earlier blocks of this section (the afternoon's change 7 and the morning's state) follow.

## (earlier START HERE, 2026-10-09 morning). The albmap_40 MAP RUN IS DONE and synced (`R9_mesh/albmap40_newton/`: converged to rel_g 1e-5, iteration stamps 0-33, 15.2 h on 24 nodes = 365 node-hours against the anchor's 47; head node 120.8 GB; the read-out block "2026-10-09 -- the albmap_40 MAP run" below: 51% of the wall in the row fits, 22% CG solves, 19% GLR of which the B matvecs 14%); I7 (531 impulses) and I8 (the a-priori dump) at that MAP are still in the queue, chained. Tool: `tools/wall_breakdown.py <run.log> --builds`. WHEN I7/I8 LAND: `sync.sh I8_apriori/albmap40_map --big`, `sync.sh I7_impulse/albmap40_map --big`, then step 2 of `ROWFIT-REDESIGN.md` on the 531 impulses. EARLIER: QUEUED on Stampede3 (Nick submitted 2026-10-08; `R9_mesh/map40.sh`): the albmap_40 MAP RUN (the production Newton solve, gamma 1e-2, B1's flags, cold start, 24 nodes, 24 h; `R9_mesh/albmap40_newton/`) and, chained on it with afterany, the a-priori dump at that MAP (`I8_apriori/albmap40_map/`, skx-dev 16 nodes) and 531 impulses at that MAP (`I7_impulse/albmap40_map/`: the 31 points of `points_dev.txt` + 500 random albmap_40 nodes, `points_map40.txt`; 24 nodes, 4 h). R3 and the B1 reruns may still be finishing. ON RETURN: `sync.sh R9_mesh/albmap40_newton --map`, `sync.sh I8_apriori/albmap40_map --big`, `sync.sh I7_impulse/albmap40_map --big` (5 GB of phi files + the 145 MB mesh dump); read out the Newton run (iterations and wall against the anchor's 30 in 5.8 h, sketch widths and kept ranks per build, mem_node0.txt, the a-priori stage's flagged rows), then the laptop harness on the 531 impulses (maintainer's notes, not public). THE CAMPAIGN STAYS ON HOLD; the block "2026-10-07/08 -- the undermeshing investigation" below has what was found. DECIDED TENTATIVELY (Nick, 2026-10-08, `ROWFIT-REDESIGN.md`): per-guess cold ladders with the a-priori guess at the surrogate mean, coarsening at 250 points / eps 0.3, probe rungs 10, 25, 40, ... 100, freezing converged rows as an option -- validated first on the 531 impulses, then by Hessian builds + CG A/B at the MAP on skx-dev. Still pending: refined quadrature (not adopted), the paper's mesh (maintainer's notes, not public). <<<

**2026-10-09, evening -- the row-fit redesign + the robustness fix (change 7) are implemented behind flags; ONE validation run
on albmap_40 is next (Nick: no A/B; "fix the robustness problem in as simple and justifiable a way as possible, without tanking
performance").**  The afternoon's smoke found the mean-centred a-priori guess (change 1) shipping a degenerate frame at 10-15 probes
(a 31 km x 8 m needle with a coefficient of -2e125 through the containment rule's escape hatch; maintainer's notes, not public;
the mechanism, with why cross-validation cannot see it, in `lgpsf/dev/degenerate-frames-note.md`).
Decided and implemented (ROWFIT-REDESIGN.md change 7): the frame floor stays a collapse guard at 0.1 local spacings (a mesh-width
floor would touch 57-70% of albmap_75's rows); containment counts the centre's displacement; a
row with no admissible candidate ships its a-priori baseline, nothing is clamped (`--pencil-reject-inadmissible 1`).  Ninth-mesh
smoke, V3 = V2 + the fix: rung 1 qcE 0.309 (tag G 0.327; the unguarded redesign 3e10), 0.192 at 25 probes, 94 of 6,279 rows
rejected, nnz -25%, fit wall 17 s against 23; the dump obeys both rules on every shipped row.  RESIDUAL for Nick: 57 rows at 10
probes (9 at 25) still ship cancelling pairs on frames AT the floor (|c| up to 2.6e9, error share 0.000; tag G ships worse today).
Tests: lgpsf suite 240 / 240, MPI gate bitwise at n = 1 / 2 / 4, the tag G path bitwise against the pre-change Python module,
lgpsf-hessian test_fit at n = 1 / 2 / 4.  Heads: ymir `21260b6d` (h1exp), lgpsf `be55d43d`, lgpsf-hessian `eda97674`.
**Nick, on TACC, in order:**
```
# login node: the three worktrees at the 2026-10-09 heads (ymir-uqice-R, lgpsf-R, lgpsf-hessian-R)
bash $WORK/lgpsf-antarctica/environment/56_rowfit_worktrees_LOGIN_NODE.sh
# idev -N 1 -n 48 -m 120 : the build (the strings check at the end must show every count > 0), then lgpsf-hessian's tests
bash $WORK/lgpsf-antarctica/environment/57_build_rowfit_IDEV.sh 2>&1 | tee $WORK/build_rowfit.log
bash $WORK/lgpsf-antarctica/environment/58_ctest_rowfit_IDEV.sh 2>&1 | tee $WORK/ctest_rowfit.log
# login node: point the campaign at the new worktrees for THIS job only (env.sh keeps tag G's by default), then THE run:
# the redesign + the fix (ARM=V3, the default) at the albmap_40 MAP, sweep 10 / 25 / 40 against 50 held-out probes, the fit dump
export LGA_YMIR_REPO=$WORK/ymir-uqice-R LGA_LGH_REPO=$WORK/lgpsf-hessian-R LGA_LGPSF_REPO=$WORK/lgpsf-R
cd $WORK/lgpsf-antarctica/results_h1exp && MEMLOG=1 bash R11_rowfit/run.sh          # skx-dev, 16 nodes, 2 h
# when done: bash common/sync.sh R11_rowfit --big   (the fit dump: the laptop's bounds_check.py / bigc.py / floor_touch.py)
```
Read-out against the MAP run's own production ladder (R11's header): no rung blows up, the dump obeys the rules, qcE at 25 / 40
within a few percent of production's at the same counts, the fit wall per rung comparable, nnz lower -> ADOPT (tag the four repos,
flip FLAGS_PENCIL to V3).  I7 / I8 at the albmap_40 MAP are still queued (skx normal).  The column-owner plan (change 6) is PARKED.

**2026-10-09 -- the albmap_40 MAP run (R9_mesh/albmap40_newton), read out.**  Production flags on albmap_40, cold
start, 24 nodes: converged (final gradient norm 4.6e-7), iteration stamps 0-33 against the anchor's 0-30, 8 pencil
builds against 6, 275 CG iterations against 222 (8.1 per Newton iteration against 7.2), probes per build 35-45
against 20-40, kept rank 14,779-17,103 against 14,881-17,371 (the sketch to 25,841 columns), mean Krylov iterations
per incremental Stokes solve 162 against 240 (18-22 at the start, ~300-330 at the MAP against ~400).  Wall 54,772 s
= 15.2 h = 365 node-hours (the anchor 21,048 s = 5.85 h = 47).  Head node peak 120.8 GB (the model said ~95).
`tools/wall_breakdown.py` (seconds, share; the anchor in parentheses):

| component | albmap_40, 24 nodes | albmap_75 anchor, 8 nodes |
|---|---|---|
| CG Hessian solves | 12,133 (22%); 44 s per CG iteration | 11,815 (56%); 53 s |
| objective / gradient / line search | 1,647 (3%) | 1,977 (9%) |
| probes | 1,751 (3%); 330 applies, 5.3 s each | 1,371 (6.5%); 195 applies, 7.0 s each |
| row fits | 28,141 (51%); 250-5,300 s per build | 2,157 (10%); 13-760 s |
| symmetrization | 46 | 7 |
| GLR conversion | 10,475 (19%) | 3,602 (17%) |
| ... Z-solves in the sketch | 2,522 | 1,061 |
| ... B matvecs | 7,703 (14%); nnz 440-630 M | 1,444 (7%); nnz 43-89 M |
| ... orthogonalisation | 2,109 | 1,564 |
| ... T formation / eigensolve / other | 493 / 135 / 70 | 374 / 227 / 37 |

- **The row fits** are the problem, as predicted: window nodes per row 2,900-4,100 against 1,100-1,350 (the window
  is a physical ellipse); fit points 2.3-2.5e9 per build against 2.7-3.3e8 (coarsening above 3,000 trims the
  largest windows only: 51-66% of the window nodes are fit points); LM evaluations 1.4-2.1e9 against 0.3-0.6e9;
  work (points x evaluations x modes) 6.4e12 against 6.9e11 (x 9); the busiest rank 20-23x the mean before the
  balance, which evens the wall to max/mean 1.00; fit wall 4,800 s at 45 probes against 763 at 40 (x 6.3 at 3x
  the ranks).  The ladder stepped 10, 15, ..., 45 (7-8 rungs per build at the MAP).  The redesign's three fit
  changes attack exactly this: coarsening at 250 / 0.3 (~10x fewer points per row), rungs of 15 (Σk 130 against
  220 to reach 45), per-guess cold ladders (-20% evaluations).
- **The B matvecs of the GLR sketch** are the next item: the stored entries per row (window intersect the 6-sigma
  ellipsoid) triple with the mesh as the rows do, so nnz is 6-7x and the matvec cost per sketch column follows;
  870-1,360 s per build.  Not touched by the fit redesign; a smaller tau_assemble or an entry threshold would.
- **Everything else behaved**: the CG part costs 2.5x the node-seconds of the anchor for 2.9x the dofs (the
  Krylov counts), the line searches less than on albmap_75, the probes 1.3x, the prior solves and the dense GLR
  stages scale.  With the fit brought to ~2,000 s and the matvecs halved the run would be ~7 h = 170 node-hours,
  the x 3.6 of the mesh-switch table.

**2026-10-07/08 -- the undermeshing investigation: what was done and found.**  (Record and scripts: maintainer's notes, not public;
data: `I7_impulse/albmap40_dev/`, `I8_apriori/albmap40/`.)
- **Jobs (skx-dev):** I7 on albmap_40 at the interpolated MAP, 31 impulses, 17 s per Gauss-Newton apply on 16 nodes, head
  node 38 GB, with the element dump (`BASAL_MESH=1`); I8 (new, `I8_apriori/run.sh`: ymir's `--apriori-dump` inside the
  cheapest pencil build), 8.5 min on 16 nodes, head node 74 GB; its first submission died at launch on a bad node.
  Which dumped covariance is which: `ap_b1_Sxx..` = the LOCAL RECIPE (0.627 ell, the 1.67 stretch, the 50 km cap: the
  fallback's source), `ap_b1_Sxx_s..` = the surrogate's, THE ONE THE FIT TAKES (floor 0.25, the isotropic fallback on
  flagged rows); 95,903 of 1,190,403 rows flagged on albmap_40 at the interpolated MAP (8%: 65k velocity-fixed, 26k
  non-PD moments).  The dump's coordinates and masses are identical to the impulse job's.
- **The true impulses on albmap_40:** the fast rows are resolved (minor axis 3-8 node spacings, 26-215 nodes inside
  one sigma); the slow interior is not (3 nodes inside one sigma on an 18 km spacing; two rows have ONE node in their
  a-priori window).  The centroid of the true impulse sits 15-55 km from the node on the trunk and grounding-line
  rows (one to three a-priori sigma); the SURROGATE MEAN sits 2-6 km from that centroid (Whillans and Totten excepted:
  two-lobed or needle-shaped truths); the surrogate covariance matches albmap_75's a-priori at the same points to a
  few percent.  Figures: `look40/impulseNN_<label>_{context,zoom}.png` (rows albmap_75 production fit, albmap_40 as
  production, albmap_40+; columns 10 / 25 / 50 / 100 probes and the truth); errors in `look40/true_impulses.txt`.
- **The coarse-mesh fits against the fine-mesh truth:** the albmap_75 production fit, read as a kernel and evaluated
  at the albmap_40 nodes, is off by 0.14-0.22 on resolved trunk rows and by 0.9-3.4 on the margins and slow rows at
  100 probes -- but only 0.2-0.6 at 25 probes: the misuse of modes is largely a high-probe-count phenomenon.
- **Refined fitting quadrature (`refine.py`):** Lobatto points inside the GLL-3 elements, the probe interpolated as the
  FE function it is, restricted assembly B = m_rho I^T (w . k), a resolution cap on the ladder.  Synthetic test: fixes
  the misuse (continuum error 29-136% -> 7-9% on one-cell-wide rows).  Real rows: honest and stable kernels (energy
  ratio 1.0, a one-number misuse detector) but NOT more accurate at the nodes on one-cell-wide rows (production
  0.06-0.13 by misuse vs 0.12-0.26 honest); a modest gain on resolved rows; without the cap it is seed-unstable.
- **The centre, with the real surrogate mean** (29 rows x 2 seeds; `validate_ap/`): always-mean beats always-node by
  8% at 50-100 probes and not at all at 25; two complete fits chosen by 5 held-out probes beat both at every count
  (3-7%) and cap the worst case at 0.15; the library's CV score is the better chooser at 100 probes, the held-out
  probes at 10-25.  Nick's one-candidate plan (a-priori guess at the surrogate mean, circles and window at the node):
  a wash at 25, a gain at 50-100; its rung-1 choice agrees with the oracle 43-66% of the time.  The a-priori shift
  predicts the ends: below half a sigma the node, above two sigma the mean.
- **Warm starts on the ladder (`cold_vs_warm.py`):** production ALREADY refits every initial guess at every rung; the
  warm start is one extra candidate (neutral in true error, +14-20% VarPro evaluations).  PATIENCE is what costs
  accuracy at 100 probes (every rung to the cap: 0.296 -> 0.269 for +25% evaluations); the counting rule
  k >= 2 (m + 4) caps the ladder at 6 modes for 25 probes and 45 for 100 ("Exhausted" at 45 is that rule).
- **Sizing the albmap_40 Newton run:** B2 measured 153 GB per node for one 50-probe build at 12 nodes (sketch 21,678,
  kept 14,908 = albmap_75's 14,894), so 8 nodes do not fit; 16 would (~125 GB); 24 = albmap_75's load per rank.
- **Script changes:** I7/I8 take `BETA=`, `WALL=`, `NODES=`, `PARTITION=`, `OUT=`, `POINTS_FILE=`, `BASAL_MESH=1`, and a
  lazy bank check when chained (`SBATCH_DEP`); `R9_mesh/map40.sh` chains the three jobs; `sync.sh` skips `mesh/`
  unless `--big`.

**2026-10-07 -- the hold, and the dev jobs.**
- **Nick's reading of the fitted-impulse galleries** (`fitted_impulses_k100.png`, the 23 typed rows of the R4c repeat
  dump at 100 probes, drawn as assembled): albmap_75 is severely undermeshed for the LG fit.  The "impulses" carry
  mesh artifacts, and many fits do not use the LG modes as intended: negative lobes land between grid points where
  the fit never evaluates them, to match the values ON the grid.  It still works, but not by the intended mechanism
  (the PIG study saw the same on its coarse meshes; it went away with refinement).  The robustness is worth a
  sentence; the undermeshed regime is not the target and does not illustrate LG fitting.  Also: the true impulse
  centre is shifted from the ellipsoid centre in many cases, and LG modes are spent shifting the fitted centre
  rather than adding structure -> try the SURROGATE MEAN as the centre (the production fit pins the centre at the
  row's own node: docs/pencil/single_row_fit.tex "centre pinned, mu = x_rho").
- **What ymir can give for that, found in the code:** `--apriori-dump PREFIX` writes, inside a pencil build, the
  inputs (x, y, mass, H, eta, bcoef, ux, uy, ell), the a-priori covariance handed to the fit (Sxx, Sxy, Syy) and the
  surrogate's raw moments per kernel (`ant_apriori_surrogate_dump`: V, mux, muy = the FIRST MOMENT over V = the
  surrogate mean, T = second moment about it; kernel 1 = the hessian-like one the fit uses; a flagged row carries
  its own node as mean).  The a-priori stage is seconds on albmap_40 (12 basal CG+GAMG solves, n = 1,190,403); the
  build around it is the price: `I8_apriori/run.sh` makes it the cheapest one (10 probes, no QC, `--pencil-cache 200
  --glr-adapt 0` as the R4 discs, one CG iteration, one line search; LGA_GLR_CHECK=0).  `--dump-basal-mesh` (the
  exact plotting triangulation, per-rank text, runs at setup before the optimization) is added to I7 by BASAL_MESH=1;
  tools/basal_mesh.py reads it.  The impulse job writes phi_k.petsc, impulse.txt (node, mass), coords_{x,y}.petsc
  in the mesh frame.
- **skx-dev sizing** (qlimits 2026-10-05: 16 nodes, 2 h, 2 running / 4 submitted per user): an albmap_40 job
  without the pencil (B3_coords/albmap40_n12: setup + state solve + one CG iteration + line search) took 310 s on 12
  nodes and 221 s on 24, head node 40 GB (B2_memcheck before its build); one GN apply ~20-30 s at 16 nodes, so 31
  impulses ~15-20 min; the a-priori job ~15 min (the N = 50 build on albmap_40 took 1,358 s and 128 GB head on 12
  nodes; this one is far smaller).  Both fit the 2 h limit with a wide margin.
- **Laptop side:** the lgpsf Python bindings are built (lgpsf's `build-py/bindings`, py3.11 = t3toolbox;
  head 1ca842f of 2026-10-04) and import; `fit_from_probes(x, m2_diag, z, y, default_mu, config=ProbeFitConfig(mu=
  MuPolicy.Pinned|Free|PinnedThenRelease), guesses=[InitialGuess(sigma, mu=...)], target_mass=m_rho)` fits one row
  from probe pairs with the centre pinned anywhere or free; `eval_expansion(model, x)` evaluates it.

**Later on 2026-10-06 (Nick: the R9 inputs are committed; step 3 and the R4c rerun are queued with the three
nodes excluded; step 3 runs while the repeats finish).**
- **rep3's field against the anchor's** (its bank came with an early `--map` sync): identical to 1e-6 decades over
  90% of the area and 9e-6 over 99%; the whole difference sits in two spots: 64 nodes near (2236-2252, -1079) km
  by Totten Glacier, up to 2.2 decades (anchor -0.18, rep3 -2.38 in log10), and the 3-node spot near
  (2222, -944) km where the tag F run also differed (rep3 sides with tag F: -0.68 against the anchor's -0.13).
  So the 1.1e-4 cost difference is two bistable local features, not a different field.  The other five
  repeats were not finished at that sync; redo `sync.sh R2_newton_fn --map` when they are and compare all six.
- **The balance distribution at the MAP, from the R4c repeat job's dump at 100 probes** (`make CONFIG=h1exp
  balance_numbers_h1exp`): per owner rank the fitting seconds are 2,171 (busiest) / 126 (mean) / 83 (median):
  max/mean 17.2, the busiest rank holds 4.5% of all 48,463 s; by the work instrument 20.9, by fit points 21.5;
  7.7% of the rows carry half of the seconds; 94% of the seconds are movable (98% on the busiest rank).
- **Impulse candidates by type (PLAN M3): 23 points**, computed from the I3 dump and the mesh (scratch script,
  to be moved into I7_impulse/ once Nick chooses): per region (Pine Island, Thwaites, Whillans, Byrd, Totten,
  Lambert, Recovery, Slessor) the fastest node within 60 km (trunk) and the node of largest speed gradient
  within 60 km but 8 km off the trunk and 10 km off the margin (shear margin); grounding-line nodes (fast,
  within 6 km of the outer boundary: for Pine Island, Thwaites and Totten the trunk node IS on the margin);
  three slow interior nodes.  NO "nunatak" type: the mesh has no interior boundary loops (rock outcrops are not
  cut out of it).  The fitted kernels at the 23 (R4c dump, 100 probes) were sent to Nick as an image: dipoles
  and elongated lobes along the fast trunks and margins, broad oscillatory kernels on the Siple Coast, ringed
  isotropic ones in the slow interior, and at the Totten trunk a degenerate needle (sigma 18.5 km along one
  line) -- that row sits at the bistable Totten spot above.  Proposal: run I7 at all 23 (one Hessian apply
  each) and pick 5-6 by inspection, as the plan says.

**100 random impulse locations added (2026-10-06, Nick), RESAMPLED the same day as random NODES.**  Spatially
uniform darts (bounding box, off-mesh rejected, nearest node) were tried first and landed almost entirely on the
coarse interior (54 of 100 below 10 m/a); Nick: the important rows are near the boundary, so draw node INDICES
uniformly instead, which follows the mesh density.  100 nodes without replacement, numpy seed 20261006
(`I7_impulse/candidates/random_points.txt`).  With the 23 typed ones they are `I7_impulse/points.txt` (123 points;
each label on the line ABOVE its point, since run.sh drops whole-line comments only).  At 123 GN applies the
2 h walltime of the impulse job holds (the REG table job did 200 applies in 31 min on 4 nodes).  The node
sample follows the fine mesh: observed speed quartiles 3 / 12 / 39 m/a (40 below 10, 6 above 100), windows of 2-200 km
half-width holding 5-500 nodes (one Siple Coast row 17,919); per-row qcE at 100 probes quartiles 0.07 / 0.11 / 0.23,
14 above 0.3, 3 above 0.5 (candidates/qc_rows.txt); 97 of 100 have a fit and a held-out response (#094 is a
baseline row).  Four
degenerate fits among the 100 (#012, #054, #055, #100: fitted sigma 0.7-7.6 km against windows of 2-17 km,
spike-only or overflowed rows; tag G leaves them, lgpsf's frame floor / ceiling would catch them).
Galleries sent to Nick (typed, random, map).  **Also on the finest mesh (Nick, 2026-10-06):** the same 123 points
on albmap_40 at the interpolated MAP (`R9_mesh/inputs/beta_albmap40.petsc`, as the mesh study; 24 nodes, 2 h;
the points are mapped to their nearest basal node on that mesh): `IMPULSE_MESHES="albmap75 albmap40"
PARTS=impulse bash waveD.sh`.  The fine-mesh impulses go beside the albmap_75 ones in the gallery (same points,
the truth at two resolutions) and feed the mesh-study read-out; the mesh part later skips a mesh already run.

**Fitted impulses AS ASSEMBLED (2026-10-06, Nick asked for the window and the 6-sigma truncation).**  The dump
reader (`tools/fitdump.py kernel`) applied the window already but not the fitted tau-ellipsoid; it now applies
both (tau from the dump header, `tau_assemble` = 6 in production; `tau=np.inf` opts out), the rule of lgpsf's
`assemble_sparse`: support = window (a-priori ellipsoid at `--pencil-tau-window 3.5`) intersect {||u|| <= 6}
in the fitted frame.  The candidate gallery (`I7_impulse/candidates/candidates.py`) and the paper gallery's
fit panel (`fig_impulse_gallery/make_fig.py`) now draw the row's kernel AT THE MESH NODES of that support on
the mesh triangulation, zero elsewhere, with the window (dashed), the tau-ellipsoid (dotted) and the 1-sigma
ellipse (solid); the panel covers the whole window.  The gallery was self-tested with truth := the assembled
fit (both panels agree; the truth panel's node value is the neighbours' mean by design, so a coarse-mesh row
shows its peak only on the fit side).  FINDING: for margin rows the window reaches over the ocean / shelf,
where the mesh has no node, and the fit's objective never sees that region, so the fitted FUNCTION puts its
largest lobe there (Pine Island trunk: 39% of the support area has no node and 85% of the kernel's grid mass
sits there; Thwaites trunk 52% / 98%; Totten trunk 77% / 95%; interior rows 0%).  Harmless for the operator
(no nodes there means nothing is assembled), but a regular-grid picture of such a row is misleading and its
colour scale is set by a lobe that does not exist: every fitted-impulse picture must be nodal.  The row's node
count is in each title (margin trunks 200-400 nodes; a coarse interior row 10-15).

**Per-row qcE at the impulse candidates (2026-10-06, Nick asked).**  The fit dump's `.qc.rank<r>` sidecar
holds per row the numerator and denominator of the held-out energy ratio (lgpsf-hessian fit_impl.hpp; reader
`tools/fitdump.py load_qc`; qcE of any row set = sqrt(sum num / sum den)).  Numbers for the 23 candidates at
10 / 25 / 50 / 100 probes with the row's percentile: `results_h1exp/I7_impulse/candidates/qc_rows.txt`
(scripts beside it).  At 100 probes (global 0.108, median row 0.091): the fast trunks and margins 0.10-0.31
(54th-86th percentile); the Siple Coast margin 0.45, Byrd margin 0.39, Recovery margin 0.51 (91st-96th);
Totten trunk 0.83 and Totten margin 1.01 (99th-100th: the fit fails there; the trunk row is the degenerate
needle at the bistable spot); the two slow interior rows 0.02-0.03 with a held-out response energy ~0 (their
rows barely respond).  The response energy is extremely heavy-tailed (fast rows 1e4-1e8 times the median row),
so the global qcE is the fast rows' number.  Rows with qcE > 0.3 are 15% of the rows at 100 probes and carry
25% of the residual energy but 1.7% of the response energy; > 1.0: 0.5% of rows, 0.1% / 0.0%.  A continental
map of the per-row qcE (sent to Nick) shows the error concentrated on the margins, the Transantarctic
outlets and the fast trunks at 10 probes, and at 100 probes left mostly on the ice margin and a lattice of
isolated rows inland.

**PILOT READ-OUT (2026-10-06; wave C, B3, the pilot and B2 synced).**
- **The table's 1e-2 column (GN, 5 jobs): all done, no solver failures.**  kappa_0 / kappa_1: REG 2.16e7 / 8.9e5;
  LG10 973 / 611; LG25 524 / 285; LG50 342 / 231; LG100 200 / 105 (LG10 stopped at the cap of 200 steps, the
  others by the rule at 100).
- **Fixed-count builds at the anchor MAP (8 nodes, 384 ranks):** build 669 / 848 / 1,588 / 2,984 s at 10 / 25 /
  50 / 100 probes (the 100-probe fit itself 1,665 s, the probes 821 s, the low-rank step ~500 s at sketch 23,060,
  kept 14,893); PETSc's aggregate peak 586-600 GB = 73-75 GB per node, head node 76-80 GB.  The memory model's
  92 was 20% high at 8 nodes.  The table job at 1e-3 (sketch at the 48,000 ceiling) is the one still to watch.
  REG on 4 nodes: 195 GB total, 31 min.
- **R4c:** the main sweep job (albmap75, 3567880) DIED at launch: an I/O error on its head node c477-101
  ("echo: write error: Input/output error" in the SLURM script, "CONFIG CHECK FAILED (rc 2)", an abort in a
  VTK write); the env check had passed seconds before.  A THIRD flaky node after c485-041 and c486-081.  Its
  repeat with the other held-out set (albmap75_qc1100) ran the identical fit and finished: build 4,752 s,
  qcE 0.437 / 0.270 / 0.170 / 0.108 at 10 / 25 / 50 / 100 probes, 605 GB, head 77 GB.  Its fit dump and
  a-priori dump are on TACC, NOT synced yet (`sync.sh R4_area/albmap75_qc1100 --big`).  The main job is to be
  rerun (`mv R4_area/albmap75 R4_area/albmap75_iofail`, then `PARTS=sweep` with `LGA_EXCLUDE`).
- **I3:** the five dumps are done; `make CONFIG=h1exp map` draws F4 from the anchor's dump (sane).
- **B3 at 3 / 16 / 24 nodes:** done (170,494 / 805,011 / 1,190,403 basal parameters).  The anchor MAP is
  interpolated to the three meshes (`results_h1exp/R9_mesh/inputs/beta_albmap{150,50,40}.petsc`, 1.4 / 6.4 /
  9.5 MB, 1,209 / 32 / 39 target nodes outside the source hull): NOT committed, Nick to allow (17 MB).
- **B2 (tag G, albmap_40, 12 nodes, one 50-probe build):** sketch 21,678, kept 14,908; 1,448 GB = 121 GB per
  node mean, head node 138 GB.
- **Row balancing at the MAP (`make CONFIG=h1exp balance_numbers_h1exp`):** before, the busiest rank's own
  rows hold 26 / 25 / 23 / 21x the mean work at 10 / 25 / 50 / 100 probes (57x by window nodes); moved 9,401 /
  9,314 / 8,845 / 8,051 row fits = 2.3 / 2.3 / 2.2 / 2.0% of the rows, 1.6 / 3.4 / 5.7 / 9.2 GB on the wire,
  0 / 87 / 556 / 1,350 reverted by the byte cap; predicted after 1.10.  The busiest rank's own rows would take
  82 / 334 / 864 / 2,123 s against the balanced fit wall of 28 / 127 / 573 / 1,665 s (2.9x / 2.6x / 1.5x / 1.3x).
  The dump's distribution follows when the qc1100 dump is synced.
- **The repeats:** rep3 (seed 20260806) CONVERGED in 26 iterations to cost 2004.846 (misfit 1673.419, reg
  331.428), the anchor's is 2004.620 (1673.098, 331.522): 1.1e-4 apart in the cost, a different local state
  (the old configuration's split was 1.1e-5).  Reps 1, 2, 4, 5, 6 were at rel_g 1e-3 ... 4e-3 after 5 h,
  nearly done.  TO DO when they are: `sync.sh R2_newton_fn --map` and compare the six fields with the anchor's
  (as the tag C / F / G comparison above); Nick's rule: "if the repeats' converged values differ
  significantly, stop and assess together".
- **R3** at rel_g 0.59 after 4 h.  **B1 reruns:** 1e-3 at rel_g 0.12 after 8.4 h (6 builds), 3.16e-4 at 1.8
  after 9.7 h; **1e-4** at 0.75 after 46.6 h, ending at the walltime.
- **Impulse points (M3), proposed from the dump** (mesh frame, km; the fastest node within 40 km of the site;
  observed / MAP speed in m/a): Pine Island (-1610, -273) 3483 / 3421; Thwaites (-1552, -468) 2719 / 2567;
  Whillans (-484, -551) 386 / 404; Byrd (406, -966) 606 / 581; Totten (2253, -1096) 1314 / 1237; Lambert
  (1660, 676) 348 / 348; Recovery (-448, 861) 261 / 258; Slessor (-418, 1068) 289 / 288; two slow interior
  nodes (1187, -847) 2 / 2 and (595, 369) 4 / 5.  Nick to choose; `points.txt` then needs a .gitignore exception.
- **Queue for step 3:** 9 jobs queued or running (5 repeats, R3, 3 sweep runs); `PARTS="table spectra pcg
  discs"` is 36 jobs and the R4c rerun 1: 46 of the 60 allowed.  The mesh part (9) and the impulses (4) go
  after the repeats leave the queue.

**Decided by Nick after that (2026-10-05, the day's last decisions), and done:**
- **T4: the full-Hessian block is DROPPED** (`R6_spectra/table.sh` default `HESSIANS=gn`: 20 jobs).  **REG's
  GN spectrum is ADDED** (`waveD.sh` part `spectra`: REG on both Hessians, 10 jobs).  Nick agrees with the
  table of where the GN and the full Hessian are used; it is in PLAN.md under F7 + T4.
- **Queue limits (Nick ran `qlimits`; general machine facts, fine to keep):** skx per user: 60 jobs submitted,
  40 running, 256 nodes in use; per job 256 nodes, 48 h.  skx-dev: 4 submitted, 2 running, 16 nodes, 2 h.
  Counting: now in the queue 3 (the two reruns, 1e-4); wave C 7; B3 3; the pilot 12 (5 table + 2 sweep + 5
  dumps) = 25 jobs, 195 nodes if all ran at once.  Wave D's other parts: 36 jobs (15 table, 10 spectra, 7
  pcg, 4 discs), ~210 nodes.  All of it at once would be 61 submitted, one over the limit, so the staged
  order (pilot first, the rest when its short jobs are gone) is also what the queue allows.
- **The launch failures of 2026-10-04 were two bad nodes, not the number of jobs starting together.**
  `sacct -X` for that hour: the nine sweep jobs started between 12:15:40 and 12:18:51 on other nodes and all
  launched.  B2 (12 nodes, 12:15:40) held c485-041 AND c486-081 and died after 3 min 51 s; B3-albmap50
  started 31 s later on a node set that again held c485-041 (its output names that node 28 times) and died;
  B3-albmap150 started a minute after that with c486-081 as its head node (the node whose `ldd` found no
  libraries) and died.  A job that dies at once frees its nodes at once, and the next job in line gets them.
  Neither node was listed as down by `sinfo -R` a day later.  `common/submit.sh` now takes `LGA_EXCLUDE`.
  This CORRECTS the reading of 2026-10-04 in section 0b ("launch failures correlate with simultaneous
  starts").  The failures of 2026-10-01 (three of eleven jobs, no output files at all; the reason for the
  self-opened logs) are a different symptom and were not re-examined; the same `sacct -X` for that day would
  show whether they shared nodes.
- **PRIVACY (Nick): no private information about the TACC account in any document or commit message; this
  repository becomes public with the paper.**  General facts about the machines and their limits are fine.
  DETAILS ABOUT THE ALLOCATION ARE NOT TO BE WRITTEN.  The account details in the run records were removed
  before publication (2026-12), and the public repository starts from a fresh commit.

**Nick's answers to the review's three questions (2026-10-05, last), and done:**
1. **R9 on 3 / 16 / 24 nodes** (albmap_150 / 50 / 40), ranks proportional to mesh size at albmap_75's load on 8
   nodes, so T5 keeps its weak-scaling reading.  `R9_mesh/run.sh`, `I7_impulse/run.sh` and `B3_coords/run.sh`
   set; B3 moves an older dump at another node count aside (`<mesh>_n<NN>`) and resubmits: Nick runs
   `bash results_h1exp/B3_coords/run.sh` (three setup jobs of minutes).  The laptop's old copies are already
   `albmap150_n02`, `albmap50_n08`, `albmap40_n12`.
2. **R8 (PCG curves) on the GN Hessian only**, the physical right-hand side included (`waveD.sh` part `pcg`: 7
   jobs; `HESSIANS_PCG="gn full"` restores both).  Nick is LEANING to drop the full Hessian from T4 as well
   ("everywhere indefiniteness could bite"), keeping the full-Hessian type-2 spectrum (500 values) and, in
   T1, the CG counts of the real full-Newton solves; he asked whether Claude foresees problems.  Claude: none
   that block it.  Points made: (a) with GN only, T4 has no indefiniteness flag at all and REG's lambda_min >= 1
   is rigorous in every column; (b) nothing is lost at the adopted gamma, since the tight full-Hessian Lanczos
   runs give its extreme eigenvalues at the MAP for a sentence in the text; what goes is the full-Hessian
   kappa at the OTHER gammas, the entries that were at risk anyway; (c) F7 would then show a GN PCG panel
   beside a full-Hessian spectrum, different operators, so add the GN REG spectrum (`PAIR=gn_reg`, tight, cap
   800: one job, ~100 node-h; the GN LGPSF spectra are already run) to give the GN row its spectrum; (d) the
   text must say how negative curvature is handled in the full-Newton phase and T1 should carry the count
   of CG solves stopped by it (6 in the anchor run), since that is now the paper's only account of it.
   `table.sh` takes `HESSIANS` (default still "gn full" until Nick decides).
3. **Many jobs at once:** Nick recalls problems from submitting many jobs and failures when many started
   together (cause never confirmed; on 2026-10-04 three of thirteen jobs died at launch on /work2 I/O
   errors).  Commands given to Nick to read the queue's limits (`qlimits`, `sacctmgr show qos / assoc`,
   `scontrol show partition skx`) and to line up start times against failures (`sacct -X`).  Until the limits
   are known, step 3 goes in batches (the parts can be submitted one at a time).

**Independent review (2026-10-05, late; an agent with no context, read-only, on Nick's request) and what was
done about it.**  It traced every intended command line through the scripts in a scratch tree with `DRY=1`,
and checked all 78 solver options the scripts use against the ymir source at `paper-det-G`: every one is
registered there, and the repeated options resolve as intended.  It confirmed the convergence test, the
anchor's iterates (18; 0 / 6 / 13 / 20), the exact scaling of the REG spectrum and the memory arithmetic.
FIXED after it (all verified against the code or logs first; scripts `bash -n` and local simulations only):
- `waveD.sh` part `pcg` asked 48 h for 14 jobs (no WALL passed): now 12 h (`PCG_WALL`).
- `R4_area` discs: `--pencil-cache 200` has been inert since tag E (the adaptive sketch ignores it), so a disc
  job would have run the whole adaptive low-rank step from 4,000 columns: more time and memory than r2000 has
  on 2 nodes, for a quantity F3 does not use.  Discs now pass `--glr-adapt 0` (and `LGA_GLR_CHECK=0`, since
  the in-job check insists on the adaptive sketch).  NOT YET RUN: watch the first disc job.
- `R4_area` / `R9_mesh` sweep jobs tested success on the `[PENCIL-SWEEP] k=100` line, which prints BEFORE the
  low-rank step (and matches a SKIPPED rung): a job that died in the low-rank step, the pilot's own question,
  would have passed.  Now `[PENCIL] iter 0: rc=0`.
- `B1_sweep/continue.sh` exited in silence for any run with fewer than 100 iterations (pipefail + an
  unmatched glob).
- `readout_newton.py` never read `mem_node0.txt` (wrong pattern; it would have printed MB as GB); it ignored
  `--forcing-g0`; a run killed at the walltime read as RUNNING for ever (now WALLTIME; the L-curve and the maps
  say so too).  `lcurve.py` crashed on a run with no iterate yet.
- The pilot did not measure what the memory model is built on (PETSc's aggregate peak): wave D jobs now run
  with `-memory_view` and the head-node sampler unless `MEMLOG=0` (`lga_popts` in env.sh).
- Mode variables are pinned in `table.sh` and `waveD.sh` (an exported K / MODE / INC_RTOL no longer leaks in);
  R6 job names carry the gamma; `manifest.<time>.md` copies are git-ignored.
- Documents: the "fit takes 7,000-13,300 s at 80-100 probes" figures are LADDER TOTALS (the ladder refits at
  every rung), so "a 100-probe build is 3-4 h" was too high: a fixed-count build fits once; the pilot's are
  the first FIXED-count 100-probe builds, not the first at tag G (the 1e-4 run reached 100 three times, on 8
  nodes at the ceiling, without a memory failure); wave D's node-hours sum to ~2,200-2,800; the final probe
  count at 1e-3 is 55 (60 at most); the impulse points are in the mesh's own frame.
OPEN, for Nick:
1. **T5's weak scaling is broken by the memory-driven node counts** (rows per rank 1,781 / 1,066 / 1,453 /
   1,550 on 2 / 8 / 12 / 16 nodes).  Ranks proportional to size would be 3 / 8 / 16 / 24 nodes.  Then B3's
   coordinate dumps at the same rank counts (the order was checked across rank counts on albmap_75 only).
2. **R8's physical right-hand side on the full Hessian** (iterate 18) may give a truncated curve: the anchor
   run's CG stopped on negative curvature at iterations 21-26 and the PCG driver is plain CG.
3. **57 jobs in one command** for step 3: a per-user job limit would stop sbatch part way (rerun fills in).
Not checked by anyone: anything on Stampede3 itself; `restrict_beta.py`; the spectral figure generator.

**DECIDED (Nick, 2026-10-05, last message of the day) and implemented:** (1) the sweep's 1e-2 run is the
anchor for ALL of the runs listed in the proposal below, not only the table (`common/map.env`: gamma 1e-2,
run `B1_sweep/g1e-2`, first full-Newton iteration 18, F5 milestones 0 6 13 20); (2) pilot first; (3) the
iterate figure F5 shows the anchor run; (4) the disc inputs are tracked in git as a one-off exception
("not a blanket permission for files of this size; ask again for future files like this": the mesh-study
inputs, about 17 MB, were named in the same question, but CONFIRM before committing them).
`waveD.sh` now takes PARTS (dump, sweep, discs, table, spectra, pcg, impulse, mesh; scaling only on request)
and checks only the wanted parts' prerequisites; a directory with a submitted job is skipped.  `MEMLOG=1`
samples the head node's memory in one-shot and spectral jobs (`mem_node0.txt`).  Commands for Nick:

    cd $WORK/lgpsf-antarctica && git pull
    DRY=1 bash results_h1exp/waveC.sh 1e-2 && bash results_h1exp/waveC.sh 1e-2
    DRY=1 PARTS="table sweep dump" GAMMAS=1e-2 MEMLOG=1 bash results_h1exp/waveD.sh
    PARTS="table sweep dump" GAMMAS=1e-2 MEMLOG=1 bash results_h1exp/waveD.sh              # the pilot
    # after the first lg100 log (time and memory of a 100-probe build):
    PARTS="table spectra pcg discs" bash results_h1exp/waveD.sh

Read-out of the pilot: `sync.sh R6_spectra`, `sync.sh R4_area`, `sync.sh I3_dump`; the lg100 jobs' `[PENCIL]`
line (probe / fit seconds), `mem_node0.txt`, and whether 8 nodes and the 12 h / 3 h walltimes hold.  Then
choose the impulse points from the I3 dump (`I7_impulse/points.txt`; `results_h1exp/**/*.txt` is git-ignored,
it will need its own exception) and, when B3 is synced `--big`, interpolate the anchor MAP to the R9 meshes.

**Nick, 2026-10-05 night: the T4 table uses the SWEEP's 1e-2 solution (`B1_sweep/g1e-2`); strong scaling
stays on hold.  His question: what else can move from wave D into wave C?  Claude's proposal [ADOPTED and
implemented later that day: the block above]:**
- If the sweep's 1e-2 run is the anchor for everything that needs "the MAP" (not only the table), wave D's
  solution-dependent runs no longer wait for the repeats.  READY NOW: the table (40 jobs; 20 since the GN-only
  decision); F7's spectra
  (8 LGPSF + 1 REG Lanczos runs, cap 800); the PCG curves (10 pairs, + 4 with the physical right-hand side,
  the gradient at the anchor run's first full-Hessian iterate = iteration 18, bank `beta.petsc.it18`); the
  albmap_75 build sweep (R4c) and the four disc rungs; the field dump at the MAP (I3).
- AFTER A SMALL STEP: the impulses on albmap_75 (points chosen from the I3 dump); the mesh study R9 and the
  impulses on its meshes (B3's coordinate jobs for 150 / 50 must be finished and synced `--big`, then the
  MAP is interpolated on the laptop and shipped).
- STAYS BEHIND: what is defined on the repeats (T1 / F1 / T2; F5 if it is to show the median repeat); R10.
- Prepared on the laptop, not committed (`results_h1exp/**/*.petsc` is git-ignored): the sweep's 1e-2 MAP
  restricted to the four discs, `results_h1exp/R4_area/inputs/beta_r{300,500,1000,2000}.petsc`
  (`tools/restrict_beta.py`, 0-4 target nodes outside the source hull).  Shipping them needs a git-ignore
  exception (2.7 MB; the old configuration tracked its own) or a push script.
- CHECKED: the node order of a 384-rank tag G run equals that of the 192-rank coordinate dump
  (`results/R4_area/inputs/coords/albmap75_n192_*`): every node has the same polar angle to 6e-15 rad (DIAG1's
  fit dump, 409,545 rows, against the dump).  The radii differ by up to 2.8% because the two files are in
  the two coordinate frames of PLAN.md ("TWO COORDINATE FRAMES"), as expected.  PLAN.md's "NOT yet verified
  at 192 -> 384 on the continent" is hereby done for the laptop-side transfers.
- At stake if the repeats were to show distinct solutions: roughly 1,700-1,900 node-h of moved runs on one
  of them.  The three completed solves agree (below), so Claude judges the risk low.
- Claude's advice: pilot first (the table's 1e-2 column and R4c: the first 100-probe builds at tag G), the
  rest once the first lg100 log is in.

**DECIDED (Nick, 2026-10-05 night), and done in the scripts (not yet run on TACC):**
node counts as the audit's verdicts (`R6_spectra/run.sh` picks 8 nodes for an LGPSF pair at gamma <= 1e-2;
`R4_area` albmap75 on 8; `R9_mesh` on 2 / 12 / 16 [3 / 16 / 24 since later that night]); strong scaling ON HOLD (`waveD.sh` submits R10 only with
`PARTS=scaling`); the REG baseline is ONE 48 h run (`R3_reg_baseline/run.sh` SEGMENTS default 1); the repeats ask
12 h; T4 at one MAP (`R6_spectra/table.sh`; `waveC.sh` is now C1 + C2 only, takes the gamma alone); every
F7 spectrum cut at 500 (`waveD.sh`: SPEC_K 800, REG on 8 nodes, one job).  PLAN.md and WAVES-PLAN.md carry
dated notes; their older text is superseded where it differs.

**Is the sweep's 1e-2 MAP consistent with the earlier 1e-2 solves?  (Nick's question.)**  In this
configuration on albmap_75 there are THREE completed solves at 1e-2, all with probe seed 20260805: A1 (tag
C, 192 ranks, before the adjoint-tolerance fix), the tag F sweep run and the tag G sweep run (384 ranks).
The six-seed repeats were in the isaac2015 configuration (another objective); in this one they are wave C.

| run | Newton | rel. gradient | cost | misfit | gamma J_r |
|---|---|---|---|---|---|
| A1, tag C | 34 | 1.3e-5 (inexact-gradient convergence) | 2004.635 | 1673.114 | 331.522 |
| sweep, tag F | 27 | 9.5e-6 | 2004.620 | 1673.059 | 331.561 |
| sweep, tag G | 30 | 2.5e-6 | 2004.620 | 1673.098 | 331.522 |

Fields (log10 of the coefficient; the field itself has an area-weighted spread of 0.77 decades): G and F
differ by 1e-7 decades at the median node and by less than 1e-5 over 99% of the area; G and A1 by 1e-5 and
2e-3.  The exceptions are isolated: F differs from the other two at 3 nodes near (2222, -944) km (0.54
decades); A1 differs from the other two at 31 nodes near (1827, 1617) km (0.67 decades) and 5 nodes near
(2417, -788) km.  At every one of these spots the tag G field agrees with the third run, so it is the
consensus of the three.  The spots are worth 0.04 in the misfit / regularization split at equal cost (flat
directions or twin local states of a few nodes; not told apart here).  What this does NOT test: other probe
seeds at tag G (wave C's repeats).

**Node-count audit of the planned runs, and Nick's two proposals (2026-10-05, night).  [All adopted later
that day; R10 on hold.]**
Agreed by Nick: 12 h for the six repeats; the REG chain at 1e-2; the job counts.

*Memory model (tag F / G measurements, PETSc's aggregate peak; SKX nodes hold 192 GB):* total ~ 0.81 GB per
rank + (182 GB + 10.4 GB per 1,000 sketch columns) x (N / 409,545), for ONE build that reaches its width by
extension.  Sources: A4 at 1e-2 (384 ranks, sketch 21,971: 721 GB) and at 1e-4 (64,000: 1,158 GB); the old
strong-scaling runs for the per-rank term (96 .. 768 ranks at one sketch: 0.81 GB per rank); check: B2 on
albmap_40 (576 ranks, ONE 50-probe build at the initial guess, sketch 21,671: 1,833 GB measured, 1,650
modelled, so the model is about 10% low on that mesh; an earlier version of this note wrongly put the
gap down to warm-started builds).  NOT in the model: what a 100-probe fit adds, and the spread between nodes (unmeasured).

| planned run | nodes | sketch | GB per node (model) | verdict |
|---|---|---|---|---|
| spectral jobs with an LGPSF build at 1e-2: T4 pairs, F7 spectra (R6a), PCG curves (R8) | 4 | ~23,000 | ~145 | thin, before the 100-probe fit: use 8 (~92) |
| the same at 1e-3 (also at a fixed 1e-2 MAP: the sketch still hits the ceiling) | 4 | 48,000 | ~210 | does not fit: use 8 (~124) |
| the same at 1e0 / 1e-1 | 4 | 4,000-6,000 | ~100 | fine |
| R4c, the build sweep on albmap_75 (10-100 probes, 100 held out) | 4 | ~23,000 | ~145 | thin: use 8 |
| R9 albmap_50 (N ~ 2.0x) | 8 | ~22,000 | ~143 | thin: use 12 (~110) |
| R9 albmap_40 (N = 2.91x) | 12 | ~22,000 | ~142 (153 measured in B2, tag F) | thin: use 16 (~115).  B2's tag G rerun (3564544) is not synced |
| R9 albmap_150 (N ~ 0.41x) | 2 | ~22,000 | ~125 | fine |
| R10 strong scaling at 1 node | 1 | ~22,000 | ~460 | DOES NOT FIT |
| R10 at 2 nodes | 2 | | ~250 | DOES NOT FIT (the old configuration, sketch 8,200: 88, and it ran) |
| R10 at 4 nodes, and its four fixed-count builds | 4 | | ~145 | thin |
| R10 at 8 .. 64 nodes | | | <= 92 | fine |
| the six repeats, the REG chain, the REG spectrum, field dumps, impulses | 8 / 8 / 16 / 4 / 4 | none or as the sweep | | fine |

So R10 cannot start at 1 node as planned: either the series runs 4 (or 8) .. 64, or the scaling test caps
the sketch (not the production preconditioner).  Nick to decide.  Also unmeasured: the time of a 100-probe
build at the 1e-2 MAP (30-35 probes: 1,300-1,600 s at 8 nodes); R4c asks 3 h and R10's builds 2 h at 4 nodes.
WAVES-PLAN's "4 nodes" for the repeats and the REG chain is stale: `newton_job` defaults to 8.

*2b. The REG chain* is TWO chained 48 h segments (96 h), submitted at once (Nick, 2026-09-28; `SEGMENTS=1`
gives a single 48 h run).  Segment 2 is a warm restart; REG has no preconditioner to rebuild, so the restart
costs one cold state solve.

*3a. Nick's proposal: every T4 column at the SAME MAP (1e-2) instead of its own.*  For: no column waits on
an unconverged sweep run; one variable changes (gamma), not two; the REG rows follow exactly from one run
(the regularization is gamma R with R fixed: mu(gamma) - 1 = (gamma0 / gamma)(mu(gamma0) - 1)), so six REG
jobs become a check; the row fit of the data Hessian is the same for every gamma.  Against: (1) for gamma
other than 1e-2 these are not systems anyone solves, and the fixed field is smoother than the small-gamma
MAPs, whose roughness is what costs LGPSF there (final probes 15 -> 60, baseline rows 5% -> 16% from gamma 1
to 1e-3): the table would understate LGPSF's degradation at small gamma unless the text sends the reader to
T3 for that; (2) the full Hessian at the 1e-2 MAP is positive definite for gamma >= 1e-2 but may be
indefinite at 1e-3 (any REG eigenvalue below 0.9 at 1e-2 goes negative), giving a flagged entry; (3) the
1e-3 column's sketch still hits the 48,000 ceiling.  Claude: reasonable if the paper says what the table
isolates; optionally add the own-MAP 1e-3 column later as a measured check of (1).

*3b. Nick's proposal: every spectrum (REG and LGPSF) truncated at 500 eigenvalues.*  For: one rule for all
curves; REG costs ~700 applies (about 10 h at 8 nodes, ~85 node-h) instead of 5,000-17,000; the message
holds, since REG's 500th eigenvalue is still of order 100 (about 900 lie above 100) where LGPSF's curves are
near 1.  Against: the figure no longer shows where REG's spectrum ends, so its extent (about 15,000 above 2)
is an estimate from the low-rank step, to be labelled as such; T4's count row at 1.1 goes; K must exceed 500
for the 500th value to be converged (the gaps near index 500 are 0.3%), and for LGPSF the 500 largest
deviations come from both ends of the spectrum, so K ~ 700-1,000 per pair rather than 400-600.  Claude: adopt.

**DECISIONS (Nick, 2026-10-05 late) and what is proposed for wave C.  [The proposal was overtaken the same
night: T4 went to one MAP, so no column waits for 1e-3; see the blocks above.]**
- **Adopted gamma = 1e-2.**  T4's columns: **1e0, 1e-1, 1e-2, 1e-3** (four, not the five of PLAN.md).
- Each T4 column is at ITS OWN gamma's MAP (PLAN.md F7 + T4: "the H1EXP sweep's MAPs"; `waveC.sh` passes
  `B1_sweep/g<gamma>/beta/beta.petsc`).  So the 1e-3 column waits for the converged 1e-3 rerun; its capped
  iterate is not a MAP (relative gradient 1e-2, full Hessian still indefinite there).
- Nick on the discrepancy result: the large residual is probably model error, and it supports the point
  that Gauss-Newton alone is not enough (the term the Gauss-Newton Hessian drops scales with the residual,
  whatever its origin).
- PROPOSED split of wave C (Claude; NOT yet confirmed, scripts not yet changed):
  - NOW: C1, the six repeats at 1e-2 (the sweep's 1e-2 run took 5.8 h: ask for 12 h, not 36); C2, the REG
    chain at 1e-2; C3 at 1e0 and 1e-1 (20 jobs) on the sweep MAPs; and, if Nick agrees, the 1e-2 column
    now on the sweep's own 1e-2 MAP (10 jobs) instead of in wave D on the median repeat.
  - AFTER the 1e-3 rerun converges: C3 at 1e-3 (10 jobs).  If it does not converge: fall back on 3.16e-3?
  - Node counts: the spectral jobs default to 4 nodes, sized when the sketch was 8000.  At 1e-2 the sketch
    reaches 23,438 and at 1e-3 the 48,000 ceiling; the sweep ran these at 8 nodes (3.3 and 4.4 GB per rank).
    The LGPSF pairs at gamma <= 1e-2 should run at 8 nodes (NODES=8); REG pairs and gamma >= 1e-1 at 4.
  - Cost of the lg100 pair at 1e-3: a 100-probe build there is 3-4 h at 8 nodes (the row fit).  [WRONG, see
    the review block at the top: 3-4 h is a LADDER's total; a fixed-count build fits once and costs less.]
- **R7 (the REG spectrum) needs a redesign** (SPECTRAL-PLAN section 10 already said so).  Planned: all of a
  ~6,000-eigenvalue object, K ~ 8,000.  At 1e-2 the low-rank step keeps 15,017 eigenvalues above its cut
  (mu > 2); from the kept ranks across the sweep, about 900 lie above 100, 4,100 above 10 and 38,000-57,000
  above 0.1 (T4's count threshold).  One apply is 54 s at 384 ranks.  All 15,000: K ~ 17,000, about 255 h
  (six chained 48 h segments, ~2,000 node-h); the 0.1 threshold is out of reach.  Options put to Nick:
  (A) a truncated spectrum, K ~ 5,000 (75 h, ~600 node-h, the original budget; resolves the top ~4,000,
  down to |mu - 1| ~ 10), extendable; (B) all 15,000; (C) A plus the low-rank step's own eigenvalues drawn
  as an estimated continuation, checked on the overlap (needs a way to save them: none exists at tag G);
  (D) the complete spectrum at 1e-1 instead (rank ~4,100).  Claude recommends A.

**Can the reruns move the corner?  (Nick's question, 2026-10-05 evening; `figures/locked/reg_sweep/corner_checks.py`.)**
1e-3 and 3.16e-4 were resubmitted (cap 120); 1e-4 is on hold.  Claude's answer: adopting 1e-2 now is safe as
far as the pending runs go.  NICK HAS NOT YET CONFIRMED THE ADOPTION in so many words.
- The bend at 1e-2 is decided by converged points on both sides (3.16e-2 and 3.16e-3).  Its near-tie with
  3.16e-2 (turning 20.3 against 19.5 per unit arc length) does not involve the pending runs at all.
- The pending runs enter through the 1e-3 point only.  For the turning at 3.16e-3 to reach that of 1e-2,
  the 1e-3 misfit would have to end 1.2-1.3% ABOVE its last iterate; it is moving the other way (-0.27% over
  its last 20 iterations).  For a sharper second bend at 1e-3 it would have to end at least 1.2% lower
  (2.6% typically).
- Calibration: when the six converged runs first reached the gradient level 1e-3 stopped at (1.1e-2), they
  were within 0.09% of their final misfit and 0.34% of their final J_r (the largest at 3.16e-3, which went
  through the same negative-curvature phase).  At the level 3.16e-4 stopped at (0.16): misfit 0.8-2.9% above
  final, J_r 0.2-4.8% below.
- Monte Carlo over where the two points may end, keeping only draws consistent with each point being a
  minimizer for its own gamma: the turning-angle corner stays at 1e-2 in 100% of the calibrated draws and
  94% of draws three times wider.  The SPLINE rule is less stable: it jumps to the 1e-3 knot in 4% and 18%
  of the draws.  So the corner rule the paper states should not be the interpolating spline alone (the
  corner-method sign-off is still open): the turning angle, or the region plus the fields.
- Discrepancy principle (the cross-check WAVES-PLAN lists): uninformative here.  Under the solver's weight
  1 / (|d|^2 + (1 km/a)^2), an error of 10% of the observed speed gives a misfit per unit area of 6.4e-6
  (1.3e-5 if each component carries it); the sweep is at 3.9e-4 (gamma 1) to 1.2e-4 (3.16e-4), i.e. an RMS
  velocity error of 28 to 15 m/a against an observed area-RMS speed of 40 m/a.  The misfit floor is 10-20x
  that noise level at every gamma, so the principle selects nothing.  (Observed speeds from the isaac2015
  field dump of the same mosaic.)
- Wave C at 1e-2: C1 (six repeats) and C2 (the REG chain) need only the gamma.  C3 needs Nick's choice of the
  four other T4 gammas and their CONVERGED sweep MAPs: 1e0 .. 3.16e-3 qualify now; a column at 1e-3 or below
  waits for the reruns.  `waveC.sh` is all-or-nothing and took 1e-2's MAP from the old A1 run (fixed).  The
  wave C scripts predate tag G: `DRY=1 bash results_h1exp/waveC.sh 1e-2 "<four gammas>"` first.
- B3 / B2 (resubmitted 2026-10-04 as 3564541 / 2 / 4) are not synced here yet; wave D needs them, wave C does not.

**DECISION (Nick, 2026-10-05 evening): the unconverged small gammas are RERUN FROM SCRATCH, cap 120, 48 h.**
Not continued: the paper presents timings from this sweep, and a continuation is two segments with a
restart in the middle (below).  On TACC, after `git pull` in the clone:

    GAMMAS="1e-3 3.16e-4" bash results_h1exp/B1_sweep/retire_cap60.sh     # g<gamma> -> g<gamma>_cap60
    GAMMAS="1e-3 3.16e-4" MAXITER=120 bash results_h1exp/B1_sweep/run.sh  # same flags, --optim-maxiter 120 last

- Every other flag is the flag block's (the later `--optim-maxiter` wins: DIAG1 ran with `60` then `1` and
  did one iteration).  The six converged runs carry cap 60, which never bound them.
- Laptop: the two capped runs are already `g1e-3_cap60` / `g3.16e-4_cap60`; the Makefile draws a gamma's
  `_cap60` run until its rerun has a log here (`$(call b1,...)`).
- Expected wall from the first runs: 1e-3 took 19.9 h for 60 iterations and 0.34 h per iteration at the end,
  so 120 fit in about 40 h; 3.16e-4 took 19.6 h and 0.49 h per iteration at the end, so about 48 h for 120:
  the walltime may end it first.  A rerun does not retrace the first run (384 ranks are not bitwise
  reproducible), so these are estimates.
- **1e-4 is walltime-bound, not cap-bound**: 24 iterations in 22.2 h, builds of 3.2-3.6 h every second
  iteration (85% of its wall), relative gradient 2.1 at iteration 24.  Its first job (3561133) ends at the
  48 h limit about noon on 2026-10-06, near iteration 45-50.  A from-scratch rerun with cap 120 and 48 h
  stops at about the same place.  Set up all the same (after the job ends, or `scancel 3561133`):
  `GAMMAS=1e-4 bash .../retire_cap60.sh; GAMMAS=1e-4 MAXITER=120 bash .../run.sh`.  Claude's advice: do not
  resubmit it; report 1e-4 as not converged within 48 h.  Nick decides.
- `continue.sh` (below) stays for a rerun that ends at the walltime.
- F8's 1e-2 bar and Newton split now come from the sweep's own 1e-2 run (Makefile defaults changed).

**Probe cap and level cap in B1 (Nick's questions, 2026-10-05).**  Nick's reading of the maps: 1e-2 looks best,
3.16e-3 defensible; larger gammas over-regularized; the roughness at 3.16e-4 / 1e-4 may be under-convergence.

| gamma | final probe count of each build, in order |
|---|---|
| 1 | 15 15 15 15 |
| 3.16e-1 | 15 15 20 15 20 |
| 1e-1 | 15 20 20 20 20 |
| 3.16e-2 | 15 15 25 20 25 25 |
| 1e-2 | 15 25 30 30 35 30 |
| 3.16e-3 | 15 20 40 x9 |
| 1e-3 | 15 40 50 60 55 55 55 55 |
| 3.16e-4 | 15 45 45 55 80 95 85 |
| 1e-4 (to iteration 24) | 15 50 45 40 40 55 70 **100** 90 **100** **100** |

- **Only 1e-4 reached the 100-probe cap**: three of its last four builds (iterations 16, 20, 22), two of them
  still above the 0.25 target (qcE 0.315 and 0.291; 0.243 at iteration 20).  3.16e-4 came within one rung (95).
- **The level cap of 10 is never reached and cannot be.**  A level with n modes is tried only when the rung
  has k >= 2 (n + 4) probes (lgpsf's counting rule, `probe_fit.hpp`): 10, 14, 20, 28, 38, 50, 64, 80, 98, 118,
  140 probes for levels 0 .. 10.  Under the 100-probe cap the top level is 8 (45 modes); level 10 needs 140.
  The top level a run's last build could use: 1 (gamma 1), 2 (3.16e-1 .. 3.16e-2), 3 (1e-2), 4 (3.16e-3),
  5 (1e-3), 7 (3.16e-4), 8 (1e-4).
- **What limits a row is the counting rule, i.e. the probe count.**  The production logs do not record levels;
  the DIAG1 fit dumps do, at 10-25 probes (`results_h1exp/DIAG1_rung1_blowup/levels.py`).  At gamma 1e-2,
  iteration 11: 69% of the searched rows end on the top level allowed at 15 probes, 41.5% at 20 and 43% at 25
  (top level 2 at both); 1e-1 the same within a few points.  Where: along the margins and the fast-flowing
  outlets (44% of the rows in the densest quartile of 60 km cells against 15% in the sparsest), few in the
  interior.  Nothing on record says what the rows choose at 50-100 probes: that needs a dump from a
  small-gamma build.
- [CORRECTED after review: the fit times in the next bullet are LADDER TOTALS, summed over the rungs.]
- **At high probe counts the row fit, not the low-rank step, is the cost of a build.**  Fit wall per build:
  13 s at 15 probes; 380-440 s at 40-45; 2500-3800 s at 55-60 (1e-3); 7000 s at 80, 9800 s at 85, 13300 s at
  95 (3.16e-4); 8700-10100 s at 100 (1e-4, whose builds take 3.2-3.6 h).  The low-rank step at the 48000
  ceiling is 1600-1900 s.  At 3.16e-4 the fits are 46% of the run's wall.  (This corrects the 2026-10-04
  reading that the small-gamma builds are mostly the low-rank step: true of their early builds only.)
- **The baseline share grows with it**: 5-7% of rows for gamma >= 1e-2, 16% at 1e-3, 20-23% at 3.16e-4, 25%
  at 1e-4.


**Sweep status 2026-10-05 (B1 synced; preliminary).**  `results_h1exp/B1_sweep/readout_B_prelim.md`;
figure `figures/archive/isaac2015/fig_reg_sweep/lcurve_h1exp_prelim.pdf` (`make CONFIG=h1exp lcurve_h1exp`).

| gamma | status | Newton | CG | rel. gradient | misfit J_d (km^2) | J_r | wall h |
|---|---|---|---|---|---|---|---|
| 1 | converged | 34 | 164 | 1.7e-7 | 4752.83 | 2.303e15 | 2.7 |
| 3.16e-1 | converged | 23 | 110 | 1.2e-6 | 3283.59 | 4.947e15 | 2.2 |
| 1e-1 | converged | 17 | 100 | 4.4e-6 | 2421.06 | 9.831e15 | 2.3 |
| 3.16e-2 | converged | 23 | 127 | 2.5e-7 | 1936.71 | 1.854e16 | 3.2 |
| 1e-2 | converged | 30 | 229 | 2.5e-6 | 1673.10 | 3.343e16 | 5.8 |
| 3.16e-3 | converged | 50 | 505 | 7.2e-8 | 1536.41 | 5.787e16 | 16.9 |
| 1e-3 | ITERATION CAP (60) | 60 | 569 | 1.1e-2 | 1460.90 | 1.006e17 | 19.9 |
| 3.16e-4 | ITERATION CAP (60) | 60 | 265 | 1.6e-1 | 1433.68 | 1.716e17 | 19.6 |
| 1e-4 | running (iteration 24) | 24 | 143 | 2.1 | 2199.73 | 4.44e17 | 22+ |

(CG as T1 / T3 count it: every solve, those redone after a breakdown included.)

- **The curve has no sharp corner.**  The log-log slope d log J_d / d log J_r flattens steadily: -0.48, -0.44,
  -0.35, -0.25, -0.16, -0.09 (-0.04 to the unconverged 3.16e-4).  The turning per unit arc length peaks at
  3.16e-2 and 1e-2 (19.5 and 20.3 deg; 14.7 at 1e-1, 15.0 at 3.16e-3), so the "corner" is the region
  1e-2 .. 3.16e-2.  The spline's maximum curvature says 1e-2 (leave-one-out: 1e-2 three times, 3.16e-2 once),
  but an interpolating cubic spline puts its curvature maxima at the knots, so that method can only pick a
  grid point.  Same answer as the ninth mesh (~1e-2).
- **How far the capped runs are from their MAP.**  1e-3: the last 20 iterations moved the misfit 1464.85 ->
  1460.90 (0.3%) and J_r by 0.7%; on the L-curve it will not move visibly.  3.16e-4: the misfit still falls
  ~1.7 per iteration (1444.8 at 55, 1433.7 at 60) and the run never reached the switch to the full Hessian
  (rel. gradient never below 0.1): its point is an upper bound on the misfit, no more.
- **Why the small gammas use up Newton iterations** (Nick's reading, confirmed in the logs).  3.16e-4: the CG
  tolerance sat at its cap of 0.5 for essentially all 60 iterations (the forcing term follows the gradient,
  which barely falls), so each Newton step is 1-8 CG iterations (median 4) behind a preconditioner capped at
  the 48000 sketch ceiling, and 35 of 60 steps backtracked: the Newton iterations do the linear-solve work.
  1e-3 (and 3.16e-3 before its last five iterations): after the switch to the full Hessian, CG stops on
  negative curvature after 2-10 iterations in 19 of the 20 Newton iterations 40-59; seven of those iterations
  still record 33-60 CG iterations (the solve was redone), the others take the short step.  3.16e-3 came
  through the same phase (13 such stops) at iteration ~45 and then converged fast (7.8e-4 -> 7.2e-8 in five
  iterations).
- **Continuing a capped run** (`results_h1exp/B1_sweep/continue.sh`, written 2026-10-05; NOT yet submitted).
  ymir has no checkpoint of the optimizer; a continuation is a warm restart into a new segment
  `g<gamma>_seg2`.  Carried over: the iterate (`--load-beta`, the last banked `beta.petsc.itNN`), the
  cold start's gradient norm as the reference for the 1e-5 test, the forcing term and the switch
  (`--forcing-g0 4.907802`, the "Forcing gradient norm reference" line; the first printed "Gradient norm"
  is 4.908363, which an earlier note here gave by mistake), the line-search rule (`--iter-offset`), the
  probe-seed sequence (`--pencil-seed` base + iterations done).  NOT carried over: (1) the
  preconditioner, rebuilt at iteration 0 of the segment and, for a run that was past the switch (1e-3),
  built again at iteration 1, because every run starts in the Gauss-Newton stage and the stage machine
  moves to the full Hessian one iteration later with its own build (about 1.5 h per build at 1e-3; one
  build of 3-4 h at 3.16e-4, about what that run paid every ~13 iterations anyway); (2) the first step is
  Gauss-Newton at CG tolerance 0.5 whatever the stage was; (3) the velocity: the first state solve starts
  cold (16 nonlinear iterations of the cap of 30 at the loaded 1e-2 iterate in DIAG1; rougher fields will
  need more, and a solve that hits the cap is accepted as it is).  From iteration 2 on the segment is the
  same algorithm.  The fresh preconditioner may help 1e-3: its last build was at iteration 39 and the 20
  iterations after it ran on that one.  The parser joins segments (`g1e-3/run.log+g1e-3_seg2/run.log`);
  `lcurve.py` / `beta_maps.py` / the read-out still take one directory per gamma (to adapt when the
  segments are back).
- **Tool fixes made on the way.**  (1) Every tool called a finished run "converged": the read-out matched the
  STATE solve's "Nonlinear problem converged" line and the table tools took the table's foot, which a run
  stopped at the iteration cap also prints.  Now `tools/diag_tables.py run_status` applies the solver's own
  test (|g| < optim-rtol |g_0|) and the read-out, T1, T3 and F1 use it.  (2) `manifest.sh` recorded
  `$WORK/lgpsf` (the main clone, tag F) for the lgpsf row while the build compiles against `$WORK/lgpsf-G`:
  the wave B manifests say lgpsf `9be5af7` / paper-det-F for a tag G binary (the gate passed against the tag G
  references; the binary's sha256 is the record).  Fixed for future manifests (`LGPSF_REPO` in env.sh).  (3)
  The manifests mark ymir-uqice `+DIRTY`; the marker did not distinguish a changed tracked file from
  untracked files (a build directory in the worktree).  Now `+DIRTY` / `+untracked`.  TO CHECK on TACC:
  `git -C $WORK/ymir-uqice-G status --porcelain --untracked-files=no` should print nothing.
- **New:** `sync.sh <family> --map` (logs + each run's final bank only); `figures/locked/reg_sweep/lcurve.py`
  and `beta_maps.py` (fields per gamma on one colour scale, continent + Amundsen / Siple / Lambert boxes, and
  the change from each gamma to the next; prints the RMS jump of log10 drag across a mesh edge per field).

### 0b. 2026-10-04 -- wave B status, DIAG1, the runaway-ellipsoid fix, F8

**Wave B status 2026-10-04 (~17:30 local; B1, B3, B2 synced).**  All thirteen jobs started (the
queue was short).  From `sacct` and the synced B1 logs:

| job | run | state | note |
|---|---|---|---|
| 3561125 | B1 1e0 | converged, 2.7 h | 34 Newton / 135 CG, 4 builds; 14 indefinite-matrix CG stops after the switch (known) |
| 3561126 | B1 3.16e-1 | converged, 2.2 h | 23 / 106, 5 builds; misfit 3283.589, same as tag F to the printed digits |
| 3561127 | B1 1e-1 | converged, 2.3 h | 17 / 100, 5 builds |
| 3561128 | B1 3.16e-2 | converged, 3.2 h | 23 / 127, 6 builds |
| 3561129 | B1 1e-2 | FAILED at 1.6 h | SEGV on rank 379 inside MKL `pdsyevd` (pdsyrdb -> pdsbrdb -> DCOPY), first GLR step of the third build (Newton iteration 11), ell0 about 24322.  Cause UNKNOWN |
| 3561130 | B1 3.16e-3 | running | healthy: gradient 4.9 -> 0.46 by iteration 24, stage 3 entered |
| 3561131 | B1 1e-3 | running | slow: gradient 3.0 at iteration 22; sketch at the 48000 ceiling (RANK-CAPPED) |
| 3561132 | B1 3.16e-4 | running | stalling: gradient 5-6 over iterations 13-23; ceiling |
| 3561133 | B1 1e-4 | running | stalled: gradient 13-15 over iterations 3-12 (above the initial 4.9); 6 builds in 12 iterations; ceiling |
| 3561134 | B3 albmap150 | FAILED, 2 min | /work2 unreadable on c486-081: the env check's `ldd` found no libraries |
| 3561135 | B3 albmap50 | FAILED, 4 min | /work2 I/O error on c485-041: `execvp ... ant_map_solve (Input/output error)`, 46 ranks |
| 3561136 | B3 albmap40 | COMPLETED, 7 min | a setup-only job; expected |
| 3561137 | B2 mem40 | FAILED, 4 min | /work2 I/O error on one node (48 ranks; c480-103 was in this job and in 3561135): `libpetsc.so.3.21: cannot read file data: Input/output error` |

What the crash is NOT: memory (3.3 GB per rank there; the runs at ell 48000 reach 4.4 and live), the matrix
size (48000 runs), a GLR code change (lgpsf-hessian is unchanged since tag F).  133 production eigensolves on
record completed; this is the first to fail.

**New with tag G, open: a blown-up first ladder rung.**  Two of 42 tag G builds (1e-1 and 1e-2, both at
Newton iteration 11) report `rung 1: k=10 qcE` of 2.3e8 and 3.9e8; the ladder moves on and rungs 2+ are
normal, so the QC does its job.  None in 160 earlier builds on record.  The probe solves of those builds are
normal (Krylov counts), so some row fit at 10 probes is wild and passes the row guards.  Probes are hashed
by (seed, node, index), the same at every build, so one build from the banked beta of that iteration at
`--strategy 0 --pencil-k 10` with the fit dump would reproduce it and name the rows.  Not run yet.  The 1e-2
crash followed such a build, the 1e-1 one did not crash: no link established.

The three quick failures are Stampede3's: /work2 could not be read on three compute nodes (c486-081,
c485-041, c480-103) at 12:15-12:23.  The line `/work2 is mounted not "FULL" nor "IDLE"!` is NOT the sign: it
is in healthy runs back to tag E.  No such error in the 1e-2 job; its segfault stays unexplained.

**Was Stampede3 at fault? (queue forensics, 2026-10-04 17:48, from sprio / squeue / sinfo -R / scontrol.)**
No outage today: 166 of 309 running skx jobs started before noon, back to 2026-10-02 18:00 (the 48 h limit).
The age term is 7000 points per 14 days (2.88 min per point); apart from one user's five jobs, nothing pending
was older than 5.7 h (submitted 12:05-12:09), against our 23 h wait, so a large block of nodes came free at
about 12:15 (our twelve jobs took 94 nodes in 5.5 min).  Cause not visible from a user account; no reservation
on record explains it.  None of our three /work2 nodes is on `sinfo -R`.  PATTERN: the previous wave also
started all at once (2026-10-01 23:30, eleven jobs within a minute) and lost three at launch to $WORK
(output file not opened); today three of twelve.  Single launches (~60) were clean.  Reading (mine): the
launch failures come with a simultaneous start, not with bad nodes.  The 1e-2 segfault is NOT the node drained for memory errors: c499-102 (`Mem ECC Warning`, 14:12:10) was not
in job 3561129, whose nodes were c481-042, c484-024, c498-[003-004,011], c499-[022-024]; rank 379 ran on
c499-024, which is not on `sinfo -R`.  The segfault stays unexplained; DIAG1 `g1e-2_it11` tests whether it
repeats.  Since `de5f20c` env_check.txt records the node list.
Resubmissions: B1 1e-2 = 3564533 (17:37:36); B3 / B2 = 3564541, 3564542, 3564544 (17:42:28).

**The small-gamma runs: where the time goes, and unconverged state solves (snapshot of 17:25, 2026-10-04).**
Nick's question: is the slow progress at 1e-4 the nonlinear Stokes solves (rough beta) rather than the rank
ceiling?  From the nine logs:
- Wall split at 1e-4 (12 Newton its, 4.5 h): builds 68% (5 builds, 2200-2800 s each, ~1600 s of each the GLR
  at the 48000 ceiling), Hessian solves 23% (52.8 s per CG iteration, the same as at gamma 1: 50.7), line
  search + gradient 9% (116 s per Newton it against 50 at gamma 1).  So the state solves are NOT where the
  time goes; a stagnating state solve does one Krylov iteration per nonlinear step and is cheap.
- The nonlinear state solves DO get much harder as gamma falls: median nonlinear its 5 (1e0), 14 (1e-2),
  30 = the cap (1e-4); solves at the cap 0 / 0 / 1 / 0 / 0 / 1 / 4 / 5 / 12 along the grid 1e0 .. 1e-4.
- CONCERN: the line search ACCEPTS iterates whose state solve stopped at the cap (relative residual 1e-4 to
  1e-2, want 1e-10) and the gradient is then computed there: 1 (3.16e-3), 4 (1e-3), 2 (3.16e-4), 3 (1e-4)
  accepted iterates so far; none in the four converged runs.  `readout_newton.py` now reports it (column
  "state cap (accepted)" + an anomaly line; it flags a run whose LAST iterate is such a state).  Check every
  small-gamma run's final iterate at read-out B.
- CG: the fresh-pencil rate at 1e-4 is 5-15 its/decade (1.5-2 at 1e-2), so the truncation weakens the
  preconditioner but the counts stay small (70 CG in 12 its); the pencil is stale one or two steps after
  each build (steps of 15-45% in beta), and each rebuild costs ~40 min.  1e-4's cost falls every iteration
  (12049 -> 4432); "stalled" (above) was the gradient norm only.
- The table's last column is the gradient norm, not relative (the read-out's header said rel_g; fixed).

**F8 prototyped (2026-10-04, Nick's idea; PLAN.md "F8"):** cost of one build against gamma (stacked by
component) and the low-rank step's components against the sketch width, from the B1 logs alone;
`make CONFIG=h1exp build_cost_h1exp`; preview `figures/archive/isaac2015/fig_build_cost/build_cost_prototype.pdf`.  Findings:
at ell 48000 the orthogonalization is 53% of the low-rank step (870 of 1,650 s; eigensolve 9%, prior solves
8%); the matvec time follows the nonzeros on the FULLEST rank, not the total.  Design open (PLAN lists four
questions).  Also fixed: the Makefile's `B1` variable carried trailing blanks, so `reg_sweep_h1exp` built
broken paths; it would have failed at read-out B.

RESUBMITTED by Nick, 2026-10-04 17:37-17:42 (ids above): B1 1e-2 (the failed folder is
`g1e-2_segv`, on TACC and here), B3 albmap150 / albmap50 and B2 (failed folders `*_iofail` on TACC).

**DIAG1 (`results_h1exp/DIAG1_rung1_blowup/`), first submission read out 2026-10-04 evening.**
- MY ERROR in the first design: the probes are NOT the same at every build.  ymir seeds each build with
  `--pencil-seed` + the Newton iteration (fopts.seed, and the GLR sketch's gopts.seed), so the in-run builds
  at iteration 11 used 20260816.  BOTH blown-up rungs (1e-1 and 1e-2) are builds at iteration 11, the only
  two of the wave: one probe set, two different iterates.  The blow-up belongs to that probe set at k = 10.
- `g1e-2_it11` (3564556, base seed 20260805, so other probes at the same iterate): rungs 0.454 / 0.325 /
  0.268 / 0.246, no blow-up; pdsyevd at ell 24322 completed (kept 16812).  So the width 24322 on this grid is
  not itself the problem.  `g1e-1_it11` (3564557) failed at launch (`module load failed 5 times`, impi/21.9
  not loadable on that node); never ran.
- THE MECHANISM, from the dump (and present in the tag A and September dumps too, so NOT new in tag G): in
  1.5-2% of the rows at k = 10 (7,794 of 409,497; 1,927 at k = 25) the fitted Gaussian has collapsed onto
  the row's own node (sigma_min -> 0, one mode, status "searched") and its kernel diagonal cancels the
  spike: entries up to 5e15 with a net of order 1.  The net diagonal is rounding noise (ulp of the
  cancelling terms).  In this build those rows carry 15.8% of the k = 10 QC numerator (qcE 0.454, 0.423
  without them) and 0.2% at k = 25.  A blown-up rung is the tail of this: one row whose rounding residue is
  huge.  Likely seat: VarPro projects the extra block (the spike) out of the mode columns; a collapsed
  Gaussian lies in the spike's span, so its reduced column is noise, and equilibration hides that.  Remedies
  to DISCUSS (not for tag G): a floor on the fitted sigma_min against the local mesh spacing, or detecting
  the absorbed mode (reduced column norm against the original) and dropping it.
- RERUN with the in-run seed (`g1e-2_it11_s16` 3564671, `g1e-1_it11_s16` 3564672; `--pencil-seed 20260816`),
  read out 2026-10-04 night.  **CLOSED:**
  - The blown-up rung REPRODUCES in both: rung 1 qcE 3.889e8 (in-run 3.888e8) and 2.320e8 (2.319e8); the later
    rungs, the kept rank and |lambda|max match the in-run builds too.  It is a deterministic property of that
    probe set at k = 10.
  - ONE ROW carries all of it, the SAME row in both runs: gid 107230 at (-1138.2, -410.5) km; a-priori
    ellipsoid isotropic (the fallback), status "searched", one mode, fitted covariance NON-FINITE (exploded),
    LG coefficient 4-8e6, spike 4.6-8.6e11 cancelling the kernel diagonal; the row's own error ratio is 1e15.
    Without it rung 1 reads 0.386 / 0.356.  At k = 15 that row ships the baseline and is ordinary.
  - The family it is the tail of: at k = 10 about 1,000-1,650 rows (0.3-0.4%) ship a "searched" fit with an
    exploded covariance (non-finite, or sigma > 1e6 km) and ~800 more a collapsed one; ~110-120 at the final
    rung; LG coefficients up to 1e155 times the typical.  Same rates in the tag A and September dumps: OLD,
    not tag G.  53-77% of them start from an isotropic a-priori ellipsoid (15-21% of all rows do).
  - **The eigensolve did NOT crash again:** same iterate, same probes, same sketch seed, ell 24322, completed
    (kept 16806).  So the segfault of 3561129 is not a property of that input: a TRANSIENT, cause unknown,
    one event in ~136 production eigensolves.  The resubmitted run (3564533) is the remedy.
  - **DECIDED (Nick, 2026-10-04): the fit stays as it is for this paper** (a change would alter the probe
    counts, the fit and everything downstream, so every run would have to be redone).  The problem is
    recorded in lgpsf: `dev/degenerate-frames-note.md` (lgpsf `1f0e5e2`, notes only, the tag G code is
    untouched), with the mechanism, the counts and four candidate fixes.
  - WHY THE BASELINE DID NOT SHIP at that row: the guard compares cross-validation scores with the linear
    coefficients refit per fold, and there the degenerate model is just "a diagonal entry", which beat the
    a-priori Gaussian + spike at 10 probes for a node whose window holds few nodes (neighbours 24-39 km away,
    a-priori sigma 10.4 km).  The guard never looks at what ships: the search's cancelling pair (c -8.2e6,
    spike entry +8.6e11 against a kernel diagonal of -8.6e11) and a frame L with an entry of 6e306, so
    L L^T = inf; the assembly's support query then returns nothing for the smooth part, the spike is added
    alone, and the diagonal reads 8.6e11.  Ellipsoid statistics for the M figures must leave such rows out.

**THE FIX EXISTS, OFF BY DEFAULT (night of 2026-10-04; Nick's decisions).**  Found on reading the code: lgpsf
ALREADY excludes candidates whose major axis exceeds the window radius; the hole was `select`'s fallback to
the whole pool when NO candidate is admissible.  Decided: clamp at that fallback and re-solve (not baseline);
ceiling 1.0 window radius; a lower admissibility bound of 0.1 local spacings; both options OFF until an A/B.
- Code, all pushed: lgpsf `292fac9` (`ProbeFitConfig::frame_ceiling` / `frame_floor`, `clamp_frame_axes`,
  `StopReason::Clamped`; 232 tests pass, 8 new), lgpsf-hessian `0ac9d67` (opts + `rows_clamped`), ymir h1exp
  `9daa76f1` + `3eaf64d6` (`--pencil-frame-ceiling`, `--pencil-frame-floor`, a `[PENCIL-CLAMP]` line,
  REPRODUCING).  THE PAPER STAYS ON TAG G: the TACC worktrees are pinned to the tag, and off = tag G anyway.
- NOT verified: lgpsf's Python bindings (edited, not built), lgpsf-hessian's own test suite (not run).
- Laptop binary: rebuilt from these heads (a copy of the tag G one: session scratchpad only).  The build
  went wrong twice on the way (a bare `make` rebuilt and then lost libsc; a first rebuild lacked
  -DLGH_HAVE_CHOLMOD); the correct line and the traps are in the maintainer's notes (not public).
- Off reproduces tag G (ninth mesh, gamma 1e-2): qcE to four digits at every rung, kept 633, CG, misfit;
  the fit / baseline counts move by 2-6 rows of 6,276 between ANY two runs, the old binary's own two included.
- How much these rows matter (DIAG1 dumps, unclamped): at the final rung the rows a clamp would touch are
  1.5-2.6% of the rows, 0.04-0.12% of the operator's response energy and 0.17-0.25% of the error; at 10
  probes 7.8% / 4.9% / 18.7% (the collapsed ones are fitted worse than a zero row).
- A/B, sweeps at fixed probe counts (ninth mesh, gamma 1e-2 MAP, 50 held out; maintainer's notes, not public;
  variants G_off / G_c1 / G_c1f01 / G_c2f01 / G_f01):

  | probes | off | ceiling 1 | ceiling 1 + floor 0.1 | ceiling 2 + floor 0.1 | floor only |
  |---|---|---|---|---|---|
  | 10 | 0.35702 / 0.35704 | 0.35542 | 0.35412 | 0.35528 | 0.35576 |
  | 25 | 0.198690 | 0.198680 | 0.198669 | 0.198674 | 0.198680 |
  | 50 | 0.106459 | same | same | same | same |
  | 100 | 0.063918 | same | same | same | same |

  Rows that ended in the clamped fallback (ceiling 1 + floor): 601 / 118 / 122 / 124 of 6,276 at 10 / 25 /
  50 / 100 probes (552 / 111 / 88 / 54 shipped).  Fit time unchanged (178-182 s).  So: neutral at the rungs
  that decide, slightly better at 10 probes; ceiling 1 is no worse than 2.  A robustness guard, as Nick put
  it.
- Confirmation set (done): production builds, off against ceiling 1 + floor 0.1, at the 1e-2 / 1e-3 / 1e-4
  MAPs: the same ladder (final 20 / 20 / 35 probes), kept 633 / 1627 / 2726 vs 633 / 1627 / 2729, CG 1 / 4 / 2
  in both; only the first rung moves (0.3275 -> 0.3246; 0.4073 -> 0.3960).  Sweeps at 1e-4: 0.4491 -> 0.4376
  at 10 probes, unchanged to four digits at 25 / 50 / 100; clamped rows 1159 / 282 / 237 / 246.  Full table:
  maintainer's notes, not public; the lgpsf note has it in prose
  (`154283d`).
- DECIDED (Nick, late 2026-10-04) and DONE: **ON by default in lgpsf** (`frame_ceiling` 1.0, `frame_floor`
  0.1; lgpsf `f70435c`), **OFF for ymir for now** (ymir and lgpsf-hessian pass 0 / 0 unless
  `--pencil-frame-ceiling 1 --pencil-frame-floor 0.1` are given; flip for later work, after the campaign).
  - `assemble_sparse` now keeps a row's smooth part and spike together (same commit): a non-finite covariance
    takes the whole window as support, the spike's column is always in the smooth support, a row with a
    non-finite kernel or spike ships nothing.  So the 8.6e11 diagonal cannot recur even with the options off.
    lgpsf: 235 test cases pass.
  - Python bindings built and tested (`bf972db`): the options, the `Clamped` stop reasons, `clamp_frame_axes`;
    74 pytest cases pass.
  - lgpsf-hessian's suite against the new lgpsf: 18 / 18 at 1, 2 and 4 ranks (run it with
    `LD_LIBRARY_PATH` including PETSc's and SuiteSparse's library directories, else the tests die
    on `undefined symbol: MatHYPREGetParCSR`).
  - Laptop solver rebuilt on these heads; at 1e-2 on the ninth mesh, off gives 0.3273 / 0.2567 / 0.1941,
    kept 633, CG 1 (tag G within run-to-run noise), on gives 0.3247 / 0.2567 / 0.1941, kept 633, CG 1.
  - NOTE for a future paper tag: a binary built from these heads with the options off is tag G EXCEPT in a
    build that hits a non-finite frame (tag G ships the broken pair and its ladder moves on a rung; the new
    assembly keeps the pair).  The TACC worktrees are pinned to tag G, so the campaign is untouched.
  - Still open in lgpsf: the search itself is unbounded (a runaway still spends its iterations).
- **CLOSED FOR NOW (Nick, end of 2026-10-04).**  Where it is written down:
  lgpsf `dev/degenerate-frames-note.md` (the record), `docs/defaults.md` + `docs/api-guide.md` (users),
  `CHANGELOG.md`, `dev/architecture.md`; lgpsf-hessian `docs/architecture.md` (and its lgpsf pin, now
  `f7478df`: the old pin could not compile the new fit code); ymir `example/antarctica/REPRODUCING.md`;
  here `docs/pencil/mode_ladder.tex` and `operator_fit.tex` (what TAG G ships and assembles, plus the
  after-tag-G clamp), `PLAN.md` (M1: filter the degenerate rows out of ellipsoid statistics),
  `environment/README.md` (the heads after tag G), `results_h1exp/common/flags.sh` (why the two flags are
  not in the block); the maintainer's notes (not public): the A/B, the draft review's addendum of
  2026-10-04, the status.

NEXT: (1) [DIAG1 is closed]; (2) sync and read the resubmitted jobs and the four small-gamma runs (1e-4 and
3.16e-4 may not converge in 48 h; they bank beta every iteration); (3) read-out B once the sweep is complete.

### 0c. TAG G (2026-10-03: the gate, wave B submitted; the night of the tag, done autonomously)

**2026-10-03 evening: gate PASS, wave B submitted under tag G.** Gate job 3560948: golden `final` line
identical to the laptop tag G reference (12 its / 112 CG / kept 739 / 1807 / 2158; the full n = 4 fingerprint
differs in the known round-off only), CHOLMOD run on the tag G flag block matches the laptop reference
(qcE 0.1833 vs 0.1830, kept 220, flagged 209, 45 window nodes per row, R-consistency 2.9e-16), `[CONFIG]`
carries the six tag G fields.  Then `retire_tagF.sh` and the three run.sh (8 nodes / 384 ranks, 48 h):

| job | run | gamma / mesh | nodes |
|---|---|---|---|
| 3561125 | B1 | 1e0 | 8 |
| 3561126 | B1 | 3.16e-1 | 8 |
| 3561127 | B1 | 1e-1 | 8 |
| 3561128 | B1 | 3.16e-2 | 8 |
| 3561129 | B1 | 1e-2 | 8 |
| 3561130 | B1 | 3.16e-3 | 8 |
| 3561131 | B1 | 1e-3 | 8 |
| 3561132 | B1 | 3.16e-4 | 8 |
| 3561133 | B1 | 1e-4 | 8 |
| 3561134 | B3 | albmap150 | 2 |
| 3561135 | B3 | albmap50 | 8 |
| 3561136 | B3 | albmap40 | 12 |
| 3561137 | B2 | albmap40 memcheck, 1e-2 | 12 |

All pending on Priority at submission (2026-10-03, ~18:00Z); the last wait was ~1.5 days.  B1 / B2 self-gate
on verdict.txt (PASS).  When they return: `results_h1exp/common/sync.sh B1_sweep`, `B3_coords`,
`B2_memcheck_albmap40`, then read-out B (section 2's checklist still applies; add: the uncapped ladder's
rung counts and `[PENCIL-FIT]` fit walls per build, the surrogate's flagged counts and sigbar, and whether
any small-gamma build hits the 48000 ceiling -- `[PENCIL-GLRD-ADAPT]` status).  The tag F results are
the `*_tagF` directories on both machines (record only).

PAPER DRAFT (maintainer's notes, not public; Nick's; 2026-10-03
evening): reviewed three times against the implementation and for structure; all points addressed (review +
tag G addendum).  State: pipeline list in execution order with
section refs; GN-builds / preconditions-both sentence restored; LG model (anchor sentence at 3.2) -> row
probing (probes, required number, loose tolerances) -> single-row fit (windows and coarsening, VarPro, mode
ladder without the angular cap, starts) -> a-priori ellipsoids (moment probing, thin membrane with the
along/across lengths, screened Poisson with 2 h eta and the geometric-mean length, degenerate rows and the
floor) -> assembly / adaptive probing / GLR (weighted symmetrization on the assembled matrix, the error
estimator on the symmetrized operator in the M-weighted HS norm, |lambda| < 1 or the rank cap, the
regularization-factorization paragraph) -> downstream operations -> [TO BE WRITTEN] parallelization and
costs.  Adaptivity and symmetrization checked accurate as written.  Numbers to fill from tag G runs: the
rank at the adopted gamma, fallback fraction, probe/CG cost ratio (~6x from R10), M5 caption statistics.

READ-OUT B, the commands (laptop):
```
results_h1exp/common/sync.sh B1_sweep && results_h1exp/common/sync.sh B3_coords && results_h1exp/common/sync.sh B2_memcheck_albmap40
python results_h1exp/common/readout_newton.py results_h1exp/B1_sweep/g*[0-9] results_h1exp/B3_coords/albmap*[0-9] \
       results_h1exp/B2_memcheck_albmap40/g1e-2 --md results_h1exp/B1_sweep/readout_B.md      # per run / per build / anomalies
make CONFIG=h1exp reg_sweep_h1exp        # L-curve + T3 table from the nine B1 logs (maps need: sync.sh B1_sweep --big)
```
(`g*[0-9]` skips the `*_tagF` and `*_ell64k` records.)  Both tools were checked on the tag F records
(2026-10-03): the tag F g1e0 run shows CG DIVERGED_INDEFINITE_MAT at every Newton iteration from the
GN -> full switch (13) to 17, the fallback carrying on; watch for the same under tag G.

MORNING SUMMARY: everything on the laptop side is done and pushed (lgpsf-antarctica, the working record,
lgpsf, ymir h1exp example/antarctica); the four `paper-det-G` tags exist; the gate references are in
`G0_gate`; flags.sh / env.sh / 53-55 / gate / retire_tagF.sh / B1-B3 run.sh are ready.  What remains is
yours: the TACC block below.  Validation: tag G at the loaded ninth-mesh MAPs matches c2_tw35 (qcE .194 /
.229 / .237, CG 12 / 12 / 13), the uncapped sweeps run through 100 probes (qcE there .064 / .075, 20-25%
better than tag F), the cold-start Newton run at 1e-2 converges to the same MAP in 15 Newton / 145 CG
(tag F configuration on the same binary: 16 / 148, = the old record), the PIG golden n = 4 final line is
identical to tag F's.

Decided by Nick 2026-10-03 (evidence: maintainer's notes, not public;
build/sweep modes at the loaded ninth-mesh MAPs): the queued tag F
wave B jobs were CANCELLED; wave B (nine gammas), B2 and B3 are to be RESUBMITTED under tag G.
Tag G = tag F plus:
- a-priori ellipsoid = the screened-Poisson surrogate's second moment AS IS: `--apriori-coef 2`
  (a = 2 H eta, the geometric mean of the longitudinal 4 H eta and lateral H eta membrane
  coefficients: the surrogate blob has the true blob's AREA in the uniform case), `--apriori-calib 1`
  (NEW convention in ymir: Sigma = c^2 P Sigma_s P, no division by 4; tags C-F correspond to c = 0.5),
  `--apriori-ratio 1` (NO flow stretch; tags C-F had 1.67 by a ymir default), `--apriori-fallback
  isotropic` (flagged rows: the surrogate's uniform-limit width, floored; the slice-40 recipe with 15 km
  smoothing and 1.3 is out of production), window `--pencil-tau-window 3.5` (= tag F's 5 sigma of
  the calibrated ellipsoid to 1%).  `--pencil-smooth-km` dropped from flags.sh.
- the LG mode ladder WITHOUT the angular cap: `--pencil-wedge-ellmax 10` (full triangle; tags C-F ell <= 2).
  Nick: convergent model class; the 13% worse qcE at 25 probes on the ninth mesh is acceptable.
- lgpsf: JacobiSVD everywhere (`include/lgpsf/detail/svd.hpp`): Eigen 3.4.0's BDCSVD aborts in
  perturbCol0 on rank-deficient CV folds of the uncapped ladder at 100 probes (backtrace in
  the maintainer's notes, not public).  lgpsf tests: 224 / 224 pass.
- ymir (example/antarctica only): options `--apriori-ratio`, `--apriori-fallback`, `--pencil-wedge-ellmax`,
  the calibration convention, the selected-kernel-only surrogate (the other kernel only with
  `--apriori-dump`), the tag G fields in the `[CONFIG]` line.
Measured (ninth mesh, loaded MAPs 1e-2 / 1e-3 / 1e-4): every variant above is within +-0.01 qcE per
rung of tag F's configuration, same rung counts, kept ranks and CG counts; no stretch = 10% fewer nnz;
area-matched a-priori = windows +5%, more baseline wins (a better baseline), same qcE.
PERMISSIONS (Nick, 2026-10-03): commit on all repos; push on all repos; ymir push only if the
changes are limited to example/antarctica (they are).  TACC stays Nick's.

TACC COMMAND BLOCK FOR NICK (paste in order; everything below is ready once the checklist's
"commits + tags" and "references" lines are ticked):
```
# login node
cd $WORK/lgpsf-antarctica && git pull
bash environment/53_tagG_worktrees_LOGIN_NODE.sh          # ymir-uqice-G, lgpsf-G; prints the SHAs/tags
# compute node
idev -N 1 -n 48 -m 120
cd $WORK/lgpsf-antarctica
bash environment/54_build_tagG_IDEV.sh 2>&1 | tee $WORK/build_tagG.log   # all string counts > 0, one libcholmod
bash environment/55_ctest_tagG_IDEV.sh 2>&1 | tee $WORK/ctest_tagG.log   # 9 / 9
exit
# login node: the gate, then wave B (B1 / B2 self-gate on verdict.txt: FAIL -> they exit at start)
cd $WORK/lgpsf-antarctica/results_h1exp/G0_gate && sbatch gate.slurm
bash $WORK/lgpsf-antarctica/results_h1exp/retire_tagF.sh                 # g* -> g*_tagF
cd $WORK/lgpsf-antarctica/results_h1exp/B1_sweep && bash run.sh          # nine gammas
cd ../B3_coords && bash run.sh                                           # three meshes
cd ../B2_memcheck_albmap40 && bash run.sh                                # optional (wave D memory input)
# when the gate finishes:  cd ../G0_gate && bash verdict.sh ; then sync G0_gate to the laptop
```

STATUS CHECKLIST (updated as it happens):
- [x] lgpsf SVD helper; lgpsf test suite 224/224
- [x] ymir options + CONFIG line + calibration convention: committed + pushed h1exp `7d48212c`; lgpsf `72d1c3b` pushed
- [x] flags.sh / env.sh (worktree ymir-uqice-G, LGA_TAG_STRINGS, lga_check_config tag G fields) -- committed 706045b
- [x] environment/53-55 written (ymir SHA 7d48212c, lgpsf 72d1c3b: fill into 53 and environment/README at tagging)
- [x] laptop binary rebuilt (08:51Z); batch 3 read out at all three MAPs (c2_tw35 within +-0.01 of r1_iso;
      1e-4: same six rungs, final 0.231 both); G (= flags.sh) at 1e-2 / 1e-3 / 1e-4: qcE .194 / .229 / .237,
      CG 12 / 12 / 13, kept 633 / 1627 / 2726; the G sweeps COMPLETED through k = 100 (the SVD fix holds):
      qcE at 100 probes .064 / .075 vs tag F's .080 / .094 (uncapped wins 20-25% there, loses 3-10% at 25).
      full Newton runs at 1e-2 (cold start): G 15 Newton / 145 CG (builds at 0, 8, 11; 65 probe applications),
      tag F configuration on the same binary 16 / 148 (= the old record exactly), same MAP.  VALIDATION PASSED.
      RUNNING: the references (chain 4; `runs_driver.log`)
- [x] references: `G0_gate/golden_tagG_n4.fp` (final line IDENTICAL to tag F's: 7.691326 / 1.058458 / 6.632868,
      12 its / 112 CG / kept 739 / 1807 / 2158; only Krylov counts and last digits of the raw spectrum edges differ),
      `cholmod_laptop_n4.ref` (tag G flags: R-consistency 2.8e-16, delta_eff 1e-8, kept 220, qcE 0.1830; tag F's kept
      as cholmod_laptop_n4_tagF.ref); gate.slurm / verdict.sh point at them; the CONFIG check passes on the laptop
      log; `environment/smoke/n1_reference_2026-10-03.{log,fp}`: fingerprint IDENTICAL to tag F's (REPRO OK)
- [x] TAGS paper-det-G pushed on all four repos: ymir 7d48212c, lgpsf 72d1c3b, lgpsf-hessian ac89624,
      ellipsoid_tree b96414c; SHAs in environment/53 and README
- [x] tag F job dirs retired on the laptop (`results_h1exp/retire_tagF.sh`; untracked dirs, plain mv); the TACC
      command block above is ready (Nick runs retire_tagF.sh on TACC before B1/B2/B3).
      ALL LAPTOP-SIDE ITEMS DONE (2026-10-03 12:30Z); the laptop binary IS tag G (arch-opt, built 08:51Z)
- [x] docs/pencil + model + hpc at tag G (9c2f392), M5 figure 3.5 sigma + PLAN notes (94a5ef1), paper review
      addendum (the working record), memory; environment/README tag G entry; retire_tagF.sh; B1/B2 self-gate


Everything is committed and pushed; no job needs attention until wave B returns (queue waits are ~1.5 days
for 8-node jobs at present). The sections below this one are the session's record, newest first; this
section is the summary a new session needs.

### 1. Where the campaign stands  (as of 2026-10-03; superseded by section 0)
- **Binary: tag F** (`paper-det-F`): ymir `1a789a93` (h1exp), lgpsf-hessian `ac89624`, lgpsf `9be5af7`,
  ellipsoid_tree `b96414c`. Built on TACC in `$WORK/ymir-uqice-F` / `lgpsf-hessian-F` (environment/49-51),
  gate PASS (G0, job 3552663). Laptop arch-opt binary = tag F.
- **Flags** (`results_h1exp/common/flags.sh`): adaptive sketch, ell0 4000, rho 0.7, growth 2,
  **`--glr-ell-max 48000`**, blocked matvec (tile 256), balance off, qcE 0.25, 8 nodes / 384 ranks.
- **Wave B (tag F):**

| run | job | state at 2026-10-02 |
|---|---|---|
| B1 g3.16e-1 | 3553027 | CONVERGED: 20 its, rel_g 3.6e-6, 1 h 49, 4 builds (kept 780 -> 2033 at ell 4000) |
| B1 g1e0 | 3553026 | running (at 2 h: 29 its, rel_g 5e-2, kept 279 -> 908) |
| B1 g1e-2 | 3553030 | running (at 2 h: 15 its, rel_g 1e-1; builds 21748 / 25902 / 24379, kept 15-17k) |
| B1 g1e-1, g3.16e-2 | 3557044, 3557045 | queued (resubmitted after the launch failures) |
| B1 g3.16e-3, g1e-3, g3.16e-4, g1e-4 | 3557046, 3557047, 3557048, 3557049 | queued, ceiling 48000 (their 64000-ceiling attempts are kept as `B1_sweep/*_ell64k`) |
| B2 albmap_40 memory check | 3553035 | COMPLETED, synced, NOT yet read out (first look: ell 21671, kept 14882, PETSc peak 1833 GB = 153 GB/node at 12 nodes, max rank 4.0 GB: close to the edge for R9) |
| B3 coords albmap_150, albmap_40 | 3553036, 3553038 | COMPLETED, synced |
| B3 coords albmap_50 | 3557050 | queued |

### 2. When wave B returns (Nick syncs, then read out together)  (the checklist of 2026-10-03; wave B is read out, section 0)
    cd lgpsf-antarctica
    for r in B1_sweep B2_memcheck_albmap40 B3_coords; do results_h1exp/common/sync.sh $r; done
    # banks of the gammas near the corner:  results_h1exp/common/sync.sh B1_sweep/g<gamma> --big
Read-out B (WAVES-PLAN wave B), in this order:
1. **Did every run finish?** `Done optimizing` per folder; the small gammas' SECOND build is a one-shot
   build at 48000: check it survived (`[PENCIL-GLRD-ADAPT] ... final ell`, no `Out of memory`). If one
   ran out of memory: rerun that gamma from its bank with a lower `--glr-ell-max` on its command line.
2. **True convergence cost per gamma**: Newton iterations, CG iterations, Stokes solves, builds, wall
   (`tools/diag_tables.py`). gamma 1e-2 is the first true count to rel_g 1e-5 (A1's 34 iterations were
   in the INEXACT gradient, section 3).
3. **T3's rank column**: per gamma the final build's kept / final ell / status. Seen so far (first
   builds, at the initial guess): 279 (1e0), 780 (3.16e-1), 14958 (1e-2), 33328 (3.16e-3), then capped:
   56777 of 64000 at 1e-3 (next = 1.0, so about at the cut), 63993 (3.16e-4), 63997 (1e-4).
4. **The L-curve** (misfit against regularization), the beta fields, the corner (spline maximum
   curvature proposes, Nick decides), the discrepancy-principle cross-check.
5. **Small-gamma behaviour**: CG breakdowns (`DIVERGED_INDEFINITE_PC` / `_MAT`), line-search failures.
6. **B2**: does albmap_40 at 12 nodes fit for R9 (153 GB/node peak at ell 21671 is thin; R9 uses the
   same flags), option (i) vs (ii) of H1EXP-PLAN 6.2; **B3**: coordinates for the MAP transfer.
7. Then: the adopted gamma, T4's four other columns -> `waveC.sh` (WAVES-PLAN). Recompute WAVES-PLAN's
   node-hours from the 8-node runs.

### 3. What this session established (2026-09-30 .. 10-02)
- **Docs audited and at tag F.** Three agents checked all nine `docs/` documents against the tag E code;
  everything they found is fixed (list: docs/pencil/README.md). New: `docs/hpc/hpc_overview.tex` (8 pp,
  the distributed design + measured scaling, for the HPC co-author and as the paper's supplement; itself
  audited; its R10 numbers are the old configuration's until wave D).
- **Adjoint-tolerance bug (ymir, every tag before F).** A warm-started adjoint solve multiplied its
  tolerance by ||b||/||r_warm||; PETSc measures against ||b|| for a nonzero guess, so those solves stopped
  early (A1: up to 3.8e-7 instead of 1e-10). Gradient only; the Hessian applications were always at 1e-11.
  FIXED in tag F (the rescale is gone). Consequence: **every pre-tag-F "converged" MAP is a stationary
  point of the inexact gradient only**; at A1's final iterate the true gradient is 6.35e-2 (rel_g 1.3e-2)
  against A1's reported 6.6e-5, and A1 ended on a failed line search. So A1 is NOT the sweep's 1e-2
  point (B1 runs it); A3 / A4 / DEV builds at A1's iterate stay valid as build studies.
- **Extension border (lgpsf-hessian, tag E).** A sketch extension held Q_all^T F Q_new as one replicated
  ell2 x k_new block per rank (2.3 GB at 15415 -> 21971): the first A4 ran out of memory. FIXED in tag F
  (128-column panels). Laptop: extend == one-shot to 1.3e-14 on the same B; ctest 9/9 + a two-panel case.
- **Ceiling 48000, not 64000.** A4 (tag F) reached 64000 by extension (head node 133 GB) and 64000 was
  adopted, then WITHDRAWN: a run's later builds warm-start at ceil(prev_kept/rho) clamped to the ceiling
  as a ONE-SHOT build, which holds three slabs through the eigensolve; at 64000 that ran out of memory in
  three B1 runs. One-shot 47612 fits. Rule: a ceiling test must include a one-shot build AT the ceiling
  (`--glr-ell0 <ceiling>`). g1e0, g3.16e-1, g1e-2 ran with `glr-ell-max=64000` in their [CONFIG] line;
  their builds stay below 26000, so the results are the same (say so wherever the ceiling is stated).
- **Launch failures 0:53.** Three of eleven jobs starting together died after 3 min with no output files:
  the batch step's output setup on `$WORK` stalled (nodes healthy afterwards; scripts identical).
  `submit.sh` now makes every job open its own `slurm_<jobid>.out/.err` (`LGA_SELF_LOG`, DEFAULT 1 since
  2026-10-02; tested on skx-dev, job 3557034). G0's hand-written gate.slurm is unchanged.
- **env.sh** requires the string "relative to ||b||" of every submitted binary (a tag E binary is refused).
- **Queue:** 8-node / 48 h jobs waited ~1.5 days; Nick keeps WALL at 48 h (he reads the wait as load from
  other users). Submit everything that does not depend on a read-out together.
- **Log conventions** (learned in the audits): `[PENCIL] iter ... hd=` is Hessian applications = probes
  + 5 held-out; `t=a/b/c` = probes / fit / rest seconds; with row balancing on, the fit wall max/mean is
  1.00 by construction (read the max).

### 4. Open and parked
- OPEN for wave D: R10 with a fixed one-shot ell or adaptive per node count (recommendation: one-shot).
- OPEN: the corner method sign-off (smoothing-spline maximum curvature + stability checks).
- PARKED (not for this paper): snap the adaptive width to the ceiling when the next step lands within
  ~10% of it; free Y and W before the eigensolve in the one-shot build (would lower the one-shot peak);
  the treecode; the row-task redesign of the fit; the nnz balance (implemented, off).
- DECIDED 2026-10-03 (reversing 10-02): the a-priori covariance's fixed flow stretch (variance x1.67
  along the basal flow; ymir default `--apriori-stretch-all 1`, never overridden in flags.sh) is
  REMOVED for production -> tag G. Evidence: the laptop A/B on the ninth mesh at the loaded 1e-2 /
  1e-3 / 1e-4 MAPs (maintainer's notes, not public;
  build + sweep modes): identical rung counts, qcE within +-0.01 per rung, identical kept ranks and
  CG counts, 10% fewer nnz, fewer fallback rows without the stretch; tau_w = 6 bought nothing (keep 5).
  Nick cancelled the queued wave B jobs (3557044-3557050); the running 3553026 / 3553030 and all tag
  C-F results carry the stretch and are the record, not the paper. Tag G = ymir h1exp with the new
  options `--apriori-ratio` (1.67 default; production 1), `--apriori-fallback` (recipe | isotropic),
  `--pencil-wedge-ellmax` (2 | 10), and the selected-kernel-only surrogate; batch 2 of the A/B decides
  the fallback and the angular cap. Then: flags.sh + env.sh (new required log string), a new golden
  n = 4 reference, TACC scripts 53-55 (worktrees, build, gate), resubmit B1 (nine gammas), B2, B3.
  A4 need not be repeated (GLR path untouched).
- OPTIONAL: a TACC ticket about the three 0:53 failures (jobs 3553028, 3553029, 3553037; batch hosts
  c498-111, c499-072, c485-003; 2026-10-01 23:30-23:34).
- STILL PENDING from before: the data policy implementation (outputs outside the TACC clone); the
  figure generators for h1exp (fig_reg_sweep on the cold-start sweep, T3's rank column).

### 5. Working notes for the next session
- Nick runs everything on TACC (no AI on the login nodes); give exact command blocks; he pastes output.
- ymir: edits only under `example/antarctica`, ask before commit / push. Build on the laptop with
  `flock <lockfile> make example/antarctica/ant_map_solve -j1 ...` in `arch-opt`
  (flags: ymir REPRODUCING.md + `-DLGH_HAVE_CHOLMOD`, a local SuiteSparse install).
- lgpsf-hessian tests: `build-cholmod`, and run ctest with the opt PETSc library FIRST in
  `LD_LIBRARY_PATH` (PETSc's opt-arch library directory), else every test fails on a hypre symbol.
- References: `environment/smoke/n1_reference_2026-09-30.{log,fp}` (golden n = 1, tag F),
  `results_h1exp/G0_gate/golden_tagF_n4.fp`, `cholmod_laptop_n4.ref`.
- The docs' PDFs are built by hand (`pdflatex` twice in `docs/pencil`, `docs/model`, `docs/hpc`) and are
  tracked: commit them with the `.tex`.

## (2026-10-02, detail) ceiling 48000 decided; the resubmission; the launch-failure diagnosis

**Decision (Nick, 2026-10-02): `--glr-ell-max 48000`, tag F unchanged.** flags.sh, docs (glr, overview, hpc),
PLAN.md T3, GLR-ADAPTIVE-DESIGN.md and A4's header updated. g1e0, g3.16e-1 (converged) and g1e-2 keep their
runs: their builds stay below 26000, so the ceiling never acts; their [CONFIG] line shows glr-ell-max=64000
(recorded here; identical results). g3.16e-3 (builds at 52-55k) is cancelled and rerun at 48000.
**Nick, on TACC:**

    cd $WORK/lgpsf-antarctica && git pull
    export LGA_SELF_LOG=1                             # self-opened slurm logs (see below); tested on skx-dev, job 3557034: PASS
    scancel 3553031; squeue -u $USER                  # g3.16e-3 (exceeds 48000); wait until it is gone (g1e-4 3553034 already FAILED, OOM)
    cd results_h1exp/B1_sweep
    for g in g3.16e-3 g1e-3 g3.16e-4 g1e-4; do mv $g ${g}_ell64k; done     # keep the 64000-ceiling records
    GAMMAS="1e-1 3.16e-2" FORCE=1 bash run.sh         # the two launch failures (their folders hold no output)
    GAMMAS="3.16e-3 1e-3 3.16e-4 1e-4" bash run.sh    # fresh folders, ceiling 48000
    cd ../B3_coords && MESHES="albmap50" FORCE=1 bash run.sh

(Laptop copies of the four folders renamed the same way.)

**RESUBMITTED 2026-10-02 (Nick), tag F, ceiling 48000, self-opened logs (both verified in the job scripts):**
g1e-1 3557044, g3.16e-2 3557045, g3.16e-3 3557046, g1e-3 3557047, g3.16e-4 3557048, g1e-4 3557049 (8 nodes,
48 h each), B3 albmap50 3557050. Still running from the first submission: g1e0 3553026, g1e-2 3553030;
converged: g3.16e-1 3553027. Expect a queue wait of the order of the last one (~1.5 days). When they
return: sync B1_sweep, B3_coords; read-out B.

**The three launch failures (g1e-1, g3.16e-2, B3 albmap50), diagnosed 2026-10-02.** sacct: each has a
`.batch` step on its first node (c498-111, c499-072, c485-003) that lasted the whole 3 minutes and ended
CANCELLED 0:53; no slurm output files; job scripts identical to those of jobs that ran. The three nodes are
healthy now (alloc, no reason) and none of the 24 is on `sinfo -R`. Reading: the batch step's output setup
on `$WORK` stalled and timed out at launch, a transient event (one event in ~60 launches of the campaign),
not bad nodes and not our scripts. Only TACC's node logs could confirm (ticket optional).
Mitigation: `LGA_SELF_LOG=1` (submit.sh, default 0): Slurm's own output goes to /dev/null and the job
opens `slurm_<jobid>.out/.err` itself, retrying every 10 s for up to 10 min (then exit 97), so a stall at
launch delays the job instead of failing it. Tested on the laptop (incl. a simulated 25 s stall) and on
skx-dev (environment/52, job 3557034: COMPLETED 0:0, both files written). **It is the DEFAULT since
2026-10-02 (Nick)**: every job submitted through `submit_job` (waves C, D) gets it with no variable to
set; `LGA_SELF_LOG=0` restores Slurm-opened logs. (G0's hand-written gate.slurm keeps Slurm's own output.) Queue note: wave B's 8-node jobs
waited ~1.5 days, so a launch failure costs that much.

Earlier text of this entry:

## (2026-10-02, earlier) wave B partial read-out -- the 64000 ceiling FAILS on 8 nodes; decision pending

**sacct, wave B (started 2026-10-01 23:30 UTC-ish, all at once):**
| job | state | what |
|---|---|---|
| B1 g3.16e-1 (3553027) | COMPLETED 1 h 52 | converged: 20 its, rel_g 3.6e-6, 4 builds, kept 780 -> 2033 at ell 4000 |
| B1 g1e0 (3553026), g1e-2 (3553030) | running | g1e0: 29 its, kept 279 -> 908; g1e-2: 15 its at |g| 0.47, builds 21748 / 25902 / 24379 (kept 15-17k) |
| B1 g3.16e-3 (3553031) | running, at risk | builds 51920 (kept 33328), then one-shot 47612 -> 54972 (kept 35494) |
| B1 g1e-3 (3553032), g3.16e-4 (3553033), g1e-4 (3553034) | FAILED / failing: OUT OF MEMORY | see below |
| B1 g1e-1 (3553028), g3.16e-2 (3553029), B3 albmap50 (3553037) | FAILED 0:53 after 3 min, no slurm output files | launch failure (the output file could not be opened); no node in common: transient, resubmit |
| B2 (3553035), B3 albmap150 / albmap40 | COMPLETED | to read out |

**The out-of-memory failures (g1e-3, g3.16e-4, g1e-4; all at their SECOND build, Newton iteration 2-4).**
The first build reaches 64000 by extension (4000, 8000, 16000, 32000, 64000; RANK-CAPPED, kept 56777 /
63993 / 63997) and survives. The second build warm-starts at max(ell0, ceil(prev_kept/rho)) clamped to
the ceiling, i.e. a ONE-SHOT build at 64000, and dies in `lgh_glrd_pdsyevd`'s workspace allocation
(glr_scalapack_impl.h:535, from `lgh_glrd_build`:716): the one-shot build keeps all three slabs (Q, Y, W:
192,000 slab columns, 1.64 GB per rank) alive through the eigensolve, whereas an extension has freed its
blocks by then. At the failure the ranks report 3.5 GB mean, 4.15 GB max (168 GB per node) BEFORE the
workspace. **A4 did not cover this path** (a single build reaches the ceiling only by extension), so its
133 GB head-node peak was not the worst case; the 64000 adoption of 2026-10-01 was premature.
Measured so far at 8 nodes: one-shot 64000: 3 failures; extension to 64000: 4 successes (A4 and the
three first builds); one-shot 47612 (g3.16e-3, iteration 3): 1 success.
Rough model (mean per rank: base 1.6 GB + 3 slabs + T, V, column store + pdsyevd workspace): 184 GB/node
at 64000 (fails), 152 at 48000, 137 at 40000, 120 at 30000.

**Options (Nick to decide):** (1) ceiling 48000, tag F, uniform: ~13% headroom by the model, one direct
success; g3.16e-3 nearly resolved (kept 35k of 48k). (2) ceiling 40000 or 30000: more headroom, less
rank at gamma <= 3.16e-3. (3) tag G: free Y and W before the eigensolve in the one-shot build (numerics
unchanged); the three-slab phase is then the peak at 64000, 168 GB/node: thin. (4) 16 nodes for the small
gammas at 64000: fits, but mixes node counts in the sweep. Unaffected by any ceiling >= ~26000 (their
builds never reach it): g1e0, g3.16e-1, g1e-2, and the two transient failures.
To do after the decision: flags.sh `--glr-ell-max`; docs/pencil/glr.tex, overview.tex, docs/hpc
(they say 64000); move the OOM folders aside (`g1e-3_ell64k_oom` etc.) before resubmitting; resubmit
g1e-1, g3.16e-2, B3 albmap50 (transient) and the small gammas.


## (2026-10-01, detail) gate PASSED, A4 done, ceiling 64000 adopted (WITHDRAWN 10-02), wave B submitted

**Gate on tag F (job 3552663, skx-dev): PASS on every criterion**, read out on the laptop 2026-10-01: the golden
n = 4 `final` line equals the tag F laptop reference exactly (7.691326 / 1.058458 / 6.632868), the full
fingerprint differs only in the 6th digit of mid-run costs and one Krylov count (the known n = 4
cross-machine round-off); CHOLMOD: R-consistency 2.874e-16, delta_eff 1e-8, [CONFIG] correct, Done
optimizing, kept 219 / qcE 0.1816 (laptop 0.1818). BUT `verdict.txt` says RUNNING: `verdict.sh`, sourced from
gate.slurm, resolved its directory from `$0`, which inside Slurm is the spool copy of the batch script, so
its three writes were "Permission denied" (slurm_3552663.err). Fixed (`BASH_SOURCE`, keep the caller's
`HERE`). **Nick, on the login node:** `cd $WORK/lgpsf-antarctica && git pull && cd results_h1exp/G0_gate &&
bash verdict.sh` writes the PASS (text processing only), then `sync.sh G0_gate`. The B1 jobs read it at
start (RUNNING would only log "gate pending" and run anyway).

**A4 on tag F: both jobs completed (67 min for the 64000 case).**
| gamma | path (ell) | result | GLR (F / dense) | build | head node peak |
|---|---|---|---|---|---|
| 1e-2 | 4000, 6285, 9858, 15415, 21971 | TOLERANCE, kept 15029 (0.684) | 462 s (272 / 166) | 1513 s | 78 GB |
| 1e-4, ell_max 64000 | 4000, 8000, 16000, 25139, 39494, 61992, 64000 | RANK-CAPPED, kept 63741 | 3004 s (774 / 2035) | 4037 s | 133 GB |
- The panelled border holds: no memory event; max rank 2.9 / 4.0 GB; PETSc's aggregate peak bound 721 / 1158 GB
  (90 / 145 GB per node mean). Only node 0 is sampled by `mem_node0.txt`; the per-node spread is unmeasured
  (contiguous Morton ranks cluster the coastal, heavier ranks). If a small-gamma B1 job ever OOMs, rerun that
  gamma with `--glr-ell-max 60000` or `30000` on its command line; nothing else is affected.
- **Ceiling: 64000 ADOPTED** (the pre-decided rule: head node < ~165 GB) in `flags.sh`; docs updated.
- **Cost of the cap:** at 62-64k the dense stage dominates: pdsyevd 297 s at 61992 and 432 s at 64000, local
  orthogonalization 450 s, the orthogonalization allreduces 244 s. A capped build's GLR is ~50 min at 8 nodes
  against ~8 min at 22k (gamma 1e-2); it binds for gammas <= ~1e-3 (rank ~60k at 1e-3, ~240k at 1e-4).
- **The "doubled 64k step" (Nick's observation) is real, not a duplicate print:** steps 6 and 7 are two
  extensions, 39494 -> 61992 (ceil(1.1 kept/rho)) and 61992 -> 64000 (the clamp to ell_max): 2008 columns
  for 617 s, of which a full 64000 eigensolve of 432 s. Follow-up for the next lgpsf-hessian tag (NOT done,
  not blocking wave B): snap to the ceiling when the next width would land within ~10% of it (one line in
  `lgh_glr_compute_adaptive`), saving ~10 min per capped build. Also seen: the ladder's `kept < ell` by a few
  modes sends it down the 1.1/rho branch (growth 1.57x per step) instead of doubling.
- g1e-2 matches A3's rank (15,029 at 21971 vs 15,229 at 40200: the oversampling 0.68 leaves ~1% of the
  near-cut modes unresolved, as the rule intends). qcE 0.2301 with 30 probes; |lambda|max 1.86e7 / 1.86e9 at
  the two gammas (F ~ 1/gamma).
- Both runs end with the known benign `[libsc] Abort: Memory balance (ymir)` at finalize, after Done optimizing.

**What A4's post-build lines reveal about A1 (2026-10-01).** A4 loads A1's final iterate (`beta.petsc` = the
iterate entering A1's iteration 33, bitwise `beta.petsc.it33`; ymir saves at the top of each iteration) and
evaluates the gradient with a ZERO-started adjoint at 1e-10 ||b|| (484 Krylov iterations). Result:
|g| = 6.35e-2, i.e. rel_g = 6.35e-2 / 4.908 = 1.3e-2 at the point where A1 reported |g| = 6.6e-5 (rel_g
1.3e-5). A1's last adjoint solves were warm-started with the loosened tolerance (1e-7 to 3.8e-7 ||b||, 56-61
Krylov iterations against 484 from zero), so A1's late gradients were dominated by adjoint error and the
Newton iteration converged the INEXACT gradient to a point where the true gradient is ~1e-2 of the initial
one. A1 did not stop by the rtol test (6.57e-5 > 1e-5 x 4.908): its summary table's last row (iteration
33) shows 38 CG iterations and 20 line-search trials with the cost and gradient unchanged, i.e. the
Armijo search failed and the run exited on a zero step, as R1 rep2 did in the old campaign; with the
gradient error at ~6e-2 the inexact Newton direction could no longer decrease the true cost. The cost is unaffected as a quantity (state solves are accurate; the regularization term at the loaded
beta is identical, 331.5216; the misfit differs by 3e-5 between A1's and A4's state solves, the objective's
accuracy floor seen before in R1 rep2). Consequences: (i) every pre-tag-F "converged to 1e-5" run (A1, the
whole isaac2015 campaign, the ninth-mesh L-curve) is converged in the inexact gradient only; the true
rel_g at those MAPs is of order 1e-2; (ii) the B1 rerun at gamma 1e-2 under tag F is the first measurement
of the true iteration count to 1e-5 (expect more full-Newton iterations than A1's 34); (iii) the A3 / A4 /
DEV builds at A1's iterate stay valid as build studies (a point near, not at, the MAP). The 1-iteration
PCG solves in the A4 logs are placeholders (`--cg-maxiter 1`): the g1e-4 "DIVERGED_ITS" is the 1-iteration
cap with the unpreconditioned residual rising on the first CG step (CG minimizes the energy norm), RHS =
-grad J_{1e-4} at the 1e-2 iterate (|g| 0.746: the two gradient terms do not cancel at that gamma).

**WAVE B SUBMITTED 2026-10-01 (Nick), tag F, 13 jobs, all pending on priority at submission:**
B1 (8 nodes / 384 ranks, 48 h each): g1e0 3553026, g3.16e-1 3553027, g1e-1 3553028, g3.16e-2 3553029,
g1e-2 3553030, g3.16e-3 3553031, g1e-3 3553032, g3.16e-4 3553033, g1e-4 3553034; B2 (albmap_40 memory
check, 12 nodes) 3553035; B3 coordinate dumps albmap_150 / 50 / 40 = 3553036 (2 nodes) / 3553037 (8) /
3553038 (12). The B1 jobs read `G0_gate/verdict.txt` at start (PASS, or "gate pending" if verdict.sh was
not rerun; either runs). **When they return:** `results_h1exp/common/sync.sh B1_sweep` (and `--big` for
the banks of the gammas near the corner), `sync.sh B2_memcheck_albmap40`, `sync.sh B3_coords`; then
read-out B (WAVES-PLAN): the L-curve, the beta fields, Newton diagnostics per gamma (the true iteration
count to 1e-5 at 1e-2 against A1's 34 inexact ones), the kept GLR rank / final width / status per gamma
(T3), capped builds at the small gammas, memory on the 8-node runs; then the adopted gamma and wave C.

## (earlier) RESUME HERE (2026-09-30 evening): TAG F on TACC -- bring-up 49-51, gate, A4 rerun; then wave B <<<

**Decided 2026-09-30 (Nick):** tag F = the adjoint-tolerance fix (ymir) + the panelled extension border
(lgpsf-hessian); rerun the gate and A4 on Stampede3; the docs updated to tag F.

**1. The adjoint-tolerance bug (found by the docs audit, verified in ymir and PETSc 3.21).**
`ismip_solve_adjoint` warm-started the adjoint from the previous iterate's adjoint and set
`tol *= ||b|| / ||r_warm||`, assuming PETSc's convergence test measures against the initial residual.
`KSPConvergedDefault` measures against ||b|| whenever the initial guess is nonzero (and the options
file does not set `-stokes_ksp_converged_use_initial_residual_norm`), so warm-started adjoint solves
stopped at 1e-10 ||b||^2 / ||r_warm||: LOOSER than 1e-10 ||b|| by ||b||/||r_warm||. A1: 24 of 34
adjoint solves warm-started, loosest effective rtol 3.8e-7; the late iterations (small steps, full
Hessian) are the loosest. Gradient only: the Hessian applications solve from a zero guess at 1e-11
unrescaled (the full-Hessian second-order blocks read the gradient's adjoint as a coefficient). Every
run before tag F, both configurations, has it. Fix: the rescale line is gone; the tolerance is 1e-10 on
||b|| whether or not the warm start is used (`ant_objective.c`; the fd-check comment updated). The
"adjoint 1e-10 absolute; all converged" statement in the 2026-09-30 morning entry below is WRONG on
that point; the small-gamma breakdown diagnosis (indefinite full Hessian) is unaffected in substance,
but that leg of its evidence was weaker than stated.

**2. A4 on tag E (jobs 3550950 / 3550951, synced 2026-09-30) FAILED, both jobs, inside an extension:**
g1e-2 at step 5 (15415 -> 21971, kept 13981 at 15415: PETSc out of memory on nodes 4-5), g1e-4 at
step 3 (8000 -> 16000: bus error on node 3, head node jumped 73 -> 120 GB). Cause: the border block
Q_all^T (F Q_new) was formed as one replicated ell2 x k_new array on every rank, twice (local product
and allreduce target): 2.3 / 2.0 GB per rank, 110 / 98 GB per node on a 73-80 GB base. Fix (tag F,
lgpsf-hessian `glr_scalapack_impl.h`, `lgh_glrd_extend_incr`): the border is formed in 128-column
panels of the new block, like the one-shot T formation; the buffers are ell2 x 128 (45 MB at 22000,
131 MB at 64000) and the column-store rows are filled panel by panel. Results agree with a one-shot
build to rounding, not bitwise. So A4 gave NO memory number for the ceiling; the 30000 vs 64000
decision waits for the tag F rerun (decision rule unchanged: head node < ~165 GB at 64000 -> 64000;
else 60000 or 30000). Observed in the g1e-2 trace: a sketch keeping 3999 of 4000 takes the
ceil(1.1 kept/rho) branch, so the widths ran 4000, 6285, 9858, 15415, 21971 (five eigensolves).

**3. Laptop validation of tag F (in progress when this was written; results below when done):**
- golden PIG n = 1 on the adjoint-fix binary against `n1_reference_2026-09-22`: DONE (5434 s). Every
  cost / misfit / regularization / gradient value, the 12 Newton iterations, the 117 CG iterations, the
  build schedule and the kept modes (739 / 1807 / 2158) match to every printed digit; the `final` line is
  identical (7.695867 / 1.057346 / 6.638520). The fingerprint differs ONLY in the Krylov counts of the
  nine warm-started adjoint solves (+1 to +12 each; totals 22643 -> 22707). The strict diff adds the new
  adjoint log line and the tag D/E [PENCIL-GLRD-TIME] / [PENCIL-GLRD-BAL] lines. New reference:
  `environment/smoke/n1_reference_2026-09-30.{log,fp}` (smoke/README.md).
- golden n = 4 -> `results_h1exp/G0_gate/golden_tagF_n4.fp` (the gate's reference; verdict.sh and
  gate.slurm point at it): DONE (46 min). The `final` line equals tag B's (7.691326 / 1.058458 /
  6.632868), same 12 its / 112 CG / kept 739 / 1807 / 2158; the adjoint Krylov counts differ (totals
  22514 -> 22572) and mid-run costs differ from the 6th digit, the known n = 4 round-off. So the gate's
  hard criterion would pass against tag B's reference too; `golden_tagB_n4.fp` is kept as the record.
- ninth-mesh CHOLMOD n = 4, 3 its (flags.sh) -> `G0_gate/cholmod_laptop_n4.ref`: DONE. R-consistency
  2.837e-16, delta_eff 1e-8, adaptive sketch 4000 -> TOLERANCE in one step with kept 219, qcE 0.1818
  (tag C ref 0.1817), costs after 3 its as before to 4-5 digits.
- lgpsf-hessian ctest (glr / prior_cholmod / balance at n = 1, 2, 4, incl. the extend and adaptive
  tests) on the panelled border: 9 / 9 PASS; test_glr gained a two-panel extension case (20 onto 20,
  panel 16), passing at n = 1, 2, 4. (Run the tests with the opt PETSc lib first in LD_LIBRARY_PATH;
  the debug arch has no hypre.)
- ninth mesh n = 4, adaptive from ell0 100 (three extensions: 100 -> 200 -> 285 -> 324, kept 210,
  TOLERANCE) vs one-shot at 324 on the SAME saved / loaded B: kept 210 both; spectra agree to 1.3e-14
  of |lambda|max.

**4. Tag F commits:** ymir `1a789a93` (h1exp), lgpsf-hessian `ac89624` (main), lgpsf 9be5af7 and
ellipsoid_tree b96414c retagged; all pushed 2026-09-30. Laptop arch-opt binary = tag F
(sha256 99f4ca81...).

**5. TACC (Nick), in order:**

    cd $WORK/lgpsf-antarctica && git pull
    bash $WORK/lgpsf-antarctica/environment/49_tagF_worktrees_LOGIN_NODE.sh      # login node: worktrees -F
    idev -N 1 -n 48 -m 120                                                       # (idev starts in $WORK)
    bash $WORK/lgpsf-antarctica/environment/50_build_tagF_IDEV.sh 2>&1 | tee $WORK/build_tagF.log   # every string count > 0, incl. "relative to ||b||"
    bash $WORK/lgpsf-antarctica/environment/51_ctest_tagF_IDEV.sh 2>&1 | tee $WORK/ctest_tagF.log   # 9 tests
    exit
    # DONE 2026-09-30 (Nick): 49-51 on TACC, all strings present, ctest 9/9.
    cd $WORK/lgpsf-antarctica/results_h1exp/G0_gate && sbatch gate.slurm         # verdict against golden_tagF_n4.fp
    cd ../A4_adaptive_scale && mv g1e-2 g1e-2_tagE_oom && mv g1e-4 g1e-4_tagE_oom   # keep the tag E OOM record
    DRY=1 bash run.sh && bash run.sh                                             # the memory test, tag F
    # (the submit guard refuses a folder whose manifest has a job; FORCE=1 would overwrite the record)
    # gate submitted 2026-09-30 as job 3552663 (skx-dev); laptop copies renamed the same way

Then sync `G0_gate` and `A4_adaptive_scale`; read out together; decide the ceiling; `flags.sh`
(`--glr-ell-max`) if raised; then wave B (`DRY=1 bash results_h1exp/waveB.sh`, then without DRY).
B1 now includes gamma 1e-2 (nine jobs): A1 ran before the adjoint fix and is the pre-fix record, not
the sweep's 1e-2 point; the A3 / A4 / DEV builds at A1's MAP stay valid as build-only studies.
Note: env.sh now requires the string "relative to ||b||" of every submitted binary (LGA_TAG_STRINGS), so a
tag E binary is refused at submit time.

**7. HPC overview (new, 2026-09-30):** `docs/hpc/hpc_overview.tex/.pdf`, 8 pages, for the co-author who
will critique the parallel design and extend it for the MCMC sequel, and as the paper's scaling
supplement: what the build inherits from ymir, the per-stage decomposition / communication / balance /
memory table, the measured scaling with provenance (I5, isaac2015 R10, DEV1, DEV2, A1, A3), the
bottlenecks and decisions, reproducibility, a forward-looking MCMC section, the code map and
instrumentation. Audited by an independent agent against the logs and READMEs (27 corrections applied,
e.g. A1's 15/25/35 are Hessian applications = probes + 5; R10's Hessian timings ran at 1e-11). The R10
numbers are the old configuration's and are replaced when wave D's R10 lands.

**6. Docs:** all nine `docs/` documents updated to tag F after a three-agent audit (docs/pencil/README.md
lists the changes; docs/README.md the status). The audit's discrepancy lists: the session record of
2026-09-30. Also updated: GLR-ADAPTIVE-DESIGN.md (the A4 memory note), environment/README.md (tags C-F),
results_h1exp/README.md, A4's header, G0's references, env.sh (tag F trees + LGA_TAG_STRINGS).

## (earlier) RESUME HERE (2026-09-30, PAUSED until TACC is back): submit gate + A4, read out, then wave B <<<

**Decided 2026-09-30:**
- **B1 ENDS AT 1e-4** (Nick). Grid: 1e0, 3.16e-1, 1e-1, 3.16e-2, 3.16e-3, 1e-3, 3.16e-4, 1e-4,
  plus A1 as the 1e-2 point. 3.16e-5 and 1e-5 are dropped.
- **The CG breakdowns at small gamma are not a tolerance problem** (checked):
  - state 1e-10 (all converged);
  - adjoint 1e-10 absolute. The "current tol" log line is the warm-start rescaling
    tol x reszeroguess/res0 in `ismip_solve_adjoint`; all adjoint solves converged;
  - incremental 1e-11.
  - Of the 3.16e-5 run's 8 breakdowns, 7 are `DIVERGED_INDEFINITE_MAT` in the full-Hessian stage:
    genuine negative curvature, handled by the Gauss-Newton fallback. 1 is `DIVERGED_INDEFINITE_PC`
    at the first solve: the preconditioner's double-precision range, which is fatal at 1e-5.
- **T3 (PLAN.md) gains the kept GLR rank against gamma:** the final build's kept count, final ell
  and status. A RANK-CAPPED count is a lower bound.

**Nothing is running** (the laptop sweep is finished). The text below is still current, EXCEPT
that its 3.16e-5 items are resolved (dropped).

### (2026-09-30 morning) TACC down for maintenance; tests ready

**When TACC is back (Nick):** submit the gate and A4 together (3 skx-dev jobs):

    cd $WORK/lgpsf-antarctica && git pull
    cd results_h1exp/G0_gate && sbatch gate.slurm
    cd ../A4_adaptive_scale && DRY=1 bash run.sh && bash run.sh

Then sync `G0_gate` and `A4_adaptive_scale` and read them out together BEFORE wave B.

**A4** (`results_h1exp/A4_adaptive_scale/run.sh`): 8 nodes, one production build at A1's MAP.
- g1e-2: grows to TOLERANCE; kept ~15k expected.
- g1e-4 with `--glr-ell-max 64000`: RANK-CAPPED at 64000 via 4k -> 8k -> 16k -> 32k -> 64k.
- **Decision rule:** if the head node (`mem_node0.txt`) stays below ~165 GB, `flags.sh`
  `--glr-ell-max` goes 30000 -> 64000. Otherwise fall back to 60000 (~10 GB/node lighter) or
  stay at 30000.
- Model predictions: ~158 GB/node mean at 64k; GLR ~55 min.

**Regularization range** (ninth-mesh laptop L-curve, maintainer's notes,
not public):

| gamma | 1e0 | 1e-1 | 1e-2 | 1e-3 | 1e-4 |
|---|---|---|---|---|---|
| J_d (km^2) | 150 | 65 | 41 | 35.3 | 33.8 |

- J_r grows about 3x per decade. The corner (spline, maximum curvature) is ~1e-2; it lands on a
  data point, so the decade grid is too coarse to place it exactly.
- Total CG iterations: 56 at 1e-2, 120 at 1e-3, 314 at 1e-4.
- **1e-5 FAILED at once:** CG DIVERGED_INDEFINITE_PC, very likely the double-precision range of
  the preconditioner (prior conditioning x lambda_max/gamma ~ 1e16).
- **Decisions (Nick, 2026-09-30):**
  - 1e-5 is DROPPED from B1; B1_sweep/run.sh GRID ends at 3.16e-5.
  - No laptop half-decades (they would decide nothing; the continental sweep is half-decade
    anyway).
- **Laptop 3.16e-5 RESULT (2026-09-30):** it converged, but only just.
  - 51 Newton iterations and 592 CG iterations over 4.2 h, with 8 CG breakdowns of the
    indefinite-preconditioner kind along the way (the strategy recovered each time).
  - Misfit 33.51 against 33.75 at 1e-4: no gain.
  - On the continent, lambda_max is ~7x the ninth mesh's, so 3.16e-5 there sits about like
    ~5e-6 here, i.e. near the 1e-5 failure.
  - **Recommendation: end B1 at 1e-4.** Nick to decide. (The line below is superseded.)
- **(superseded)** The laptop test at 3.16e-5 (`GAMMAS=3.16e-5 bash run.sh`).
  - If it converges, keep 3.16e-5 in B1.
  - If it fails like 1e-5, drop 3.16e-5 too (B1's grid then ends at 1e-4).
- **Corner method for the paper (proposed, not yet signed off):** maximum curvature of a smoothing
  spline through (log J_d, log J_r) in log10 gamma (Hansen & O'Leary 1993). Stability checks:
  leave-one-out, spline smoothness, and a discrete corner method (triangle method or adaptive
  pruning).
- **First-principles notes:**
  - J = J_d + gamma J_r (gamma NOT squared on the H1 path).
  - The informed-mode count scales like 1/gamma, with the spectrum ~ i^-1.7: ~63k at 1e-3,
    ~240k at 1e-4. So rank-capped builds at gamma <= 1e-3.

**Then wave B:** `DRY=1 bash results_h1exp/waveB.sh`, then without DRY. Do it after the gate PASS,
the A4 read-out (the ceiling decision) and the 3.16e-5 decision.

**The ninth mesh** is coastal Marie Byrd Land, fast-flow-rich: 27% of
its nodes > 100 m/a, against 12.5% for the continent.

## (earlier) RESUME HERE (2026-09-29, after the co-author discussion): gate tag E, then wave B <<<

**Decided (Nick + co-authors, 2026-09-29):**
- **GLR = blocking only.** The sparse-matvec balance stays an option: OFF by default and OFF in
  every paper run. The FIT's row balance (`--pencil-balance 0.1`) is unaffected and stays on.
- **F2 = the 2 x 2 strong-scaling figure** (PLAN.md F2 box). Its narrative is contingent on the
  R10 data.

**Applied (lgpsf-antarctica, this commit):**
- `flags.sh` FLAGS_GLR (adaptive sketch, blocked matvec, `--glr-balance 0`, 1D grid);
- `env.sh`: tag E trees, and the `[CONFIG]` check requires the three GLR settings
  (`LGA_GLR_CHECK=0` opts out; the DEV scripts do);
- `newton_run.sh`: 8 nodes, 384 ranks;
- R10: `--glrd-grid2d 1` removed.

Stub-tested: waveB DRY generates 14 jobs (B1 on 8 nodes with the GLR flags); the config check
passes or fails correctly in 6 synthetic cases.

**Before wave B: A4, the adaptive sketch at scale** (`results_h1exp/A4_adaptive_scale/`,
submitted together with the gate).
- Two skx-dev jobs, each one production build at A1's MAP on 8 nodes:
  - g1e-2: grows to TOLERANCE, kept ~15k expected;
  - g1e-4: RANK-CAPPED at 30000, the memory peak of B1's small-gamma end.
- Laptop, already done: the warm start across rebuilds (ell0 = kept/rho: 308, then 495) and
  blocked extensions work over 3 Newton iterations on the ninth mesh.
- Read out A4 and the gate together, then wave B.

**Next:**
1. **G0 gate on tag E (Nick, TACC):** `cd $WORK/lgpsf-antarctica && git pull`, then
   `cd results_h1exp/G0_gate && sbatch gate.slurm`. Then sync `G0_gate` and read the verdict.
   The CHOLMOD part now runs the adaptive + blocked path on the ninth mesh; its laptop reference
   (read-out only) predates it.
2. **Wave B:** `DRY=1 bash results_h1exp/waveB.sh`, then without DRY.
3. **Open, for R10 (wave D):** a fixed ell (one-shot at the production final ell) or adaptive
   per node count? The adaptive path can differ by a step between node counts (row flips change
   kept), which blurs a strong-scaling curve. Recommendation: one-shot at a fixed ell. Decide
   before wave D.
4. **Recompute WAVES-PLAN's node-hours** from the first 8-node runs.

**Code state.** Everything is committed and pushed.
- **Tag E `paper-det-E`:** ymir 750e22d6 (`h1exp`), lgpsf-hessian cc7930e, lgpsf 9be5af7,
  ellipsoid_tree b96414c.
  - Built on TACC in `$WORK/ymir-uqice-E` (environment/46-48).
  - It carries: CHOLMOD tiling, the adaptive sketch, the `[PENCIL-GLRD-TIME]` breakdown,
    `--pencil-save-B/--pencil-load-B`, balance and blocking (both off by default).
- **Laptop:** ymir built in arch-opt at 750e22d6; lgpsf-hessian ctest 18/18 at cc7930e.

**Key numbers:**
- GLR build at ell 22000 (A1's MAP, gamma 1e-2):

  | nodes | 8 | 64 |
  |---|---|---|
  | plain (DEV1) | 902 s | 384 s |
  | blocking only | 524 s | 163 s |
  | balance + blocking | 363 s | 148 s |

- Estimated build with 50 probes, blocking only (probes + fits + GLR): ~1770 s at 8 nodes,
  ~430 s at 64.
- GLR rank at gamma 1e-2: about 15,000 (14,977 at ell 22000; 15,229 at ell 40200).

**Where the details live:**
- `results_h1exp/DEV1_glr_scaling/README.md`, `results_h1exp/DEV2_glr_balance/README.md`
  (read-outs, `readout.py`, plots);
- GLR-BALANCE-DESIGN.md, GLR-ADAPTIVE-DESIGN.md;
- the parked treecode idea (maintainer's notes, not public)
  (a future paper, not this one).

## (history) 2026-09-28/29: the DEV1 / DEV2 GLR strong-scaling cycle, as it happened
**All planned waves (B, C, D) are ON HOLD** until the GLR build's strong scaling is sorted out
(Nick, 2026-09-28).  The work is a development cycle, not a paper run:
`results_h1exp/DEV1_glr_scaling/` (see its README).  R10 stays in wave D with its planned
configuration; when it runs it gains the new instrumentation and plots (4 and 128 nodes are
candidates).

Done 2026-09-28 (after wave A's read-out):
- **CHOLMOD tiling:** lgpsf-hessian 34c07bc (the 20k OOM).
- **Adaptive sketch:** lgpsf-hessian 9536309 and b984de8 (pdsyevd workspace padding); ymir
  f5699a2e (`--glr-adapt`, defaults rho 0.7, ell_max 30000, ell0 4000, growth 2).
  - Design and decisions: GLR-ADAPTIVE-DESIGN.md.
  - Laptop n = 1: adaptive == one-shot at the final ell to 1e-14 of |lambda|max.
  - At n = 4 a run-to-run difference in B (row flips; a known issue) is the only source of
    difference.
  - "Adaptive everywhere" in H1EXP is decided, but flags.sh is NOT yet switched.  Do it with
    tag D, before any paper wave.
- **GLR build-time breakdown:** lgpsf-hessian aec8b7e (regions, bytes, calls, memory, PETSc
  events) and ymir fe566df7 (`[PENCIL-GLRD-TIME]` lines).
- **B save/load:** `--pencil-save-B` / `--pencil-load-B` in ymir, UNCOMMITTED, awaiting Nick's
  OK.  Laptop: a B saved at n = 4 loads at 4, 2 and 1; the fingerprints match and the spectra
  agree to 5e-12.

Next:
1. Nick's OK, then commit ymir save/load and set tag D (ymir + lgpsf-hessian main); push tags.
2. DONE 2026-09-28: tag D `paper-det-D` (ymir 7ecb4c63, lgpsf-hessian aec8b7e, lgpsf 9be5af7,
   ellipsoid_tree b96414c) built on TACC in `$WORK/ymir-uqice-D` (environment/43-45; binary
   sha256 93ad6ed7...; all tag C and D strings present; one libcholmod; libHYPRE ok); ctest
   glr and prior_cholmod 6/6.  G0 re-gate DEFERRED until env.sh moves to tag D for the paper
   waves (DEV1 does not read the gate).
3. `DRY=1 bash results_h1exp/DEV1_glr_scaling/run.sh`, then without DRY.
4. Read out DEV1: per-region speedup and efficiency, imbalance (max/mean), bytes/calls against
   P.

**Update (2026-09-28, later):**
- **DEV1 read out:** the matvec's nnz imbalance of B is the wall (DEV1 README, plots in
  `strong_scaling.pdf`).
- **The fix, approved:** GLR-BALANCE-DESIGN.md, implemented in lgpsf-hessian cc7930e and ymir
  750e22d6, both off by default. Tag E `paper-det-E` is set; environment/46-48 is its TACC
  bring-up.
- **DEV2** (`results_h1exp/DEV2_glr_balance/`) is next: 4-128 nodes, variants main / noblk /
  nobal.
- **Decisions still open:**
  - the blocking default, from DEV2 (a-priori lean: on);
  - `flags.sh` for the paper: `--glr-balance 1 --glrd-grid2d 1`, plus the pending
    `--glr-adapt 1` and 8 nodes;
  - after DEV2: the dense collectives, and phase 2 (CHOLMOD folding).

**DECISION (Nick, 2026-09-29): GLR = blocking only** (see the top of GLR-BALANCE-DESIGN.md).
- No balance, no sharing; the 2D grid gave no benefit, so the 1D default stays.
- Strong-scaling engineering is DONE.
- Next: `flags.sh` gets `--glr-matvec-block 1` and `--glr-adapt 1`, production moves to 8 nodes,
  `env.sh` points at tag E, then the gate on tag E, then the paper waves resume.

## (previous) RESUME HERE (2026-09-26, paused waiting on wave A)
State: tag C (`paper-det-C`: ymir 7f197cc8, lgpsf-hessian a5b92b7, lgpsf 9be5af7, ellipsoid_tree
b96414c) built on TACC in `$WORK/ymir-uqice-C` (sha256 818cef61...), CHOLMOD ctest passed, G0 gate
PASS (verified: golden n=4 = tag B to round-off; CHOLMOD self-checks exact).  WAVE A SUBMITTED:
A1 3538880 (LGPSF, gamma 1e-2, 36 h) and A2 3538881 (REG 5 its, 24 h), pending; they read
G0_gate/verdict.txt (PASS) at start.  The run plan is WAVES-PLAN.md (all decisions 1-11 settled);
every wave's scripts are written, stub-tested and reviewed (results_h1exp/waveA..D.sh).
Next, in order:
1. When A1/A2 finish: on the laptop `for r in A1_smoke_lgpsf A2_smoke_reg; do
   results_h1exp/common/sync.sh $r; done` (and `--big` for A1's bank if the beta field is to be
   plotted).  If A1/A2 printed "GATE FAILED" / exited 3, something rewrote verdict.txt: check it.
2. Read-out A together (WAVES-PLAN wave A list): convergence, exp-law behaviour, beta field, memory
   (mem_node0.txt), CHOLMOD factor, build time, GLR kept rank vs the 8200 sketch, qcE, Z-solve share;
   REG: CG its per Newton step, inner-solve failures, time per iteration (sets R3's TOTAL_ITERS /
   SEGMENTS and R7's plan).  Decide: fixes (-> wave A2), sweep walltime (B1 WALL), cache.
3. Then deferred fix (8): lga_ini and the memview writes via temp file + mv (env.sh; only after A1/A2
   have STARTED, since they source env.sh at start).
4. Wave B: `DRY=1 bash results_h1exp/waveB.sh` then `bash results_h1exp/waveB.sh` (B1 sweep 10 jobs
   + A1 as the 1e-2 point, B2 albmap_40 memory, B3 coordinates).
5. Read-out B -> adopted gamma (+ T4 columns) -> waveC.sh; read-out C -> set common/map.env (+ the
   laptop steps: restrict_beta for the R4 discs and R9 meshes, I7 points.txt) -> waveD.sh.
Also done this session: docs/ (model + pencil documents moved here and updated to H1EXP, checked
against the code by an independent agent); old-configuration figure set (make, CONFIG=isaac2015);
spectral generator on the new kappa rule; true-residual and --spectral-stop-rule fixes in ymir.

Read first: `H1EXP-PLAN.md` (the new configuration, final) and `SPECTRAL-PLAN.md` (v3, final,
approved by Nick 2026-09-25: implementation in progress).

## Done and pushed
- lgpsf-hessian `main` a5b92b7: CHOLMOD prior `lgh_prior_create_cholmod` (modes A_IS_R / A_IS_Z),
  tests (incl. Z/Z^T guard) pass at n = 1, 2, 4. Worktree `lgpsf-hessian-h1exp` (branch
  h1exp) is now redundant (same commits as main).
- ymir-uqice branch `h1exp` 376baf4e (Bitbucket; `psf-hessian` untouched): heat-flux scale, -9999
  fill (input fields only, not velocities), `[CONFIG]`, `--pencil-zsolve 4` CHOLMOD pencil prior +
  R-consistency/delta_eff self-check + Z-work timers, `--fd-check`, REG inner-solve logging
  (currently ABORTS on non-convergence: D19, to be changed to log-and-report per SPECTRAL-PLAN),
  line-search VTK dump removed, new ini `antarctica_options_real_h1exp_albmap75.ini`.
- lgpsf-antarctica 1f0c836: `results_h1exp/` run tree (common/ copies with in-job [CONFIG] +
  delta_eff + env checks, P0/P1/P2 pilot scripts, DRY=1), Makefile CONFIG switch, tools/beta_law.py.
- Laptop validation V1-V9 of H1EXP passed (logs in a laptop scratch directory (runs/); summaries in the
  session). V2: n=1 bitwise vs tag B; n=4 matches tag B's own n=4 fingerprint (archived n=4 fp is
  stale since the 08-25 library defaults; tag-B n=4 fp at a laptop scratch directory (fp_ref_n4.txt)).
- SuiteSparse 7.9.0 in a local install (laptop); TACC module suitesparse/7.9.0 links
  MKL gf_lp64 + gnu_thread (ymir uses intel_lp64 + sequential): test on TACC (lgpsf-hessian ctest +
  golden gate) at tag-C bring-up; fallback: own SuiteSparse build against mkl_sequential.

## In progress: SPECTRAL-PLAN v3 implementation (on ymir h1exp + lgpsf-antarctica)
Code changes = SPECTRAL-PLAN section 6 items 1-12; validation S1-S7 (section 8; S1 needs a new-
configuration converged MAP on the 1504-cell PIG mesh and ~13k tight applies, ~12-24 h).
Rules: edits in ymir only under example/antarctica; no ymir commit/push without Nick's OK; build
with `flock <lockfile> make -j1 ...` (one compile at a time; Eigen OOM);
at most 4 MPI ranks; build flags in ymir example/antarctica/REPRODUCING.md (LGPSF_BRIDGE_CPPFLAGS
incl. -DLGH_HAVE_CHOLMOD and suitesparse include; LIBS incl. -lcholmod); lgpsf-hessian include =
the lgpsf-hessian clone's include/ (main).

## After that
1. Nick approves -> commit/push ymir h1exp; set tag C (ymir + lgpsf-hessian).
2. TACC bring-up (Nick runs; no AI on TACC): worktrees $WORK/ymir-uqice-C, $WORK/lgpsf-hessian-C;
   `module load suitesparse/7.9.0`; build; lgpsf-hessian ctest on a compute node; golden gate.
3. Pilot P0 (albmap_150, gamma 1e0/1e-1/1e-2/1e-3 LGPSF + REG 5 its at 1e-2), then P1/P2.

## Decisions to remember (details in the plans)
- REG kappa: lambda_min taken as 1 (GN rigorous; full: best light for the baseline); no
  pencil-derived numbers for REG. REG P^-1 in spectral runs = exact CHOLMOD. Spectral inc-rtol 1e-4,
  no gate; tight (1e-11) residual check of reported extremes. Solver failures logged, never abort.
- Effective Stokes Krylov cap is 1000 (`-stokes_ksp_max_it`); ini inc-maxiter/adjoint-maxiter dead.
- No cost-saving run restructuring; figures/tables and run scope as in PLAN.md.
- Velocity missing data: open question for later (not filled).
- R7 independent check: deferred to R7 redesign.

## Progress log (overnight 2026-09-25/26, autonomous)
- lgpsf-antarctica items 10-12 done, UNCOMMITTED: tools/spectra.py (`kappa` subcommand, format>=2
  refusal, selftest passes), results_h1exp/R6_spectra/run.sh (new), PLAN.md and H1EXP-PLAN.md text.
  Log/state contract at the top of spectra.py; sent to the ymir implementation agent (incl. fixing
  spec_read_state_k to be line-based).
- Open for Nick (morning): (a) T4 adopted-gamma column: kept the OLD rule (from R6a/R7 tight runs,
  with the tight check) vs 10 extra loose kappa runs; (b) figures/locked/spectral/make_fig.py and the
  Makefile's SPEC_* targets still use the old kappa rule and a<alpha>/..._K<K> layout: need
  updating; (c) results_h1exp/README.md lacks R6_spectra; MAP paths in run.sh are placeholders.
- ymir SPECTRAL items 1-9 + S3-S7: agent running. Then S1/S2 (dense reference, PIG 1504).
- ymir SPECTRAL items 1-9 DONE, UNCOMMITTED on h1exp (14 files, +810/-43; diff --stat in the
  session). S3-S7 pass (REG-GN kappa_0 6.861e7 / kappa_1 2.596e4, constant mode rho 1.0002,
  RQ(1) within 2.3e-4; pencil-GN kappa_0 6.14; S7 golden n=1 bitwise vs 376baf4e). Logs:
  a laptop scratch directory (spec/runs/). Gap: the engine-path and suspension asserts are not
  reachable by flags (code-path asserts only). REG P^-1 solve composed in antarctica_lgpsf_pencil.cxx
  (library has no public R^-1 solve).
- spectra.py fixed (dedupe of the final Ritz block); works on the real logs.
- S1/S2 dense-reference agent RUNNING (PIG 1504 new-config MAP, dense H columns, exact spectra,
  comparison); results -> maintainer's notes, not public.
- S1/S2 DONE, ALL PASS (PIG 1504, N=6557, new config, gamma 1e-2, MAP 14 its rel_g 2e-6; 13,114 dense
  columns at 1e-11 in 9.6 h). Exact: REG-GN lambda_min 1-7e-10, lambda_max 2.667e7; REG-full
  lambda_min 0.970 (so reported REG-full kappa understates by 3%: caption); pencil-GN kappa 15.34,
  pencil-full 14.62; P >= Hr confirmed (lambda_min(Hr^-1 P) = 1 - 5.5e-14); constant mode rho 1.001.
  Short runs: all certified extremes = the exact extremes (none missed), errors << residuals;
  pencil kappas agree to 3e-6. Write-up: maintainer's notes, not public.
  Large files a laptop scratch directory (dense/).
- Found: PIG SYNTHETIC data depend on MPI rank count (srandom/random per rank, ant_map_solve.c):
  cross-n PIG synthetic comparisons are not like-for-like (continent real data unaffected).
  n=4 pencil build not bitwise reproducible (known).
- Validation tool code added (uncommitted, needs Nick's OK): --spectral columns (+ col-begin/end/
  block/what) and --spectral-lanczos-pinv-dir, ~+246 lines in ant_spectral.c/.h, ant_params.h.
- AWAITING NICK: approve ymir commit (h1exp: SPECTRAL items + validation modes); lgpsf-antarctica
  commit (spectra.py, R6 run.sh, PLAN/H1EXP-PLAN text); the maintainer's notes (not public); the
  3 open points above (T4 adopted-gamma column source; fig_spectral/Makefile update; README/paths);
  then tag C + TACC bring-up.

## 2026-09-26 morning (Nick)
- Approved and done: commit+push everywhere. ymir h1exp 8fc16394 (SPECTRAL fix + validation modes);
  lgpsf-antarctica (spectra.py, R6 run.sh, PLAN/H1EXP-PLAN text, this file); the maintainer's notes
  (not public).
- T4 decision: EVERY T4 column incl. the adopted gamma from the loose kappa runs (R6b, now 5 gammas,
  50 pairs, ~660 node-h); R6a/R7 at the adopted gamma = sanity check (substantially different kappa
  -> investigate). PLAN.md updated.
- Still open: fig_spectral/make_fig.py + Makefile SPEC_* to the new kappa rule/layout;
  results_h1exp README (R6_spectra) and MAP paths; tag C + TACC bring-up; P0.

## Paused 2026-09-26 -- resume here
Everything committed/pushed: ymir h1exp 8fc16394, lgpsf-hessian main a5b92b7, lgpsf-antarctica
main (this file), the working record. Laptop binary in ymir arch-opt = 8fc16394 code.
Next, in order:
1. figures/locked/spectral/make_fig.py + Makefile SPEC_* -> spectra.analyse() / g<gamma>/<pair>_<mode>
   layout; results_h1exp/README.md: add R6_spectra; MAP paths once the sweep exists.
2. Tag C = ymir 7f197cc8 (was 8fc16394; + the true-residual fix b71a8a52 and --spectral-stop-rule, 2026-09-26) + lgpsf-hessian
   a5b92b7 (ask Nick before tagging/pushing tags).
3. TACC bring-up (Nick runs; prepare exact commands): worktrees $WORK/ymir-uqice-C and
   $WORK/lgpsf-hessian-C; module load suitesparse/7.9.0 (links MKL gf_lp64+gnu_thread vs ymir's
   intel_lp64+sequential: run lgpsf-hessian ctest on a compute node; fallback own SuiteSparse vs
   mkl_sequential); build; golden gate (n=1 and n=4 fingerprints; the archived n=4 fp is stale,
   use tag B's).
4. Pilot P0 (results_h1exp/P0_albmap150/run.sh), read-out together, then P1/P2.
Known issue for later: PIG synthetic observations depend on the MPI rank count (per-rank random).

## 2026-09-26 (Nick): qcE target 0.25 in both phases
results_h1exp/common/flags.sh: `--strategy-qc2 0.25 --strategy-qc3 0.25` (was 0.3 GN / 0.2 full,
the frozen results/ block keeps those). No ymir change; applies to P0/P1/P2 and every later h1exp run.

## 2026-09-26: old-configuration figure set (Nick: "do the whole set, to exercise the pipeline")
Synced every results/ run (logs only). `make` (CONFIG=isaac2015) now builds every item from the
old runs, each marked OLD CONFIGURATION: a red banner on every figure (tools/stamp.py, LGA_STAMP
exported by the Makefile; h1exp exports it empty) and a red note in every LaTeX wrapper.
- T1/F1/T2: R2 rep6 + R3 seg1+seg2 (R3 UNCONVERGED: 18 its, J 3442 vs 3068, 84 h budget).
- F4 map: R2 rep6 bank + I3 dump (the PROTO yolo stand-in retired, for both configs).
- F7/T4: real R6 data at alpha 10, old kappa rule, `--no-true-res`; own wrapper
  figures/archive/isaac2015/fig_spectral/spectral_old_fig.tex (the shared spectral_fig.tex stays the mock for h1exp).
- F2: strong_scaling_prod (R10 pass 1, 2-64 nodes); fixed: panel (c) plotted hd = N + 5 held-out
  probes as N; overlapping log-axis tick labels.
- F6/T3: NEW generator figures/locked/reg_sweep/ (L-curve + maps + cost table; reuses the T1
  parser).  Maps wait for the R5 banks (rsync of alpha_{100,31.6,10}/beta/beta.petsc{,.info}).
  For h1exp, REG_SWEEP_ARGS must be pointed at the cold-start rung directories.
- .gitignore: run.log.<jobid> and *.rank* were not ignored (fixed).
FINDINGS:
1. Warm (R5, continuation) and cold (R2 rep6) runs at alpha = 10 converge (MAPs differ 0.27 dec mean, 4.7 max, >0.1 dec on 26% of nodes) (|g| 1.5e-4 / 5.5e-5)
   to DIFFERENT stationary points of the same objective: J 3110.1 vs 3067.9, misfit 2674 vs 2601.
   Supports the cold-start L-curve for h1exp.
2. BUG (ymir, all versions incl. h1exp 8fc16394): for KSPCG, PETSc's KSPBuildResidual returns the
   recurrence residual (KSPBuildResidual_CG copies work[0]), so the R8 "true residual"
   (ant_spectral.c) and the restrack diagnostic (ant_optimize.c) logged the recurrence residual.
   Dev B's "true residual equals the recurrence residual to 4e-11" check was vacuous.  Fix
   (KSPBuildResidualDefault + work vectors) committed on ymir h1exp (see below); laptop test: true
   residual floors at 1.14e-9 while the recurrence falls to 1.6e-30.
- ymir h1exp b71a8a52 (2026-09-26, Nick approved): the true-residual fix.  Tag C moves to it.
  Laptop binary in arch-opt = b71a8a52 code (8fc16394 binary kept at
  a laptop scratch directory (ant_map_solve.8fc16394)).  For the h1exp R8 figure: the true residual
  floors (1.1e-9 on the laptop test); end each curve at the floor or plot the true residual only
  (decide when fig_spectral is updated).
- 2026-09-26: spectral generator on the new rule (a770845); R6 tight runs -> <pair>_lanczos_tight.
  `--spectral-stop-rule 0|1` (ymir, default 1): the tight type-2 runs (R6a/R7) run to K; run.sh
  passes 0 when INC_RTOL=tight; state.txt records stop_rule; [SPEC-STOP] off; spectra.py accepts
  `off` and now reads the verdict from the first word.  Laptop test: default stops at k=10 as
  before (kappa identical), rule 0 runs to 60, same kappa.  ymir change committed: 7f197cc8.

## 2026-09-26: tag C set; TACC bring-up scripts
Tags `paper-det-C` pushed: ymir-uqice 7f197cc8 (Bitbucket), lgpsf-hessian a5b92b7, lgpsf 9be5af7,
ellipsoid_tree b96414c (the last two unchanged since A; all carry A, B, C).  Bring-up (Nick runs):
1. login node: `bash environment/40_tagC_worktrees_LOGIN_NODE.sh` (worktrees ymir-uqice-C,
   lgpsf-hessian-C; prints tags and `module show suitesparse/7.9.0` -- paste it back)
2. `idev -N 1 -n 48 -m 120`, then `bash environment/41_build_tagC_IDEV.sh 2>&1 | tee $WORK/build_tagC.log`
   and `bash environment/42_ctest_cholmod_tagC_IDEV.sh 2>&1 | tee $WORK/ctest_tagC.log`
   (the MKL-mix test: module CHOLMOD (gf_lp64 + gnu_thread) with ymir's intel_lp64 + sequential)
3. `cd results_h1exp/G0_gate && sbatch gate.slurm` (golden n=4 old config vs tag B's n=4
   fingerprint; CHOLMOD n=4 new config on the ninth mesh vs the laptop run c2_cholmod_n4 in
   a laptop scratch directory (spec/runs/)); then laptop `results_h1exp/common/sync.sh G0_gate`.
If 42 fails: build our own SuiteSparse against mkl_sequential (fallback, not scripted yet).

## 2026-09-26: run waves (Nick) -- H1EXP-PLAN section 5 "RUN WAVES"
waveA (gate + albmap_75 smoke: P1 LGPSF + P2 REG 5 its at one gamma + 192->384 order check),
waveB (albmap_75 sweep, wider range + half-decades; REG subset; albmap_40 memory check),
waveC (R2 x 6 at the adopted gamma, possibly interpolated), waveD (everything else; REG chains
may run long, preliminary REG numbers from the first segments).  P0 (albmap_150) dropped.
Open: the smoke gamma; the project's node-hour budget; whether waveA's smoke jobs self-gate on
the gate verdict (proposed: yes, zero cost).

## Before making this repository public (release checklist item, 2026-09-26)
History was rewritten on 2026-09-26 (05a4bad + ca6ec37 -> 8d337d5) to remove non-public account
information.  Before the repo goes public, ask GitHub Support to purge unreachable commits and
cached views (GitHub's "removing sensitive data" procedure), and search the full history once
more for account details.
- Laptop gates on the final tag C binary (2026-09-26): golden n = 1 REPRO OK against
  n1_reference_2026-09-22 (every number bitwise; strict diff = fit wall times, the two new
  end-of-run summary lines, the wrapper's RSS line); CHOLMOD reference (ninth, n = 4, 3 its)
  done, self-checks exact.  References for G0: results_h1exp/G0_gate/golden_tagB_n4.fp and
  cholmod_laptop_n4.ref.  Smoke gamma 1e-2 decided (WAVES-PLAN).
- 2026-09-26: wave A scripted (WAVES-PLAN decisions 1-11 all settled): results_h1exp/waveA.sh
  submits G0_gate (automatic verdict.txt: hard = golden `final` line + CHOLMOD done / [CONFIG] /
  R-consistency < 1e-12; the full n=4 fingerprint reported only, since at n=4 the path varies:
  the laptop's own tag C n=4 run has the same final line but a different full fingerprint) and
  A1_smoke_lgpsf / A2_smoke_reg (gamma 1e-2, self-gated via NEWTON_GATE).  P0 removed.
  Tested: verdict criteria on laptop logs; the generated self-gate in all four states (PASS 0,
  FAIL exit 3, RUNNING / missing run).  Not testable off TACC: env.sh (modules), sbatch.
- 2026-09-26 TACC bring-up (Nick): 40 OK (all four checkouts on paper-det-C; suitesparse module
  TACC_SUITESPARSE_DIR/_LIB = /home1/apps/gcc13/impi21/suitesparse/7.9.0{,/lib64}); 41 OK (tag C
  strings present, ONE libcholmod, libHYPRE; both MKL variants loaded: intel_lp64+sequential first,
  CHOLMOD's gf_lp64+gnu_thread+libgomp after; binary sha256 818cef61...b6078); 42 OK after the
  ScaLAPACK fix (MKL scalapack, as ymir): test_prior_cholmod n=1/2/4 passed with CHOLMOD 5.3.1
  and the production library mix.  Next: DRY=1 then bash results_h1exp/waveA.sh.
- 2026-09-26 wave A SUBMITTED (Nick): gate 3538879 died in 1 s (the raw .libs binary cannot load
  libymir.so without LD_LIBRARY_PATH; fixed 9c98aac: the libtool wrapper ./ant_map_solve), gate
  resubmitted 3538885 (running); A1 3538880, A2 3538881 pending (they read verdict.txt at start).
- Wave B scripted meanwhile: B1_sweep (10 jobs, 48 h each; 1e-2 = A1, Nick to confirm),
  B2_memcheck_albmap40 (flags verified on the laptop ninth mesh: one build, hd = N + 5, Done),
  waveB.sh.  Submit only after read-out A.
- 2026-09-26 G0 gate on TACC (job 3538885): first verdict FAIL only because the reference
  golden_tagB_n4.fp was gitignored (*.fp) and never reached TACC; fixed (e588ac6, verdict.sh),
  re-evaluated by hand on the login node: PASS.  Read-out (synced): golden n=4 vs tag B laptop n=4 --
  same 12 its / 112 CG / builds / kept 739/1807/2158, costs to 6-7 digits, Krylov 22517 vs 22514;
  CHOLMOD ninth n=4 vs laptop -- R-consistency 2.85e-16 (2.84e-16), identical initial cost and factor
  (nnz(L) 136271), kept 219 and qcE 0.1817 both; the fitted B differs slightly across machines (nnz
  370005 vs 370123, fallback 169 vs 170), so the inexact Newton path drifts: accepted costs agree to
  0.04-0.14% after 3 its.  Gate verified.  A1 3538880 / A2 3538881 pending, will read PASS.
- sync.sh (results_h1exp) now uses LGA_H1EXP_REMOTE_ROOT (an exported LGA_REMOTE_ROOT pointed it at
  results/).
- 2026-09-26: ALL wave scripts written and stub-tested (40 generated job bodies valid; R3 restart
  logic tested in 4 cases; waveD preflight tested): waveC.sh (R2 x 6, R3 self-restarting chain,
  40 R6b), waveD.sh (I3, R4, R6a, R6b adopted, R7 full-only 16 nodes x 2 segs, R8 + physical RHS,
  R9, R10, I7) with common/map.env (set at read-out C) and common/oneshot.sh; B3_coords added to
  wave B (mesh coordinates for the MAP transfer).  R9's kappa uses the SPECTRAL-PLAN rule (cap 200)
  rather than T5's "60-step Lanczos"; the albmap_75 column of T5 reuses R4c and R6b.
- 2026-09-26 script review (independent agent; every flag verified against ymir's registrations,
  regexes against real logs): FIXED (1) verdict.sh as a child of gate.slurm lacked lga_check_config
  -> the gate would always FAIL (now sourced; the current verdict.txt PASS, written by hand, is
  unaffected, so A1/A2 are fine); (2) I7's ';'-joined points split the command line (quoted);
  (3) DRY waveC aborted after R3 (if, not &&); (4) env.sh's EXIT trap replaced the gate's FAIL trap
  (re-installed after sourcing); (5) waveC now refuses an unconverged sweep MAP; (6) R6b jobs 12 h
  walltime (R6B_WALL); (7) SKIP_SUBMITTED=1 resumes a partly submitted wave.  DEFERRED until A1/A2
  have started (they source env.sh): (8) lga_ini / memview writes via temp + mv (submit-time race).
- 2026-09-28 read-out A (in progress): A1 converged (34 its, 12.8 h, rel_g 1.3e-5), MAP within a
  reasonable regularization range (Nick, by eye; plots in the session scratch a1plots/); every GLR
  build saturated the 8200 sketch -> wave A2 = A3_glr_rank (20k/4 nodes production timing+memory;
  40k/16 nodes 2D grid for the actual rank), skx-dev.  A2 (REG) read-out still to do.
- 2026-09-28 A2 read-out: 5 REG iterations in 1.9 h; CG 33/10/11/25/23 (transient phase, loose
  forcing), 51-63 s per CG iteration (the Hessian apply dominates), inner REG solves ~55 its each,
  no failed solve of any kind (204 incremental, all REG-inner).  Decision (Nick): R3 is limited by
  TIME, two chained 48 h segments (96 h), not by iterations (defaults SEGMENTS=2, TOTAL_ITERS=60).
- 2026-09-28 A3: cache20000_n04 (job 3544760) OUT OF MEMORY in the GLR build's first blocked
  CHOLMOD solve: lgpsf-hessian's lgh_chol_block_op holds 4 whole-block buffers per rank (n_p*ell +
  3 * n*ell/P; 1.38 GB/rank at ell 20200 on 192 ranks) on top of the GLR slabs -> ~5 GB/rank.
  Proposed fix (awaiting Nick): tile the blocked op over column chunks (bitwise identical).
  cache40000_n16 (job 3544761) never ran ymir: env.sh's module load failed 5 times (the job inherited
  a submitting shell whose toolchain was swapped; module purge did not repair it).  Fixed: every
  attempt starts with `module reset`; lga_ini / memview writes atomic (temp + mv).
- 2026-09-28 A3 cache40000_n16 (resubmitted after the module fix): RANK at gamma 1e-2 = 15,229
  (kept / ell 40200, next = 1.000: the spectrum crosses the cut there).  lambda_8200 = 3.2 (A1's
  cap dropped ~23% of sum log(1+lambda)); #lambda > 10 = 4261, > 100 = 1006.  F ~ 1/gamma, so the
  rank at gamma = #lambda(1e-2) > gamma/1e-2: ~1000 at 1e0, ~4300 at 1e-1, beyond the dump below
  1e-3 (the sweep's small-gamma end will be cap-limited whatever the cap).  Cost at ell 40200 on 768
  ranks (2D grid): build 1764 s (engine 1477: F 917, dense 558), 2.85 GB/rank max (~109 GB/node);
  preconditioner apply 0.23 s vs Hessian apply 45 s.
- lgpsf-hessian 34c07bc (main, not tagged): CHOLMOD blocked solves in column tiles (the 20k OOM);
  test_prior_cholmod passes n=1/2/4, default and forced tiles (agreement to 1e-12, not shown bitwise).
- PENDING DECISIONS (Nick): production cap (proposed 16000 -> ell 16200) and nodes (proposed 8: 4
  nodes would be ~168 GB/node even tiled); R9 nodes scaled (40: ~24, 50: ~16); R10 range (at the
  production cap N >= 8 only; proposal N = 8..64, + 128 if allowed); new tag (tiling) -> rebuild,
  re-gate; B2 memcheck at the chosen cap and scaled nodes.
