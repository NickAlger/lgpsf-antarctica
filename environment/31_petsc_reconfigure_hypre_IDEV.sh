#!/bin/bash
# 31_petsc_reconfigure_hypre_IDEV.sh — run INSIDE an idev session on Stampede3 (needs
# internet for the hypre download and a real compile):   idev -N 1 -n 48 -m 90
#
# Adds hypre to the TACC PETSc (2026-09-04).  lgpsf-hessian's blocked prior solve now has an
# optional hierarchy source: when PETSc defines PETSC_HAVE_HYPRE, `--zsolve-hierarchy auto`
# builds the V-cycle levels with hypre's BoomerAMG (HMIS / ext+i, no aggressive coarsening)
# instead of harvesting the face KSP's GAMG levels.  Measured on the ninth sub-mesh at
# mass 1e-5: Chebyshev interval [0.11, 1] -> [0.65, 1], count 13 -> 5 at rtol 1e-3, i.e.
# ~3x less work in the GLR F stage (mesh-independent, so the same at the continent).
# Same configure line as INSTALL_STAMPEDE3.md section 3 plus --download-hypre; the arch is
# rebuilt in place (~20-30 min).  Afterwards: script 25 (rebuild ymir; it now adds -lHYPRE
# when libHYPRE is present) -- the bridge TU must be recompiled to see PETSC_HAVE_HYPRE,
# which 25 does by removing ant_map_solve-ant_prec_pencil.o.
# The make parallelism below is the one INSTALL_STAMPEDE3.md uses on the 48-core, 192 GB
# compute node; it is not for the laptop.

set -e
set -x
module load gcc/13.2.0 impi/21.9 mkl eigen/3.4.0 netcdf gsl autotools/1.4 cmake/3.31.9
cd "$WORK/petsc"
export PETSC_DIR=$WORK/petsc
export PETSC_ARCH=arch-stampede3-opt
grep -c "PETSC_HAVE_HYPRE" $PETSC_ARCH/include/petscconf.h || true   # 0 before

./configure \
  --with-cc=mpicc --with-cxx=mpicxx --with-fc=mpif90 \
  --with-debugging=0 \
  COPTFLAGS='-O3' CXXOPTFLAGS='-O3' FOPTFLAGS='-O3' \
  --with-blaslapack-dir=$TACC_MKL_DIR \
  --download-metis --download-parmetis \
  --download-hypre

make PETSC_DIR=$WORK/petsc PETSC_ARCH=arch-stampede3-opt -j8 all
make PETSC_DIR=$WORK/petsc PETSC_ARCH=arch-stampede3-opt check

grep -c "PETSC_HAVE_HYPRE" $PETSC_ARCH/include/petscconf.h      # expect 1
ls -la $PETSC_ARCH/lib/libHYPRE*                                # expect the library
echo "Now run script 25 in idev to rebuild ant_map_solve against it."
