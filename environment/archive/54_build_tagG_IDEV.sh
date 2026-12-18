#!/bin/bash
# 54_build_tagG_IDEV.sh -- configure and build ant_map_solve in the tag G worktree, with the
# CHOLMOD prior (SuiteSparse module).  Run INSIDE an idev session after script 53:
#     idev -N 1 -n 48 -m 120
#     bash $WORK/lgpsf-antarctica/environment/54_build_tagG_IDEV.sh 2>&1 | tee $WORK/build_tagG.log
# The configure line is tag B's (PLAN.md, TAG B CHECKLIST; INSTALL_STAMPEDE3.md section 4); the
# make line is script 25's plus -DLGH_HAVE_CHOLMOD and the SuiteSparse include / libraries
# (ymir REPRODUCING.md, CHOLMOD section).  -j2 everywhere (Eigen-heavy TUs).
# Checks at the end: the binary knows the tag C-G strings (G: apriori-ratio, apriori-fallback, pencil-wedge-ellmax, the [CONFIG] apriori-coef= field), links exactly one libcholmod, and the
# MKL libraries it resolves are listed (the module's CHOLMOD is linked against MKL gf_lp64 +
# gnu_thread, ymir against intel_lp64 + sequential: both appear; 48 tests that mix).
set -e
set -x
module load gcc/13.2.0 impi/21.9 mkl eigen/3.4.0 netcdf gsl autotools/1.4 cmake/3.31.9 suitesparse/7.9.0
module unload metis 2>/dev/null || true
# (do NOT source results_h1exp/common/env.sh here: it exits while the binary does not exist)

YMIR="$WORK/ymir-uqice-G"
LGH="$WORK/lgpsf-hessian-F"      # unchanged since tag F (ac89624, which also carries paper-det-G)
# the SuiteSparse prefix: TACC_SUITESPARSE_DIR, else the parent of TACC_SUITESPARSE_LIB
SS="${TACC_SUITESPARSE_DIR:-${TACC_SUITESPARSE_LIB:+$(dirname "$TACC_SUITESPARSE_LIB")}}"
[ -n "$SS" ] || { set +x; echo "ERROR: no TACC_SUITESPARSE_DIR / _LIB: paste 'module show suitesparse/7.9.0'" >&2; exit 1; }
SSINC="$SS/include/suitesparse"; [ -f "$SSINC/cholmod.h" ] || SSINC="$SS/include"
SSLIB="${TACC_SUITESPARSE_LIB:-$SS/lib}"; [ -e "$SSLIB/libcholmod.so" ] || SSLIB="$SS/lib64"
ls "$SSINC/cholmod.h" "$SSLIB/libcholmod.so"

git -C "$YMIR" describe --tags --exact-match   # paper-det-G
git -C "$WORK/lgpsf-G" describe --tags --exact-match   # paper-det-G
git -C "$LGH" tag --points-at HEAD | grep paper-det-G   # ac89624 carries F and G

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
    -I$WORK/lgpsf-G/include -I$WORK/ellipsoid_tree/include -I$LGH/include -I$SSINC" \
  LIBS="-lmkl_scalapack_lp64 -lmkl_blacs_intelmpi_lp64 $HYPRE_LIB -lgsl -lgslcblas -lm \
    -L$SSLIB -Wl,-rpath,$SSLIB -lcholmod -lsuitesparseconfig \
    -lmkl_intel_lp64 -lmkl_sequential -lmkl_core -lz -lm -L$TACC_NETCDF_LIB -lnetcdf"
set +x

B="$YMIR/arch-selfbuilt-petsc/example/antarctica/.libs/ant_map_solve"
echo "=== checks"
strings "$B" > /tmp/tagG_strings.txt
for s in "[CONFIG]" delta_eff spectral-stop-rule spectral-inc-rtol SPEC-CERT pencil-zsolve basal-heat-flux-scale \
         glr-adapt PENCIL-GLRD-ADAPT PENCIL-GLRD-TIME pencil-save-B pencil-load-B LghGlrZsExch \
         glr-balance glr-matvec-block PENCIL-GLRD-BAL LghGlrBalExch "relative to ||b||" \
         apriori-ratio apriori-fallback pencil-wedge-ellmax "apriori-coef="; do
  printf "%-24s %s\n" "$s" "$(grep -cF -- "$s" /tmp/tagG_strings.txt)"     # every count > 0
done
export LD_LIBRARY_PATH="$PETSC_LIB_DIR:$LD_LIBRARY_PATH"
echo "--- libcholmod (expect exactly one line):"; ldd "$B" | grep -i cholmod
echo "--- MKL / BLAS libraries resolved:";        ldd "$B" | grep -iE "mkl|blas|lapack|omp"
[ -n "$HYPRE_LIB" ] && { ldd "$B" | grep -q libHYPRE && echo "libHYPRE: ok" || echo "ERROR: libHYPRE not linked"; }
sha256sum "$B"
echo "build done: $B"
