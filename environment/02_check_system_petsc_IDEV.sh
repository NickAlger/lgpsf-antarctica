#!/bin/bash
# 02_check_system_petsc_IDEV.sh — run INSIDE an idev session, after
# 01_clone_ymir_LOGIN_NODE.sh has been run on the login node.
#
# Start the idev session first (from the login node). Plain `idev` (no flags)
# worked cleanly (2026-08-30) -- it already knows your default project/queue
# from ~/.idevrc. The explicit form below triggered an interactive reservation
# prompt (multiple active reservations on the account, unclear which to pick)
# and isn't needed for this experiment -- default to plain `idev` unless you
# need a specific node count/queue/walltime:
#   idev
#   # or, if you need to be explicit later:
#   idev -p skx-dev -A $SBATCH_ACCOUNT -N 1 -n 1 -t 00:30:00
# Wait for it to drop you onto a compute node ("c###-###[skx]$" prompt), then
# run this script there:
#   bash $WORK/ymir-uqice/../02_check_system_petsc_IDEV.sh   # or wherever you copied it
#
# Purpose: find out whether TACC's system `petsc/3.21` module is usable by
# ymir's ./configure, before committing to either using it or self-building
# PETSc like the laptop recipe does.  This stops after ./configure -- no real
# `make`, so it's a cheap, fast experiment even inside the 30-min dev window.

set -x

# --- 1. what compiler+MPI combo does petsc/3.21 actually require? ----------
module spider petsc/3.21
# Read the output above for the required module-load lines, e.g.
# "gcc/13.2.0  impi/21.9" -- adjust the `module load` lines below to match
# EXACTLY what it reports (this script's guess may be stale).

# --- 2. load a matching stack -----------------------------------------------
module load gcc/13.2.0
module load impi/21.9
module load petsc/3.21
module load mkl
module load eigen/3.4.0
module load netcdf
module load metis
module load parmetis/4.0.3
module load gsl
module load autotools/1.4
module list

# --- 3. what env vars does the petsc module set, and what's the layout? ----
# (TACC library modules are usually prefix-style: flat include/+lib/, no
# PETSC_ARCH subdirectory -- unlike the laptop's in-place PETSC_DIR+PETSC_ARCH
# build.  This is the thing we're actually testing.)
module show petsc/3.21
PETSC_LOC="${TACC_PETSC_DIR:-$PETSC_DIR}"
echo "=== resolved PETSc location: $PETSC_LOC ==="
ls -la "$PETSC_LOC"
echo "=== does it have an arch subdir (old-style) or is it flat (prefix-style)? ==="
find "$PETSC_LOC" -maxdepth 1 -type d

# --- 4. does this PETSc have ParMETIS baked in? (need it for the antarctica
#        options file's -stress_pc_gamg_repartition at n>1) ------------------
PETSCCONF=$(find "$PETSC_LOC" -name petscconf.h | head -1)
echo "=== petscconf.h: $PETSCCONF ==="
grep -E 'PETSC_HAVE_(PARMETIS|METIS|SCALAPACK|HYPRE)' "$PETSCCONF"

# --- 5. dry ./configure against this PETSc (ymir-uqice must already be
#        cloned by 01_clone_ymir_LOGIN_NODE.sh) ------------------------------
cd "$WORK/ymir-uqice"
./bootstrap
mkdir -p arch-sys-petsc && cd arch-sys-petsc

PETSC_DIR="$PETSC_LOC" PETSC_ARCH="" ../configure \
  CC=mpicc CXX=mpicxx F77=mpif77 FC=mpif90 \
  CXXFLAGS="-g -O2 -Wall -I$TACC_EIGEN_INC -std=c++17" \
  CFLAGS="-g -O2 -Wall -I$TACC_GSL_INC" \
  BLAS_LIBS="-L$TACC_MKL_LIB -Wl,--start-group -lmkl_intel_lp64 -lmkl_sequential -lmkl_core -Wl,--end-group -lpthread" \
  --enable-mpi \
  --with-petsc=yes \
  --with-netcdf="$TACC_NETCDF_DIR" \
  2>&1 | tee "$WORK/configure_system_petsc.log"

echo "============================================================"
echo "Bring back \$WORK/configure_system_petsc.log -- specifically"
echo "look for how the configure summary describes PETSc: version"
echo "detected, whether it complains about PETSC_ARCH, and whether"
echo "it reports MPI/ParMETIS support coming through cleanly."
echo "============================================================"
