# pdsyevd_orth -- a standalone reproducer for the oneMKL ScaLAPACK pdsyevd orthogonality defect

**STATUS (2026-10-19): PARKED until the campaign and the paper are done (Nick).**  Everything is ready and untouched since:
the program (laptop-smoked against MKL 2024.0 at n 2000 on 4 ranks, every variant clean), `build.sh`, `job.slurm`, `submit.sh`,
`runs_N4.txt`, and the draft report below.  To resume: `git pull`, `bash build.sh` on the login node, `export ACCOUNT=...`,
`bash submit.sh` (24 nodes, 2.5 h) and / or `NODES=4 bash submit.sh`; sync `runs/`; fill the report's item 4 with the SUMMARY
lines; post it on the Intel Community oneMKL forum.  Context: `dev/H1EXP-HANDOFF.md` (2026-10-19).

**The defect (2026-10-19, Stampede3, oneMKL 2024.0 and 2025.1, gcc 13.2.0, Intel MPI 2021.9, LP64):** on a 1 x 1152 BLACS
grid (24 Skylake nodes, 48 ranks each) with block size 64, `pdsyevd` (jobz V, uplo L, workspace from the query plus the
documented padding) returned an eigenvector matrix V that is NOT orthonormal once n >= 32000, while every smaller size was fine:

| n | max abs(v_j^T v_j - 1) | abs(V V^T x - x) / abs(x), random x |
|---|---|---|
| 4000 / 8000 / 16000 | 1.4e-14 / 2.9e-14 / 5.5e-14 | ~1e-14 |
| 32000 | 5.5e-2 (column at eigenvalue 2.9) | 0.235 |
| 48000 | 1.95e-2 (column at eigenvalue 1.5) | 0.132 |

The boundary is where MKL's pdsyevd switches from the classic tridiagonalization to its two-stage band reduction
(dispatch condition n >= 650 sqrt(P): 22,062 at P = 1152).  The defective columns sit at the low end of the spectrum.  The
same matrix given to ELPA 2026.02.002 (two-stage, 32 x 36 grid): max abs(v_j^T v_j - 1) = 2.5e-13.  The matrices were the
48000 x 48000 compressions T = Q^T F Q of an ice-sheet Hessian (eigenvalues from -415 to 1.76e8, a dense cluster around 1,
3% negative); the defect made the preconditioner built from V indefinite and CG fail, which is how it was found
(the two TACC jobs in
`results_h1exp/R11_rowfit/g1e-3_it77_{orth,elpa}_probe_*`).  Earlier on the same path: a transient SIGSEGV inside
`pdsbrdb` (2026-10-04), and valgrind on a laptop reporting `pdsbrdb_back` reading the word before IWORK.

**What this directory is for:** a program Intel (or anyone) can run that builds a synthetic symmetric matrix with the same
spectrum shape, distributed, calls pdsyevd in the same way, and measures V's orthonormality, the eigenvalue error against
the exact spectrum and the residual -- without the application.  Whether the synthetic matrix reproduces the defect is the
first thing to find out (the laptop could not reach the two-stage regime at a large process count).

## Files

- `pdsyevd_orth.c` -- the program (header comment = the manual).  Modes: A (default) T = W diag(lam) W^T with a random
  orthogonal W from a distributed QR, exact eigenvalues known; B (`GRADED=1`) a graded diagonal plus scaled noise.
  Knobs by environment: `GRID2D=1`, `SOLVER=v|r` (pdsyev / pdsyevr), `DENSE=f`, `LWPAD=0`, `WORKFILL=...`, `RESID=0`.
- `build.sh` -- builds on the login node against the loaded MKL (`MKLVER=25.1` for the newer module).
- `job.slurm` -- the scan: n = 16000 / 32000 / 48000 in the application's regime, then at 32000 the dense-cluster spectrum,
  the graded matrix, the 2D grid, pdsyev, the bare workspace query, a second seed.  Edit the `RUNS` block to change it.
- `submit.sh` -- `export ACCOUNT=<allocation>; NODES=24 bash submit.sh` (also `NODES=4`: at 192 ranks the two-stage boundary
  is n >= 9,007, so the same sizes test whether a small cluster reproduces it, which is what Intel would need).

## Reading the result

Each run prints `SUMMARY n ... | orth diag <max |v'v-1|> off <max |v_i'v_j|> bad_cols <count> | ... | V orthonormal` or
`V NOT ORTHONORMAL`, plus `ORTH` (the worst columns with their eigenvalues), `EIG` (mode A: the eigenvalue error against the
exact spectrum, 1e-16 relative when healthy) and `RESID`.  The job's `.out` ends with every SUMMARY line.  Healthy is 1e-14
everywhere; the defect is 1e-2 in `orth diag` / `off` with `bad_cols` in the hundreds or thousands at n >= 32000 on 1152
ranks, absent at 16000, absent on the 2D grid, absent with pdsyev if the two-stage path is the culprit.

## The report (draft; fill in the scan's numbers)

Where: the Intel Community forum "Intel oneAPI Math Kernel Library" (public; engineers open internal tickets from there),
and the Intel support ticket portal if a priority-support license is at hand (quote the ticket in the forum post).

Title: ScaLAPACK pdsyevd returns non-orthonormal eigenvectors for n >= 32000 on 1152 MPI ranks (two-stage reduction regime)

Body (the facts; attach `pdsyevd_orth.c`, `build.sh`, the SUMMARY lines and one full log):
1. Environment: oneMKL 2024.0 (sha256 of libmkl_scalapack_lp64.so.2: d96d738c...; the same defect with oneMKL 2025.1),
   LP64, sequential threading layer, BLACS for Intel MPI, Intel MPI 2021.9, gcc 13.2.0, Stampede3 Skylake nodes (48 ranks
   per node), 24 nodes = 1152 ranks, BLACS grid 1 x 1152 (row-major), NB = 64, jobz 'V', uplo 'L', LWORK/LIWORK from the
   workspace query plus the documented requirements of pdsyevd / pdormtr / pdlasrt.
2. Observation: the table above (orthonormal to 1e-14 at n <= 16000; 5.5e-2 at 32000, 1.95e-2 at 48000, random vectors off
   by 13-23% under V V^T; INFO = 0 in every call; the eigenvalues plausible).  The defective columns belong to the smallest
   eigenvalues of a spectrum spanning [-4e2, 2e8] with a dense cluster near 1.
3. The boundary coincides with pdsyevd's internal dispatch to the two-stage band reduction (pdsyrdb / pdsbrdb, n >=
   650 sqrt(P) on the internal (P/d) x d grid); the classic path at smaller n is fine; ELPA on the same matrix is fine.
4. Reproducer: this program; the SUMMARY lines of the scan (which sizes / grids / solvers reproduce).
5. Earlier symptoms on the same path: the transient SIGSEGV in pdsbrdb (one run of ~60), valgrind's invalid read in
   pdsbrdb_back (word before IWORK) at n 4000 on a laptop.
6. Ask: is the two-stage path known to lose orthogonality at this scale, is there a workaround (an environment variable
   or a dispatch threshold), and will a fix land in a release?
