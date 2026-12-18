#!/bin/bash
# 04_build_petsc_IDEV.sh — run INSIDE an idev session, after
# 03_clone_petsc_LOGIN_NODE.sh has been run on the login node.
#
# Start the session with more time than the default 30 min (PETSc's own
# configure+build, even skipping all --download-* steps, is not instant) but
# WITHOUT explicit -A/-p (those triggered a reservation-selection prompt last
# time; plain idev already knows your default project/queue):
#   idev -m 60
# Wait for it to drop you onto a compute node, then run this script there.
#
# Builds PETSc in-place (source-tree layout, NOT the TACC module's flattened
# prefix -- that's what failed in step 02) against TACC's impi/MKL modules,
# but --download-metis/--download-parmetis rather than the TACC metis module
# (attempt 1 hit "--with-metis-dir=... did not work" -- a TACC-module probe
# failure, not worth chasing; --download- matches REPRODUCING.md's own
# validated recipe). Confirmed (attempt 1) that idev compute nodes have
# outbound internet, so --download- works fine from here. Then re-runs ymir's
# dry ./configure against it as a pass/fail check -- still no `make` of
# ant_map_solve itself, that's the next step once this is confirmed clean.

set -e
set -x

# --- 1. modules (no petsc/metis/parmetis modules -- PETSc downloads its own
#        metis/parmetis this time; system ones caused attempt 1's failure) --
module load gcc/13.2.0
module load impi/21.9
module load mkl
module load eigen/3.4.0
module load netcdf
module load gsl
module load autotools/1.4
# attempt 2 failed here: "Error configuring METIS with CMake", with the
# TACC-default cmake/4.1.1 active. CMake 4.0 dropped support for the very old
# cmake_minimum_required() floors older bundled projects (like PETSc's METIS
# fork) tend to pin -- a well-known 4.0 breaking change and a strong match for
# this failure shape. Fix: force an older CMake explicitly.
module load cmake/3.31.9
cmake --version
module list

# --- 2. build PETSc in-place -------------------------------------------------
cd "$WORK/petsc"
export PETSC_DIR="$WORK/petsc"
export PETSC_ARCH=arch-stampede3-opt

./configure \
  --with-cc=mpicc --with-cxx=mpicxx --with-fc=mpif90 \
  --with-debugging=0 \
  COPTFLAGS='-O3' CXXOPTFLAGS='-O3' FOPTFLAGS='-O3' \
  --with-blaslapack-dir="$TACC_MKL_DIR" \
  --download-metis --download-parmetis \
  2>&1 | tee "$WORK/petsc_configure.log"

make PETSC_DIR="$WORK/petsc" PETSC_ARCH=arch-stampede3-opt -j8 all \
  2>&1 | tee "$WORK/petsc_make.log"

make PETSC_DIR="$WORK/petsc" PETSC_ARCH=arch-stampede3-opt check \
  2>&1 | tee "$WORK/petsc_check.log"

# --- 3. re-run ymir's dry ./configure against the freshly self-built PETSc -
cd "$WORK/ymir-uqice"
mkdir -p arch-selfbuilt-petsc && cd arch-selfbuilt-petsc

PETSC_DIR="$WORK/petsc" PETSC_ARCH=arch-stampede3-opt ../configure \
  CC=mpicc CXX=mpicxx F77=mpif77 FC=mpif90 \
  CXXFLAGS="-g -O2 -Wall -I$TACC_EIGEN_INC -std=c++17" \
  CFLAGS="-g -O2 -Wall -I$TACC_GSL_INC" \
  BLAS_LIBS="-L$TACC_MKL_LIB -Wl,--start-group -lmkl_intel_lp64 -lmkl_sequential -lmkl_core -Wl,--end-group -lpthread" \
  --enable-mpi \
  --with-petsc=yes \
  --with-netcdf="$TACC_NETCDF_DIR" \
  2>&1 | tee "$WORK/configure_selfbuilt_petsc.log"

echo "============================================================"
echo "Bring back all three logs:"
echo "  \$WORK/petsc_configure.log  \$WORK/petsc_make.log  \$WORK/petsc_check.log"
echo "  \$WORK/configure_selfbuilt_petsc.log"
echo "The last one is the real test: did ymir's configure link PETSc"
echo "cleanly this time (no 'Unable to link petsc' error)?"
echo "============================================================"
