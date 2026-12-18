#!/bin/bash
# 25_pull_rebuild_fitwall_and_threads_ab_IDEV.sh — pull on the LOGIN NODE first:
#     cd $WORK/lgpsf-hessian && git pull && cd $WORK/ymir-uqice && git pull
# then run THIS script INSIDE an idev session:
#     idev -N 1 -n 48 -m 30
#
# SINCE 2026-09-06 THIS IS THE REBUILD SCRIPT ONLY (make + link/hook checks, ~5 min); the
# thread A/B runs it was written for are opt-in (RUN_AB=1).  Historical header follows.
#
# Two things (2026-09-03):
#   1. Rebuild with the per-rank fit timing (lgpsf-hessian: t_fit_rank_max/mean/min
#      allreduced before an MPI_Barrier that now precedes the symmetrize timer; ymir
#      prints "[PENCIL-FIT] iter N: fit wall per rank max= mean= min= (max/mean) threads=").
#      GOTCHA: ant_prec_pencil.o's dependency file does not track lgpsf-hessian's headers
#      (same as script 13) -- the .o is removed explicitly below.
#   2. The thread-oversubscription A/B on albmap_150 at 48 ranks (one full node):
#      --pencil-threads 6 (the default: 288 threads on 48 cores) vs --pencil-threads 1,
#      --optim-maxiter 3 so the it-2 build happens (k~15, 20 probes, ~8 min each with the
#      new build defaults).  Read per run: [PENCIL] t=probes/fit/.. sym=, and the new
#      [PENCIL-FIT] line.  Expectation if oversubscription is the story: threads=1 gives a
#      smaller max and a max/mean nearer 1; whatever imbalance remains at threads=1 is the
#      genuine cross-rank (coastal vs interior) kind.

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

YMIR="${LGA_YMIR_REPO:-$WORK/ymir-uqice}"   # a second checkout (tag B worktree) via LGA_YMIR_REPO, 2026-09-22
LGH="${LGA_LGH_REPO:-$WORK/lgpsf-hessian}"   # likewise for lgpsf-hessian (header-only: compiled in)
cd "$YMIR/arch-selfbuilt-petsc"
grep -n "t_fit_rank_max" "$LGH/include/lgpsf_hessian/fit.h" | head -1   # expect a hit
# hypre (2026-09-04): if the PETSc arch has it (script 31), lgpsf-hessian's optional hypre
# hierarchy compiles in (PETSC_HAVE_HYPRE) and calls hypre directly -> link -lHYPRE.
# 2026-09-05: absolute -L (do not rely on PETSc's -L reaching the end of the link line)
# and a hard check after the link.  "undefined reference to HYPRE_BoomerAMGSetMaxCoarseSize
# ... libHYPRE-2.31.0.so: DSO missing from command line" = the impl TU was compiled with
# hypre (PETSC_HAVE_HYPRE + headers reachable) but -lHYPRE was not in LIBS: that happens
# when the make is run by hand from INSTALL_STAMPEDE3.md's generic recipe instead of here.
PETSC_LIB_DIR="$WORK/petsc/arch-stampede3-opt/lib"
HYPRE_LIB=""
if [ -e "$PETSC_LIB_DIR/libHYPRE.so" ]; then HYPRE_LIB="-L$PETSC_LIB_DIR -lHYPRE"; fi
echo "hypre in PETSc: ${HYPRE_LIB:-no}"
# the lgpsf-hessian impl is compiled inside antarctica_lgpsf_pencil.cxx (impl.hpp); the C
# bridge ant_prec_pencil.c sees only the public headers.  Neither dependency file is trusted
# to track lgpsf-hessian's headers: remove both objects so a pull is always compiled in.
rm -f example/antarctica/ant_map_solve-ant_prec_pencil.o \
      example/antarctica/ant_map_solve-antarctica_lgpsf_pencil.o
make example/antarctica/ant_map_solve -j2 V=0 \
  LGPSF_BRIDGE_CPPFLAGS="-DANTARCTICA_WITH_LGPSF -DANTARCTICA_WITH_SCALAPACK \
    -I$WORK/lgpsf/include \
    -I$WORK/ellipsoid_tree/include \
    -I$LGH/include" \
  LIBS="-lmkl_scalapack_lp64 -lmkl_blacs_intelmpi_lp64 $HYPRE_LIB -lgsl -lgslcblas -lm -lmkl_intel_lp64 -lmkl_sequential -lmkl_core -lz -lm -L$TACC_NETCDF_LIB -lnetcdf"
if [ -n "$HYPRE_LIB" ]; then
  ldd example/antarctica/.libs/ant_map_solve | grep -q libHYPRE \
    || { echo "ERROR: PETSc has hypre but ant_map_solve is not linked against libHYPRE" >&2; exit 1; }
  echo "ant_map_solve links libHYPRE: ok"
fi
strings example/antarctica/.libs/ant_map_solve | grep -q LGH_ZS_DUMP_SPARSE && echo "dump hook present: ok" || echo "NOTE: LGH_ZS_DUMP_SPARSE not in the binary (lgpsf-hessian older than a63eeb7?)"

cd example/antarctica
mkdir -p data
module unload metis 2>/dev/null || true
export LD_LIBRARY_PATH="$WORK/petsc/arch-stampede3-opt/lib:$LD_LIBRARY_PATH"

A="$YMIR/example/antarctica"
run_ab () {   # $1 = threads
  local LOG="$WORK/threads_ab_albmap150_n48_t$1.log"
  set +e
  ibrun -n 48 ./ant_map_solve \
    -o "$A/antarctica_options_a01_albmap150_smoke_tacc.ini" \
    --PETSc:file "$A/petsc.neumann_opt_local_tightface_cg_logview" \
    --forcing quadratic --pencil-prec 1 --pencil-engine 1 \
    --strategy 1 --strategy-qc2 0.3 --strategy-qc3 0.2 \
    --strategy-stage2-iter 2 --strategy-refit-iters 4 --strategy-stage3-iter 7 \
    --strategy-drift 1e9 \
    --pencil-cache 2000 --pencil-zsolve 3 --optim-rtol 1e-5 \
    --lbfgs 0 --optim-maxiter 3 --cg-maxiter 50 --pencil-threads "$1" \
    > "$LOG" 2>&1
  set -e
  echo "=== threads=$1"
  grep -n "\[PENCIL\] iter\|\[PENCIL-FIT\]\|\[TIME\] iter 2 pencil build\|Done optimizing" "$LOG" | cut -c1-220
}
# The thread A/B (2026-09-03, answered: threads=1 in production) is OPT-IN now -- the
# script's everyday job is the rebuild above.  RUN_AB=1 bash 25_...sh to rerun the two
# albmap_150 runs (~8 min each at 48 ranks).
if [ -n "$RUN_AB" ]; then
  run_ab 6
  run_ab 1
else
  echo "rebuild done (no A/B runs; RUN_AB=1 to run them)."
fi
