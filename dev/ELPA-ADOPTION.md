# ELPA is the GLR's eigensolver: what changed, why, and what the next tag of record must do

For the agent cutting the next binary of record (the regularization shift delta and the wall-time rebuild strategy are being
changed in another context; every run will be redone on that tag).  Written 2026-10-19 by the session that diagnosed the
gamma 1e-3 `DIVERGED_INDEFINITE_PC` and built the ELPA backend.  Everything below is on pushed branches; the laptop validation
of the pure ELPA change is at the end.

## 1. In one paragraph

The gamma 1e-3 run's `DIVERGED_INDEFINITE_PC` (every long CG solve dying at 11-13 iterations) was MKL 2024.0's `pdsyevd`:
on 1152 ranks it returns eigenvectors that are NOT orthonormal once n >= 32000 (5.5e-2 at 32000, 1.95e-2 at 48000; clean at
4000-16000), which is exactly where its proprietary two-stage reduction takes over (n >= 650 sqrt(P)).  The kept basis
U = Q V inherits the defect (Q is orthonormal to 1e-16 at every block), the preconditioner Phi = f_c I + U (F - f_c I) U^T
acquires a negative direction, and CG's r'Br changes sign.  oneMKL 2025.1 has the same defect.  ELPA 2026.02.002 on the
same T returns V orthonormal to 2.5e-13, U to 2e-13, and the same solve converges in 53 iterations.  ELPA is therefore the
default eigensolver wherever lgpsf-hessian is built with it; MKL's pdsyevd stays available as `--glr-eigsolver 0`.
Record: the maintainer's notes (not public), `H1EXP-HANDOFF.md`
START HERE 2026-10-19.

## 2. The evidence (two TACC jobs, iterate 77 of B1_sweep/g1e-3 replayed, 24 nodes, nb 64, the run's forcing, solves at rtol 0.02)

