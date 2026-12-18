#!/bin/bash
#SBATCH -J ant-map-solve-golden-n4
#SBATCH -p skx-dev
#SBATCH -N 1
#SBATCH -n 4
#SBATCH -t 01:00:00
# The allocation: export SBATCH_ACCOUNT=<allocation> before sbatch (sbatch reads it).
#SBATCH -o ant_map_solve_golden_n4_%j.out
#SBATCH -e ant_map_solve_golden_n4_%j.err
#
# Submit from $WORK (so the #SBATCH -o/-e files, which SLURM does NOT expand
# $WORK in, land somewhere findable):
#   cd $WORK && sbatch /path/to/08_golden_smoke_test.slurm
#
# THE golden smoke test: n=4, full run (no --optim-maxiter override this
# time -- 07's quick check already proved the pipeline works end-to-end at
# n=1/1-iteration). Reference (REPRODUCING.md, ymir e9b55981): 13 Newton
# iterations, final cost 7.691326 (data 1.058458 / reg 6.632868), pencil
# builds at iterations 2/4/7 keeping 737/1801/2155 modes. Local golden
# fingerprint already generated from the archived reference log
# (in the maintainer's notes, not public) --
# bring this job's output log back and Claude will run
# check_repro.sh compare against it locally (don't try to
# get check_repro.sh or the fingerprint onto TACC -- simpler to compare on
# the laptop side where both already live).
#
# Timing note: laptop timing for just the n=4 "warm full-H build" phase was
# ~501s; the full 13-iteration run (multiple such builds plus CG solves/line
# search) will take longer than that alone. -t 01:00:00 is a guess with
# margin within skx-dev's 2hr cap -- if it times out, rerun with more time
# once we know actual TACC timing.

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

cd "$WORK/ymir-uqice/arch-selfbuilt-petsc/example/antarctica"
mkdir -p data

# --sfn 0 --pencil-build-gn 0 PIN THE GOLDEN PATH (added 2026-09-15).  ymir flipped both
# defaults to 1 that day (GN -> SFN at rel_g 1e-1, GN-built pencil throughout), so without
# these two flags this script would stop reproducing the golden fingerprint and would look
# like a regression.  --strategy-stage3-iter 7 below already pins the switch, since the
# fixed-iteration trigger takes precedence over the new --strategy-stage3-relg 1e-1 default.
# Any OTHER archived run being reproduced needs the same two flags; the IDEV check scripts
# (07, 13, 15, 18, 21, 25) do not carry them and will now run the new defaults.
ibrun -n 4 ./ant_map_solve \
  -o "$WORK/ymir-uqice/example/antarctica/antarctica_options_a001_tight_2457_tacc.ini" \
  --PETSc:file "$WORK/ymir-uqice/example/antarctica/petsc.neumann_opt_local_tightface_ro" \
  --forcing quadratic --pencil-prec 1 --pencil-engine 1 \
  --strategy 1 --strategy-qc2 0.3 --strategy-qc3 0.2 \
  --strategy-stage2-iter 2 --strategy-refit-iters 4 --strategy-stage3-iter 7 \
  --strategy-drift 1e9 \
  --sfn 0 --pencil-build-gn 0 \
  --pencil-cache 2000 --pencil-zsolve 3 --optim-rtol 1e-5 \
  > "$WORK/golden_n4_run.log" 2>&1

echo "Done. Bring back \$WORK/golden_n4_run.log for comparison against the golden fingerprint."
