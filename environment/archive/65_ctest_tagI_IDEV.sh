#!/bin/bash
# 65_ctest_tagI_IDEV.sh -- lgpsf-hessian's tests at TAG I (environment/63-61; 2026-10-11; the same commits as the R11 build, script 58):
# the fit test (test_fit: the ladder, the per-guess ladder, the table, k_step, the a-priori centre, bitwise reruns),
# the CHOLMOD prior test, the GLR test and the balance test, each at n = 1, 2, 4, built on TACC with the SuiteSparse
# MODULE and ymir's MKL variant, i.e. the same library mix as ant_map_solve.  Script 58 with the worktrees renamed.
# Run INSIDE an idev session (the one of 61 is fine):
#     bash $WORK/lgpsf-antarctica/environment/65_ctest_tagI_IDEV.sh 2>&1 | tee $WORK/ctest_tagI.log
set -e
set -x
module load gcc/13.2.0 impi/21.9 mkl eigen/3.4.0 netcdf gsl autotools/1.4 cmake/3.31.9 suitesparse/7.9.0
module unload metis 2>/dev/null || true
export OMP_NUM_THREADS=1 MKL_NUM_THREADS=1       # as every job (env.sh)
SS="${TACC_SUITESPARSE_DIR:-${TACC_SUITESPARSE_LIB:+$(dirname "$TACC_SUITESPARSE_LIB")}}"
[ -n "$SS" ] || { set +x; echo "ERROR: no TACC_SUITESPARSE_DIR / _LIB: paste 'module show suitesparse/7.9.0'" >&2; exit 1; }
LGH="$WORK/lgpsf-hessian-I"      # tag H
BD="$LGH/build-tacc-cholmod-I"   # against lgpsf-I
export PKG_CONFIG_PATH="$WORK/petsc/arch-stampede3-opt/lib/pkgconfig:$PKG_CONFIG_PATH"
export LD_LIBRARY_PATH="$WORK/petsc/arch-stampede3-opt/lib:$LD_LIBRARY_PATH"
cmake -S "$LGH" -B "$BD" -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_C_COMPILER=mpicc -DCMAKE_CXX_COMPILER=mpicxx \
  -DMPIEXEC_EXECUTABLE="$(command -v mpiexec)" \
  -DCHOLMOD_ROOT="$SS" -DBLA_VENDOR=Intel10_64lp_seq \
  -DLGH_SCALAPACK_LIBRARY="$TACC_MKL_LIB/libmkl_scalapack_lp64.so;$TACC_MKL_LIB/libmkl_blacs_intelmpi_lp64.so" \
  -DLGH_FETCH_LGPSF=ON -DFETCHCONTENT_SOURCE_DIR_LGPSF="$WORK/lgpsf-I" \
  -DFETCHCONTENT_SOURCE_DIR_ELLIPSOID_TREE="$WORK/ellipsoid_tree-I" \
  -DCMAKE_PREFIX_PATH="$TACC_EIGEN_DIR"          # Eigen for lgpsf (the module's prefix)
# the configure output above must say "lgpsf-hessian: CHOLMOD prior ON"
cmake --build "$BD" -j 2 --target test_fit test_prior_cholmod test_glr test_balance
set +x
echo "--- test_prior_cholmod links:"; ldd "$(find "$BD" -name test_prior_cholmod -type f | head -1)" | grep -iE "cholmod|mkl|blas|lapack|omp"
ctest --test-dir "$BD" -R "fit_n|prior_cholmod|glr_n|balance_n" --output-on-failure
echo "ctest done (expect 100% tests passed, 12 tests: fit, prior_cholmod, glr and balance at n1 / n2 / n4)"
# tag I (GLR-MEMORY-REDESIGN A4): the shared prior factor at the PRODUCTION SHAPE -- the laptop's MPICH is ch3:sock (no shared
# memory), so the leader + follower path runs here for the first time.  The test builds a 1-copy and a 2-copy prior per run and
# compares both bitwise with the replicated factor; it FORCES the 2-copy prior onto rank halves itself (deterministic on any
# machine), so the socket detection from the cpu topology is first used by the gate's CHOLMOD run, not here.  Expect per run two
# "[LGH-PRIOR-CHOL] factor ... x <1|2> copies per node (shared over <48|24> ranks each, rank slices ..." lines, then
# "PASS test_prior_cholmod" and exit 0; a failed comparison prints "FAIL: ..." (2026-10-12: the first version of this grep hid
# the PASS line; the three runs showed the right copy counts and no FAIL).
echo "=== shared prior factor at 48 ranks: default (1 copy, then 2 forced by the test), rank halves forced, one per node forced"
for e in "" "LGH_CHOL_FORCE_SLICES=2" "LGH_CHOL_FORCE_SLICES=1"; do
  echo "--- ${e:-default}"
  env $e ibrun -n 48 "$BD/tests/test_prior_cholmod" 2>&1 | grep -E "copies per node|PASS|FAIL|PETSC ERROR|Abort|MPI_Abort" | head -8
  echo "    exit ${PIPESTATUS[0]} (expect 0)"
done