| | J1 (3611326): MKL pdsyevd, 1 x 1152 | ELPA arm (3614147): ELPA two-stage, 32 x 36 |
|---|---|---|
| build | kept 43868 / 48000, raw spectrum [-415, 1.76e8], 1403 negative | identical |
| V, max abs(v'v - 1) at 32000 / 48000 | 5.5e-2 / 1.95e-2 | 1.6e-13 / 2.5e-13 |
| U'U - I over the kept basis, diag / off | 1.9e-2 / 1.9e-2 | 2.2e-13 / 4.2e-14 |
| Q (10 BCGS2 calls) | 1e-16 | 1e-16 |
| solve at rtol 0.02 | DIVERGED_INDEFINITE_PC at its 11, apply 11 negative | CONVERGED_RTOL at its 53, 0 negative |
| dense phase per rung, s (4k/8k/16k/32k/48k) | 13.8 / 22.0 / 78.7 / 310.7 / 519.6 = 945 | 12.1 / 36.4 / 79.9 / 450.3 / 500.7 = 1080 |
| memory after the build | anon 2.09 GB/rank, node 74 GB, hwm 4.48 GB | identical (hwm 4.26) |

Directories: `results_h1exp/R11_rowfit/g1e-3_it77_orth_probe_V4_nb64_cap0.02` and `..._elpa_probe_V4_nb64_cap0.02_eig2`;
`bash R11_rowfit/orth_verdict.sh <dir>` prints the verdict.

## 3. What changed, per repository

**lgpsf-hessian** (`main` = cf58071, fast-forwarded from `probe-eigsolver` 2026-10-19: c91f7c4 the eigsolver option and the diagnostics, 311d24b the ELPA backend, 5c31642 no ELPA debug prints, cf58071 ELPA the default):
- `opts.eigsolver`: 0 = ScaLAPACK `pdsyevd` (the old path, verbatim), 1 = `pdsyev` (an A/B control), 2 = ELPA.  DEFAULT 2
  when the library is built with `LGH_WITH_ELPA`, 0 otherwise.  `opts.elpa_solver`: 2 = ELPA two-stage (default), 1 = one-stage.
- `opts.grid2d`: -1 (DEFAULT) = automatic -- the near-square BLACS grid for ELPA (the largest divisor of P at most sqrt(P):
  32 x 36 at 1152 ranks), 1 x P for pdsyevd / pdsyev (bitwise the old behaviour); 0 / 1 force 1 x P / near-square.
- ELPA runs on the same block-cyclic T (a copy: ELPA destroys its input; one more local T block per rank, 16 MB at 48000 on
  1152 ranks), V comes back in Vloc's layout, eigenvalues ascending and replicated.  ELPA REFUSES a process row or column that
  owns no block of T, so when the grid has such rows or columns (1 x P with P > ell / nb, or a very large near-square grid at
  the first rung) ELPA runs on the sub-communicator of the owning ranks and the idle ranks take the eigenvalues by a broadcast.
  On 24 nodes with nb 64 every rung from 4000 up has no idle rank on 32 x 36.  At 96 nodes (4608 ranks, 64 x 72) the first rung
  (63 block columns) would use the fallback, which is tested at small scale only (test_glr, 1 x 4 and 1 x 8).
- nb (`--glrd-block`) must be a power of two for ELPA (64 is); validated at setup.
- `opts.diag_orth` (per-block Q checks and V's orthogonality after every eigensolve, `[GLR-DIAG]`), the report's Gershgorin
  fields `gersh_*` (not printed by ymir).  ELPA's own `debug` option is NOT set (it printed ~1e5 benign lines at scale).
- CMake: `-DLGH_WITH_ELPA=ON` with `ELPA_ROOT=<prefix>` (or pkg-config `elpa` / `elpa-2026.02.002`); the target carries the
  `LGH_WITH_ELPA` definition, the ELPA include directory and `-lelpa`.  ymir's hand-written make line gets them explicitly
  (below).  `docs/architecture.md` has the paragraph.
- Tests: `test_glr` compares ELPA (two-stage and one-stage) against an explicit pdsyevd build (kept count, spectrum 1e-10,
  solve 1e-8), an extension 30 -> 40 under ELPA, and the sub-communicator path; PASS at n = 1, 2, 4, 8 with ELPA, and the
  non-ELPA build still passes (default 0).

**ymir-uqice** (`h1exp`, `example/antarctica` only):
- 9470ee09: a restart with `--forcing-g0` solves its iteration 0 at the forcing's tolerance (before: always `--cg-rtol-init`).
- 9ecacc5a: `--glr-eigsolver 0|1|2`; `--glrd-grid2d` default -1 (the library's automatic grid); `[CONFIG]` prints
  `glr-eigsolver=`.  8674d44f: the default, `ANT_GLR_EIGSOLVER_DEFAULT` = 2 under `-DLGH_WITH_ELPA`, 0 otherwise (ant_prec_pencil.c).
  h1exp = 8674d44f (pushed).
- Also on the branch, unrelated to ELPA: 5f2b3687 + b9e07aa3 fix the months-old `Memory balance (ymir)` abort at
  `ymir_finalize` (five leaked vectors in ant_map_solve, a scratch matrix in ymir_stiffness); runs now exit 0.
  Record: the maintainer's notes (not public).

**lgpsf-antarctica**:
- `environment/74_elpa_build_IDEV.sh`: ELPA 2026.02.002 on Stampede3 -- `fetch` on the login node (tarball sha256-verified),
  `build` on a Skylake idev node (AVX-512 kernels; gcc 13.2.0 + impi 21.9 + MKL 2024.0 sequential as the BLAS/LAPACK/ScaLAPACK
  backend; `--disable-openmp`).  DONE 2026-10-19: `$WORK/elpa-install` (lib/libelpa.so, include/elpa-2026.02.002, lib/pkgconfig/
  elpa.pc); ELPA's own validation on 48 ranks orthonormal to 2.7e-14; `elpa2_print_kernels` lists AVX512_BLOCK2/4/6.
  REBUILD IT (same script) if the toolchain of the tag changes (another gcc, MPI or MKL).
- `environment/archive/75_elpaN_worktrees_LOGIN_NODE.sh`, `76_build_elpaN_IDEV.sh`: the diag-elpa-N worktrees and build = script 73 plus
  `-DLGH_WITH_ELPA -I$ELPA/include/elpa-2026.02.002` in `LGPSF_BRIDGE_CPPFLAGS` and `-L$ELPA/lib -Wl,-rpath,$ELPA/lib -lelpa` at
  the front of `LIBS`; the string check requires `glr-eigsolver=` and `elpa_eigenvectors`; the ldd check lists libelpa.
  76 also falls back on the environment/59 module snapshot when a node's Lmod tree refuses the chain (c454-001, four times).
- `results_h1exp/R11_rowfit/run.sh` probe mode: `EIG=0|1|2` (`--glr-eigsolver`, asserted in `[CONFIG]`), `CAP=` (the solves'
  rtol), the run's `--optim-rtol 1e-5`; `elpa_ab.sh` (the ELPA arm), `orth_verdict.sh <dir>` (reads pdsyevd / pdsyev / elpa
  lines).

## 4. Checklist for the next tag of record

1. Build lgpsf-hessian's consumers with ELPA: in the antarctica make line add `-DLGH_WITH_ELPA -I$WORK/elpa-install/include/
   elpa-2026.02.002` to `LGPSF_BRIDGE_CPPFLAGS` and `-L$WORK/elpa-install/lib -Wl,-rpath,$WORK/elpa-install/lib -lelpa` to `LIBS`
   (environment/76 is the template; copy its ELPA block and its string / ldd checks into the tag's build script).  Without
   these the binary silently defaults to pdsyevd (`[CONFIG] glr-eigsolver=0`): make the build script refuse a binary whose
   strings lack `elpa_eigenvectors`.
2. No flag changes: ELPA is the default (`glr-eigsolver=2` in `[CONFIG]`; `common/flags.sh` needs nothing).  Keep
   `--glrd-block 64`.  `lga_require_flags glr-eigsolver` in the job scripts if you want the assertion at job start.
3. The gate G0: the golden final line WILL move at rounding level (a different eigensolver on a different grid gives a
   different V and a different Newton path at n = 4); judge the cost at 1e-5 as on 2026-10-13 and record the new fingerprint
   as the reference.  The CHOLMOD gate's kept rank and ladder banner are unchanged.
4. `env_check.txt` will list libelpa; the one-BLAS-family rule is unaffected (ELPA links the same MKL).
5. Expect the dense phase of a 48k build to cost about +14% (945 -> 1080 s on 24 nodes over the whole ladder); nothing else
   in the build, the apply or the memory changes.

## 5. Interactions with the other changes

- The prior's shift delta (1e-8 -> about half the smallest nonzero eigenvalue, ~2e-7): delta sets lam_max of the GLR spectrum
  (1.76e8 at 1e-8); a larger delta lowers lam_max and widens the positivity margin c / lam_max.  That was an amplifier, not the
  cause; the cause is fixed independently of delta.  The eigensolver sees a different T but nothing in the ELPA path depends
  on delta.
- The wall-time rebuild strategy: the eigensolve is part of the build cost it measures; use the ELPA numbers above, not J1's.
- The diagnostics `--glr-diag-orth 1` and `--pencil-basis-check` stay available for any future suspicion; a kept-basis
  defect above 1e-10 in `[GLR-BASIS]` is a bug, with ELPA as with pdsyevd.

## 6. Validation of the pure ELPA change (2026-10-19; maintainer's notes, not public)

The binary: ymir h1exp 8674d44f + lgpsf-hessian cf58071 built with ELPA (the laptop's `arch-opt`); every option as in the
tag J references of 2026-10-13 (made with pdsyevd; ymir's finalize fix in between
changed no numbers), only the eigensolver differs (`[CONFIG] glr-eigsolver=2`, the automatic 2 x 2 grid at n = 4).

| gate | tag J (pdsyevd) | ELPA default | verdict |
|---|---|---|---|
| 1. golden PIG 2457, n = 4, 12 Newton its | final cost 7.691326 (misfit 1.058458, regul. 6.632868); 112 PC / 22572 Krylov / 200 CG | final line IDENTICAL; 112 / 22573 / 200; per-iteration costs differ in the 6th digit at iterations 3-7; every GLR build's kept rank and lam_max identical | PASS (rounding level, as expected at n = 4) |
| 2. CHOLMOD ninth mesh, gamma 1e-2, 3 its | kept 222 / 4000; six cost values; 3 solves (1, 2, 1 its) | identical to the printed digits | PASS |
| 3. ninth mesh end to end (V4, gamma 1e-2, to rtol 1e-5) | 15 Newton its, final 5.175624e+01 (misfit 4.103473e+01, regul. 1.072151e+01); builds kept 222 / 688 / 636 | identical | PASS |

Library: `test_glr` PASS at n = 1, 2, 4, 8 with ELPA (ELPA two-stage and one-stage against an explicit pdsyevd build: kept,
spectrum 1e-10, solve 1e-8; the extension; the sub-communicator path; the default asserted = 2) and n = 2 without ELPA
(the AddressSanitizer build, default asserted = 0); `test_deflate`, `test_balance`, `test_prior_cholmod` PASS.  GitHub CI
green on main 7b81e91 (it had been red since 2026-10-09 on a stale lgpsf pin, unrelated to ELPA; fixed the same day).
At scale: the ELPA arm of section 2 (24 nodes, 48000 columns).  Not exercised anywhere: the sub-communicator fallback at
scale (it needs a grid with idle rows or columns, i.e. more than ~1152 ranks at the 4000 rung with nb 64).
