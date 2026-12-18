#!/bin/bash
# 69_build_diagK_IDEV.sh -- configure and build ant_map_solve in the DIAGNOSTIC K worktrees (environment/68; 2026-10-14): the
# ymir-uqice-K tree against lgpsf-hessian-K (the basis check) and the unchanged lgpsf-I / ellipsoid_tree-I trees, with the CHOLMOD
# prior.  Script 67 with the two worktrees renamed and four new strings checked (GLR-BASIS, PC-WATCH, pencil-basis-check,
# pencil-pc-watch).  The binary is NOT one of record (R11_rowfit/run.sh MODE=probe only).
# Run INSIDE an idev session:
#     idev -N 1 -n 48 -m 120
#     bash $WORK/lgpsf-antarctica/environment/69_build_diagK_IDEV.sh 2>&1 | tee $WORK/build_diagK.log
# Checks at the end: the binary knows the tag G strings AND the tag H options (pencil-ladder-table, pencil-apriori-mean,
# pencil-k-step, pencil-tau-assemble, pencil-frame-floor, ...) and the [PENCIL-TABLE] line; one libcholmod; the MKL
# libraries it resolves.  -j2 everywhere (Eigen-heavy TUs).
set -e
set -x
module load gcc/13.2.0 impi/21.9 mkl eigen/3.4.0 netcdf gsl autotools/1.4 cmake/3.31.9 suitesparse/7.9.0
module unload metis 2>/dev/null || true
# (do NOT source results_h1exp/common/env.sh here: it exits while the binary does not exist)

YMIR="$WORK/ymir-uqice-K"      # diag-basis-K: tag J + the two diagnostic knobs
LGH="$WORK/lgpsf-hessian-K"      # diag-basis-K: ae94a7f + lgh_glr_check_basis
# the SuiteSparse prefix: TACC_SUITESPARSE_DIR, else the parent of TACC_SUITESPARSE_LIB
SS="${TACC_SUITESPARSE_DIR:-${TACC_SUITESPARSE_LIB:+$(dirname "$TACC_SUITESPARSE_LIB")}}"
[ -n "$SS" ] || { set +x; echo "ERROR: no TACC_SUITESPARSE_DIR / _LIB: paste 'module show suitesparse/7.9.0'" >&2; exit 1; }
SSINC="$SS/include/suitesparse"; [ -f "$SSINC/cholmod.h" ] || SSINC="$SS/include"
SSLIB="${TACC_SUITESPARSE_LIB:-$SS/lib}"; [ -e "$SSLIB/libcholmod.so" ] || SSLIB="$SS/lib64"
ls "$SSINC/cholmod.h" "$SSLIB/libcholmod.so"

git -C "$YMIR" rev-parse --short=8 HEAD; git -C "$WORK/lgpsf-I" rev-parse --short=8 HEAD; git -C "$LGH" rev-parse --short=8 HEAD   # the diag-basis-K heads of script 68 (ymir, lgpsf-hessian) and lgpsf-I

cd "$YMIR" && ./bootstrap && mkdir -p arch-selfbuilt-petsc && cd arch-selfbuilt-petsc
PETSC_DIR=$WORK/petsc PETSC_ARCH=arch-stampede3-opt ../configure CC=mpicc CXX=mpicxx F77=mpif77 FC=mpif90 \
  CXXFLAGS="-g -O2 -Wall -I$TACC_EIGEN_INC -std=c++17" CFLAGS="-g -O2 -Wall -I$TACC_GSL_INC" \
  BLAS_LIBS="-L$TACC_MKL_LIB -Wl,--start-group -lmkl_intel_lp64 -lmkl_sequential -lmkl_core -Wl,--end-group -lpthread" \
  --enable-mpi --with-petsc=yes --with-netcdf=$TACC_NETCDF_DIR
make -C sc -j2 && make -C p4est -j2 && make -C mangll -j2

PETSC_LIB_DIR="$WORK/petsc/arch-stampede3-opt/lib"
HYPRE_LIB=""; [ -e "$PETSC_LIB_DIR/libHYPRE.so" ] && HYPRE_LIB="-L$PETSC_LIB_DIR -lHYPRE"
make example/antarctica/ant_map_solve -j2 V=0 \
  LGPSF_BRIDGE_CPPFLAGS="-DANTARCTICA_WITH_LGPSF -DANTARCTICA_WITH_SCALAPACK -DLGH_HAVE_CHOLMOD \
    -I$WORK/lgpsf-I/include -I$WORK/ellipsoid_tree-I/include -I$LGH/include -I$SSINC" \
  LIBS="-lmkl_scalapack_lp64 -lmkl_blacs_intelmpi_lp64 $HYPRE_LIB -lgsl -lgslcblas -lm \
    -L$SSLIB -Wl,-rpath,$SSLIB -lcholmod -lsuitesparseconfig \
    -lmkl_intel_lp64 -lmkl_sequential -lmkl_core -lz -lm -L$TACC_NETCDF_LIB -lnetcdf"
set +x

B="$YMIR/arch-selfbuilt-petsc/example/antarctica/.libs/ant_map_solve"
echo "=== checks"
strings "$B" > /tmp/diagK_strings.txt
for s in "[CONFIG]" delta_eff spectral-stop-rule spectral-inc-rtol SPEC-CERT pencil-zsolve basal-heat-flux-scale \
         glr-adapt PENCIL-GLRD-ADAPT PENCIL-GLRD-TIME pencil-save-B pencil-load-B LghGlrZsExch \
         glr-balance glr-matvec-block PENCIL-GLRD-BAL LghGlrBalExch "relative to ||b||" \
         apriori-ratio apriori-fallback pencil-wedge-ellmax "apriori-coef=" \
         pencil-apriori-mean pencil-ladder-per-guess pencil-k-step pencil-tau-assemble pencil-reject-inadmissible pencil-ladder-table pencil-ladder-patience pencil-frame-floor pencil-frame-ceiling "PENCIL-PRIOR" "PENCIL-REJECT" "PENCIL-TABLE" "pencil-k-step=" "pencil-ladder-table=" pencil-qc-fail pencil-chol-shared glr-fixed-ladder "copies per node" "[MEM]" "STATE-FAIL" "armijo-alpha0" "trial rejected" GLR-BASIS PC-WATCH pencil-basis-check pencil-pc-watch; do   # the last four: diag-basis-K; the three before them: tag J
  printf "%-24s %s\n" "$s" "$(grep -cF -- "$s" /tmp/diagK_strings.txt)"     # every count > 0
done
export LD_LIBRARY_PATH="$PETSC_LIB_DIR:$LD_LIBRARY_PATH"
echo "--- libcholmod (expect exactly one line):"; ldd "$B" | grep -i cholmod
echo "--- MKL / BLAS libraries resolved:";        ldd "$B" | grep -iE "mkl|blas|lapack|omp"
[ -n "$HYPRE_LIB" ] && { ldd "$B" | grep -q libHYPRE && echo "libHYPRE: ok" || echo "ERROR: libHYPRE not linked"; }
sha256sum "$B"
echo "build done: $B"
