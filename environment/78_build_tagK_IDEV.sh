#!/bin/bash
# 78_build_tagK_IDEV.sh -- configure and build ant_map_solve at TAG K (environment/77; 2026-10-20): script 76 (ELPA linked, -DLGH_WITH_ELPA) with the
# tag K worktrees ymir-uqice-tagK and lgpsf-hessian-tagK and the unchanged
# lgpsf-I / ellipsoid_tree-I trees, with the CHOLMOD prior.  THE BINARY OF RECORD of the redone campaign.  The build REFUSES (exit 1) a
# binary that lacks a required string (an ELPA-less build silently defaults to pdsyevd: dev/ELPA-ADOPTION.md section 4.1).
# Run INSIDE an idev session:
#     idev -N 1 -n 48 -m 120
#     bash $WORK/lgpsf-antarctica/environment/78_build_tagK_IDEV.sh 2>&1 | tee $WORK/build_tagK.log
# Checks at the end: the binary knows the tag G strings AND the tag H options (pencil-ladder-table, pencil-apriori-mean,
# pencil-k-step, pencil-tau-assemble, pencil-frame-floor, ...) and the [PENCIL-TABLE] line; one libcholmod; the MKL
# libraries it resolves.  -j2 everywhere (Eigen-heavy TUs).
set -e
set -x
# The module chain, with env.sh's fallback (2026-10-19: c454-001's Lmod tree refused impi/21.9 and suitesparse/7.9.0 for the
# fourth time, this time under idev): the snapshot of environment/59 is every exported variable the chain sets -- PATH with
# gcc 13.2.0, Intel MPI's wrappers, cmake and autotools; LD_LIBRARY_PATH; the TACC_* / MKLROOT / I_MPI_* variables -- i.e.
# the environment the binaries of record were built and validated in.  A build from it is the same build.
if ! module load gcc/13.2.0 impi/21.9 mkl eigen/3.4.0 netcdf gsl autotools/1.4 cmake/3.31.9 suitesparse/7.9.0; then
  SNAP="$WORK/lgpsf-antarctica/results_h1exp/common/tacc_env_snapshot.sh"
  set +x; echo "module load FAILED on $(hostname): falling back on the recorded environment $SNAP"
  [ -r "$SNAP" ] || { echo "no snapshot: run environment/59_env_snapshot_LOGIN_NODE.sh on the login node, or exit idev and take another node" >&2; exit 1; }
  head -1 "$SNAP"; set -x
  source "$SNAP"
  export LGA_BUILD_ENV="snapshot"
fi
module unload metis 2>/dev/null || true
which mpicc cmake gcc && gcc --version | head -1 && mpicc -show | cut -c1-120   # the toolchain the build will use (expect gcc 13.2.0, Intel MPI 2021.9)
# (do NOT source results_h1exp/common/env.sh here: it exits while the binary does not exist)

YMIR="$WORK/ymir-uqice-tagK"      # paper-det-K (ymir h1exp)
LGH="$WORK/lgpsf-hessian-tagK"      # paper-det-K (lgpsf-hessian main: ELPA the default eigensolver of an ELPA build)
# the SuiteSparse prefix: TACC_SUITESPARSE_DIR, else the parent of TACC_SUITESPARSE_LIB
SS="${TACC_SUITESPARSE_DIR:-${TACC_SUITESPARSE_LIB:+$(dirname "$TACC_SUITESPARSE_LIB")}}"
[ -n "$SS" ] || { set +x; echo "ERROR: no TACC_SUITESPARSE_DIR / _LIB: paste 'module show suitesparse/7.9.0'" >&2; exit 1; }
SSINC="$SS/include/suitesparse"; [ -f "$SSINC/cholmod.h" ] || SSINC="$SS/include"
SSLIB="${TACC_SUITESPARSE_LIB:-$SS/lib}"; [ -e "$SSLIB/libcholmod.so" ] || SSLIB="$SS/lib64"
ls "$SSINC/cholmod.h" "$SSLIB/libcholmod.so"

git -C "$YMIR" rev-parse --short=8 HEAD; git -C "$WORK/lgpsf-I" rev-parse --short=8 HEAD; git -C "$LGH" rev-parse --short=8 HEAD   # the paper-det-K heads of script 77 (ymir, lgpsf-hessian) and lgpsf-I

cd "$YMIR" && ./bootstrap && mkdir -p arch-selfbuilt-petsc && cd arch-selfbuilt-petsc
PETSC_DIR=$WORK/petsc PETSC_ARCH=arch-stampede3-opt ../configure CC=mpicc CXX=mpicxx F77=mpif77 FC=mpif90 \
  CXXFLAGS="-g -O2 -Wall -I$TACC_EIGEN_INC -std=c++17" CFLAGS="-g -O2 -Wall -I$TACC_GSL_INC" \
  BLAS_LIBS="-L$TACC_MKL_LIB -Wl,--start-group -lmkl_intel_lp64 -lmkl_sequential -lmkl_core -Wl,--end-group -lpthread" \
  --enable-mpi --with-petsc=yes --with-netcdf=$TACC_NETCDF_DIR
