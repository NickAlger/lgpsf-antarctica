#!/bin/bash
# 05_build_antarctica_IDEV.sh — run INSIDE an idev session, after
# 04_build_petsc_IDEV.sh has succeeded (confirmed 2026-08-30: PETSc self-build
# + ymir's dry ./configure both clean, no errors -- $WORK/ymir-uqice/arch-selfbuilt-petsc).
#
# Start with real time budget -- this is the actual build, not a dry configure,
# and the Eigen-heavy lgpsf pencil TU is the long pole (REPRODUCING.md: "keep
# the job count low -j2 -- the lgpsf pencil TU is Eigen-heavy and peaks several
# GB at -O2"):
#   idev -m 90
#
# Builds ant_map_solve (the LIVE antarctica program -- NOT ant_legacy, which
# needs hypre we didn't build) against the self-built PETSc from step 04,
# using the already-cloned lgpsf/lgpsf-hessian/ellipsoid_tree header-only deps
# (01_clone_ymir script) and MKL's ScaLAPACK+BLACS (no standalone scalapack
# module exists on Stampede3 -- see README "Module findings").

set -e
set -x

module load gcc/13.2.0
module load impi/21.9
module load mkl
module load eigen/3.4.0
module load netcdf
module load gsl
module load autotools/1.4
module load cmake/3.31.9
module list

cd "$WORK/ymir-uqice/arch-selfbuilt-petsc"

# mangll/p4est/sc are genuinely separate autotools subpackages (their own
# configure/Makefile -- confirmed by the "=== configuring in mangll ===" etc.
# lines in step 04's log). Targeting example/antarctica/ant_map_solve directly
# (attempt 1) failed: "No rule to make target 'mangll/src/libmangll.la'" --
# that cross-package library only gets built by letting make recurse via a
# full top-level `make`/`make all`, which this tree has never been through.
# Deliberately NOT doing a bare `make all` here -- that would also try to
# build ant_legacy (needs hypre, which we didn't build into PETSc) and half a
# dozen unrelated example/* programs. Build the three subpackages explicitly,
# in the same order they were configured (sc -> p4est -> mangll), then just
# the one target we want.
make -C sc -j2
make -C p4est -j2
make -C mangll -j2

# attempt 1 (of this narrow target) got all the way to CXXLD example/antarctica/
# ant_map_solve, then failed "cannot find -lnetcdf": --with-netcdf=$TACC_NETCDF_DIR
# at configure time only wired up the include path (ymir_netcdf.c is part of
# core libymir.la, which built fine -- only the final executable link needs
# -lnetcdf resolved), not a link -L. TACC's netcdf lives outside the linker's
# default search path, unlike a typical /usr/lib system install. Appending
# -L$TACC_NETCDF_LIB -lnetcdf to LIBS below fixes it without reconfiguring.
make example/antarctica/ant_map_solve -j2 V=0 \
  LGPSF_BRIDGE_CPPFLAGS="-DANTARCTICA_WITH_LGPSF -DANTARCTICA_WITH_SCALAPACK \
    -I$WORK/lgpsf/include \
    -I$WORK/ellipsoid_tree/include \
    -I$WORK/lgpsf-hessian/include" \
  LIBS="-lmkl_scalapack_lp64 -lmkl_blacs_intelmpi_lp64 -lgsl -lgslcblas -lm -lmkl_intel_lp64 -lmkl_sequential -lmkl_core -lz -lm -L$TACC_NETCDF_LIB -lnetcdf" \
  2>&1 | tee "$WORK/antarctica_build.log"

echo "============================================================"
echo "Build done (or errored -- check the tail of the log above /"
echo "\$WORK/antarctica_build.log first if make didn't finish clean)."
echo "Confirm the binary exists:"
ls -la example/antarctica/.libs/ant_map_solve example/antarctica/ant_map_solve

echo "--- quick direct-invocation smoke check (no MPI launcher -- just"
echo "    confirming it LINKS and RUNS, not a real solve) ---"
echo "    Look for: [INVOCATION] build: lgpsf=on (lgpsf-hessian ...) scalapack=on petsc=on"
echo "    lgpsf=off would mean the LGPSF_BRIDGE_CPPFLAGS didn't take effect."
# Use the libtool WRAPPER script (no .libs/ prefix), not the raw .libs/ant_map_solve
# binary -- attempt 1 ran the raw binary directly (copying a laptop-recipe pattern
# meant to dodge a DIFFERENT problem: the laptop has two PETSc arches sharing one
# MPICH, and its wrapper hardcodes the wrong (debug) one) and got "cannot open
# shared object file: libymir.so.0" -- the raw binary has no rpath/LD_LIBRARY_PATH
# at all. We only have ONE PETSc arch here (arch-stampede3-opt, no debug/opt
# split), so that workaround doesn't apply -- the wrapper script (confirmed by
# reading the laptop's own arch-opt/example/antarctica/ant_map_solve) sets
# LD_LIBRARY_PATH to every .libs dir (src/mangll/p4est/sc) plus the PETSc lib
# dir automatically. Just use it directly.
# NOT --help: attempt 5 grepped the full --help output for INVOCATION/lgpsf=
# and matched nothing -- the banner genuinely doesn't print in --help mode
# (PETSc's option parser intercepts --help and exits before the app reaches
# it), not a truncation issue. Check the compiled binary's string table
# instead -- no execution needed at all, so no ambiguity about idev vs login
# node either.
strings example/antarctica/.libs/ant_map_solve | grep -i "lgpsf=\|scalapack=\|petsc=\|INVOCATION"
echo "============================================================"
