#!/bin/bash
# 74_elpa_build_IDEV.sh -- build ELPA 2026.02.002 on Stampede3 for the GLR's eigensolver (lgpsf-hessian eigsolver = 2;
# the evaluation of 2026-10-18 in the maintainer's notes, not public).  The tarball is fetched and
# verified on the LOGIN NODE (step 1: `bash 74_elpa_build_IDEV.sh fetch`), the library is configured and built INSIDE an idev
# session on a Skylake node (step 2: `bash 74_elpa_build_IDEV.sh build`; ELPA cannot cross-compile, its AVX-512 kernels need the
# node's CPU).  gcc/13.2.0 + impi/21.9 + mkl/24.0 (sequential BLAS/LAPACK/ScaLAPACK/BLACS as ELPA's backend; ELPA's standard solve
# uses only BLAS/LAPACK + MPI, ScaLAPACK is required at link time).  Prefix $WORK/elpa-install.  ~5 min to build.
#   step 1 (login node):  bash $WORK/lgpsf-antarctica/environment/74_elpa_build_IDEV.sh fetch
#   step 2 (idev):        idev -N 1 -n 48 -m 60; bash $WORK/lgpsf-antarctica/environment/74_elpa_build_IDEV.sh build 2>&1 | tee $WORK/build_elpa.log; exit
set -e
VER=2026.02.002
SHA=02e3c59fec53cd8eb66a4cc15fa4fbf190cf9654227223fb8ad55713e9427932   # the laptop's verified download (2026-10-18; published sha1 matched)
URL=https://elpa.mpcdf.mpg.de/software/tarball-archive/Releases/$VER/elpa-$VER.tar.gz
SRC=$WORK/elpa-$VER; PREFIX=$WORK/elpa-install
NJOBS=${NJOBS:-8}
case "${1:-}" in
  fetch)
    cd $WORK && { [ -f elpa-$VER.tar.gz ] || curl -fsSL -o elpa-$VER.tar.gz "$URL"; }
    echo "$SHA  elpa-$VER.tar.gz" | sha256sum -c -
    rm -rf "$SRC" && tar xzf elpa-$VER.tar.gz && echo "extracted $SRC; next: idev -N 1 -n 48 -m 60, then this script with 'build'";;
  build)
    set -x
    module load gcc/13.2.0 impi/21.9 mkl
    module unload metis 2>/dev/null || true
    [ -d "$SRC" ] || { echo "no $SRC: run '$0 fetch' on the login node first" >&2; exit 1; }
    mkdir -p "$SRC/build-skx" && cd "$SRC/build-skx"
    SL="-L$TACC_MKL_LIB -Wl,-rpath,$TACC_MKL_LIB -lmkl_scalapack_lp64 -lmkl_gf_lp64 -lmkl_sequential -lmkl_core -lmkl_blacs_intelmpi_lp64 -lpthread -lm -ldl"
    FC=mpif90 CC=mpicc CXX=mpicxx ../configure --prefix="$PREFIX" \
      FCFLAGS="-O3 -march=skylake-avx512 -mfma" CFLAGS="-O3 -march=skylake-avx512 -mfma" CXXFLAGS="-O3 -march=skylake-avx512 -mfma" \
      --enable-option-checking=fatal --disable-openmp --disable-single-precision \
      --disable-sse-kernels --disable-sse-assembly-kernels --disable-c-tests --disable-cpp-tests --disable-skew-symmetric-support \
      SCALAPACK_LDFLAGS="$SL" SCALAPACK_FCFLAGS="$SL -I$TACC_MKL_INC"
    make -j $NJOBS
    make install
    set +x
    echo "=== installed:"; ls "$PREFIX/lib/libelpa.so"* "$PREFIX/include/"; ls "$PREFIX/lib/pkgconfig/"
    echo "=== kernels (expect avx512 symbols > 0; the configured-options header does not list them):"
    echo "  avx2 symbols: $(nm -D "$PREFIX/lib/libelpa.so" | grep -ci avx2)   avx512 symbols: $(nm -D "$PREFIX/lib/libelpa.so" | grep -ci avx512)"
    "$PREFIX/bin/elpa2_print_kernels" 2>/dev/null | grep -i 'real' | head -12 | sed 's/^/  /'
    echo "=== ldd (expect MKL sequential + impi, no OpenMP):"; ldd "$PREFIX/lib/libelpa.so" | grep -iE 'mkl|mpi|omp|gfortran' | sed 's/^/  /'
    # Optional: ELPA's own test program (the library's real check is lgpsf-hessian's test_glr at n = 1..8 and the probe run).
    # On the laptop the test programs are unusable because libtool linked them against BOTH the system OpenMPI and PETSc's MPICH
    # (segfault in MPI_Comm_rank); libelpa itself is clean.  With a single MPI (Intel MPI here) it should run; if it does not, skip.
    echo "=== ELPA's own validation (2-stage, n 4000, nb 64, 48 ranks; optional):"
    if make -j $NJOBS validate_real_double_eigenvectors_2stage_default_kernel_random >/dev/null 2>&1 && [ -x validate_real_double_eigenvectors_2stage_default_kernel_random ]; then
      ibrun -n 48 ./validate_real_double_eigenvectors_2stage_default_kernel_random 4000 4000 64 2>&1 | tail -5
    else echo "(validation program not built -- skip)"; fi;;
  *) echo "usage: $0 fetch | build" >&2; exit 1;;
esac
