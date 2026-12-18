#!/bin/bash
# 58_ctest_rowfit_IDEV.sh -- lgpsf-hessian's tests at the ROW-FIT REDESIGN heads (environment/56-57; 2026-10-09):
# the fit test (test_fit: the ladder, the per-guess ladder, k_step, the a-priori centre's guard, bitwise reruns),
# the CHOLMOD prior test, the GLR test and the balance test, each at n = 1, 2, 4, built on TACC with the SuiteSparse
# MODULE and ymir's MKL variant, i.e. the same library mix as ant_map_solve.  Script 55 with the worktrees changed.
# Run INSIDE an idev session (the one of 57 is fine):
#     bash $WORK/lgpsf-antarctica/environment/58_ctest_rowfit_IDEV.sh 2>&1 | tee $WORK/ctest_rowfit.log
set -e
set -x
module load gcc/13.2.0 impi/21.9 mkl eigen/3.4.0 netcdf gsl autotools/1.4 cmake/3.31.9 suitesparse/7.9.0
module unload metis 2>/dev/null || true
export OMP_NUM_THREADS=1 MKL_NUM_THREADS=1       # as every job (env.sh)
SS="${TACC_SUITESPARSE_DIR:-${TACC_SUITESPARSE_LIB:+$(dirname "$TACC_SUITESPARSE_LIB")}}"
[ -n "$SS" ] || { set +x; echo "ERROR: no TACC_SUITESPARSE_DIR / _LIB: paste 'module show suitesparse/7.9.0'" >&2; exit 1; }
LGH="$WORK/lgpsf-hessian-R"      # the 2026-10-09 head
BD="$LGH/build-tacc-cholmod-R"   # against lgpsf-R
export PKG_CONFIG_PATH="$WORK/petsc/arch-stampede3-opt/lib/pkgconfig:$PKG_CONFIG_PATH"
export LD_LIBRARY_PATH="$WORK/petsc/arch-stampede3-opt/lib:$LD_LIBRARY_PATH"
cmake -S "$LGH" -B "$BD" -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_C_COMPILER=mpicc -DCMAKE_CXX_COMPILER=mpicxx \
  -DMPIEXEC_EXECUTABLE="$(command -v mpiexec)" \
  -DCHOLMOD_ROOT="$SS" -DBLA_VENDOR=Intel10_64lp_seq \
  -DLGH_SCALAPACK_LIBRARY="$TACC_MKL_LIB/libmkl_scalapack_lp64.so;$TACC_MKL_LIB/libmkl_blacs_intelmpi_lp64.so" \
  -DLGH_FETCH_LGPSF=ON -DFETCHCONTENT_SOURCE_DIR_LGPSF="$WORK/lgpsf-R" \
  -DFETCHCONTENT_SOURCE_DIR_ELLIPSOID_TREE="$WORK/ellipsoid_tree" \
  -DCMAKE_PREFIX_PATH="$TACC_EIGEN_DIR"          # Eigen for lgpsf (the module's prefix)
# the configure output above must say "lgpsf-hessian: CHOLMOD prior ON"
cmake --build "$BD" -j 2 --target test_fit test_prior_cholmod test_glr test_balance
set +x
echo "--- test_prior_cholmod links:"; ldd "$(find "$BD" -name test_prior_cholmod -type f | head -1)" | grep -iE "cholmod|mkl|blas|lapack|omp"
ctest --test-dir "$BD" -R "fit_n|prior_cholmod|glr_n|balance_n" --output-on-failure
echo "ctest done (expect 100% tests passed, 12 tests: fit, prior_cholmod, glr and balance at n1 / n2 / n4)"
