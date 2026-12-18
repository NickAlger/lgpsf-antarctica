#!/bin/bash
# 55_ctest_tagG_IDEV.sh -- lgpsf-hessian's CHOLMOD prior test (test_prior_cholmod: both modes, the
# Z / Z^T guard, the blocked-solve tiling and its breakdown counters) and the GLR test (test_glr:
# both backends vs a dense oracle, extend (the panelled border of tag F; tag G changes lgpsf's SVD, which these tests exercise through the fit), the adaptive sketch, the build-time breakdown counts),
# and the balance test (test_balance: the split against brute force, the layout moves bitwise, the
# four matvec modes agree), each at n = 1, 2, 4,
# built on TACC with the SuiteSparse MODULE and ymir's MKL variant (intel_lp64 + sequential),
# i.e. the same library mix as ant_map_solve (the module's CHOLMOD itself links MKL gf_lp64 +
# gnu_thread).  Run INSIDE an idev session (same one as 54 is fine):
#     bash $WORK/lgpsf-antarctica/environment/55_ctest_tagG_IDEV.sh 2>&1 | tee $WORK/ctest_tagG.log
# ScaLAPACK: MKL's (as ymir links it), so the test also runs its ScaLAPACK-backend guard
# (2026-09-26: the default search looks only for a PETSc-built libscalapack).
# Only these three test targets are built (-j2; the full suite is Eigen-heavy and not needed here).
# If it fails, the fallback (H1EXP handoff) is our own SuiteSparse build against mkl_sequential.
set -e
set -x
module load gcc/13.2.0 impi/21.9 mkl eigen/3.4.0 netcdf gsl autotools/1.4 cmake/3.31.9 suitesparse/7.9.0
module unload metis 2>/dev/null || true
export OMP_NUM_THREADS=1 MKL_NUM_THREADS=1       # as every job (env.sh)
SS="${TACC_SUITESPARSE_DIR:-${TACC_SUITESPARSE_LIB:+$(dirname "$TACC_SUITESPARSE_LIB")}}"
[ -n "$SS" ] || { set +x; echo "ERROR: no TACC_SUITESPARSE_DIR / _LIB: paste 'module show suitesparse/7.9.0'" >&2; exit 1; }
LGH="$WORK/lgpsf-hessian-F"      # unchanged since tag F
BD="$LGH/build-tacc-cholmod-G"   # against lgpsf-G (the SVD helper)
export PKG_CONFIG_PATH="$WORK/petsc/arch-stampede3-opt/lib/pkgconfig:$PKG_CONFIG_PATH"
export LD_LIBRARY_PATH="$WORK/petsc/arch-stampede3-opt/lib:$LD_LIBRARY_PATH"
cmake -S "$LGH" -B "$BD" -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_C_COMPILER=mpicc -DCMAKE_CXX_COMPILER=mpicxx \
  -DMPIEXEC_EXECUTABLE="$(command -v mpiexec)" \
  -DCHOLMOD_ROOT="$SS" -DBLA_VENDOR=Intel10_64lp_seq \
  -DLGH_SCALAPACK_LIBRARY="$TACC_MKL_LIB/libmkl_scalapack_lp64.so;$TACC_MKL_LIB/libmkl_blacs_intelmpi_lp64.so" \
  -DLGH_FETCH_LGPSF=ON -DFETCHCONTENT_SOURCE_DIR_LGPSF="$WORK/lgpsf-G" \
  -DFETCHCONTENT_SOURCE_DIR_ELLIPSOID_TREE="$WORK/ellipsoid_tree" \
  -DCMAKE_PREFIX_PATH="$TACC_EIGEN_DIR"          # Eigen for lgpsf (the module's prefix)
# the configure output above must say "lgpsf-hessian: CHOLMOD prior ON"
cmake --build "$BD" -j 2 --target test_prior_cholmod test_glr test_balance
set +x
echo "--- test_prior_cholmod links:"; ldd "$(find "$BD" -name test_prior_cholmod -type f | head -1)" | grep -iE "cholmod|mkl|blas|lapack|omp"
ctest --test-dir "$BD" -R "prior_cholmod|glr_n|balance_n" --output-on-failure
echo "ctest done (expect 100% tests passed, 9 tests: prior_cholmod, glr and balance at n1 / n2 / n4)"
