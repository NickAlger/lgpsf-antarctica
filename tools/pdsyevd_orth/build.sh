#!/bin/bash
# build.sh -- build pdsyevd_orth on Stampede3 (login node is fine: one small C file) against oneMKL's ScaLAPACK + BLACS over
# Intel MPI, exactly the libraries the application links (gcc/13.2.0 + impi/21.9 + mkl = 2024.0; MKLVER=25.1 swaps the module).
#   bash tools/pdsyevd_orth/build.sh            -> ./pdsyevd_orth (next to this script)
#   MKLVER=25.1 bash tools/pdsyevd_orth/build.sh -> ./pdsyevd_orth_mkl25.1
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"; cd "$HERE"
module load gcc/13.2.0 impi/21.9 mkl
OUT=pdsyevd_orth
if [ -n "${MKLVER:-}" ]; then module swap mkl mkl/$MKLVER; OUT=pdsyevd_orth_mkl$MKLVER; fi
echo "MKL: $TACC_MKL_LIB"
mpicc -O2 -g -std=gnu11 -o "$OUT" pdsyevd_orth.c -L"$TACC_MKL_LIB" -Wl,-rpath,"$TACC_MKL_LIB" -Wl,--no-as-needed \
  -lmkl_scalapack_lp64 -lmkl_intel_lp64 -lmkl_sequential -lmkl_core -lmkl_blacs_intelmpi_lp64 -lpthread -lm -ldl
echo "built $HERE/$OUT"; ldd "$OUT" | grep -E 'mkl|mpi' | sed 's/^/  /'