make -C sc -j2 && make -C p4est -j2 && make -C mangll -j2

ELPA="$WORK/elpa-install"; ELPAINC="$(ls -d $ELPA/include/elpa-* 2>/dev/null | head -1)"
[ -n "$ELPAINC" ] && [ -f "$ELPAINC/elpa/elpa.h" ] && [ -e "$ELPA/lib/libelpa.so" ] || { set +x; echo "ERROR: no ELPA at $ELPA: run environment/74_elpa_build_IDEV.sh first" >&2; exit 1; }
PETSC_LIB_DIR="$WORK/petsc/arch-stampede3-opt/lib"
HYPRE_LIB=""; [ -e "$PETSC_LIB_DIR/libHYPRE.so" ] && HYPRE_LIB="-L$PETSC_LIB_DIR -lHYPRE"
make example/antarctica/ant_map_solve -j2 V=0 \
  LGPSF_BRIDGE_CPPFLAGS="-DANTARCTICA_WITH_LGPSF -DANTARCTICA_WITH_SCALAPACK -DLGH_HAVE_CHOLMOD -DLGH_WITH_ELPA \
    -I$WORK/lgpsf-I/include -I$WORK/ellipsoid_tree-I/include -I$LGH/include -I$SSINC -I$ELPAINC" \
  LIBS="-L$ELPA/lib -Wl,-rpath,$ELPA/lib -lelpa -lmkl_scalapack_lp64 -lmkl_blacs_intelmpi_lp64 $HYPRE_LIB -lgsl -lgslcblas -lm \
    -L$SSLIB -Wl,-rpath,$SSLIB -lcholmod -lsuitesparseconfig \
    -lmkl_intel_lp64 -lmkl_sequential -lmkl_core -lz -lm -L$TACC_NETCDF_LIB -lnetcdf"
set +x

B="$YMIR/arch-selfbuilt-petsc/example/antarctica/.libs/ant_map_solve"
echo "=== checks"
strings "$B" > /tmp/tagK_strings.txt
miss=""
for s in "[CONFIG]" delta_eff spectral-stop-rule spectral-inc-rtol SPEC-CERT pencil-zsolve basal-heat-flux-scale \
         glr-adapt PENCIL-GLRD-ADAPT PENCIL-GLRD-TIME pencil-save-B pencil-load-B LghGlrZsExch \
         glr-balance glr-matvec-block PENCIL-GLRD-BAL LghGlrBalExch "relative to ||b||" \
         apriori-ratio apriori-fallback pencil-wedge-ellmax "apriori-coef=" \
         pencil-apriori-mean pencil-ladder-per-guess pencil-k-step pencil-tau-assemble pencil-reject-inadmissible pencil-ladder-table pencil-ladder-patience pencil-frame-floor pencil-frame-ceiling "PENCIL-PRIOR" "PENCIL-REJECT" "PENCIL-TABLE" "pencil-k-step=" "pencil-ladder-table=" pencil-qc-fail pencil-chol-shared glr-fixed-ladder "copies per node" "[MEM]" "STATE-FAIL" "armijo-alpha0" "trial rejected" GLR-BASIS PC-WATCH pencil-basis-check pencil-pc-watch glr-extend-deflate glr-check-extend "Q_old^T Q_new" glr-diag-orth GLR-DIAG "lam at the worst columns" glr-eigsolver "glr-eigsolver=" elpa_eigenvectors outer-cg-norm "outer-cg=" rebuild-rule "rebuild-rule=" "[NEWTON] status" "[REBUILD]" "[STAGE]" "[CG] own CG" "stopped at its cap unconverged" "gradient not finite"; do   # the last ten: tag K (the Newton-loop redesign)   # the last three: diag-elpa-N   # the last three: diag-elpa-N; the three before: diag-defl-L; the four before: diag-basis-K; the three before them: tag J
  c=$(grep -cF -- "$s" /tmp/tagK_strings.txt); printf "%-24s %s\n" "$s" "$c"     # every count > 0
  [ "$c" -gt 0 ] || miss="$miss '$s'"
done
[ -z "$miss" ] || { echo "REFUSING the build: the binary lacks$miss (an ELPA-less or pre-tag-K build?)" >&2; exit 1; }
echo "all required strings present"
export LD_LIBRARY_PATH="$PETSC_LIB_DIR:$LD_LIBRARY_PATH"
echo "--- libcholmod (expect exactly one line):"; ldd "$B" | grep -i cholmod
echo "--- MKL / BLAS / ELPA libraries resolved:"; ldd "$B" | grep -iE "mkl|blas|lapack|omp|elpa"
[ -n "$HYPRE_LIB" ] && { ldd "$B" | grep -q libHYPRE && echo "libHYPRE: ok" || echo "ERROR: libHYPRE not linked"; }
sha256sum "$B"
echo "build done: $B"
