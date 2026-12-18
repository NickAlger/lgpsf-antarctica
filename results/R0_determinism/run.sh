#!/bin/bash
# R0 -- the determinism test (PLAN.md, "Determinism plan").  Run on the LOGIN node from
# $WORK/lgpsf-antarctica/results/R0_determinism.
#
# One continental pencil build at a FIXED 50 probes (hashed, partition-independent) at the
# PRODUCTION sketch size (--pencil-cache 8000: the ScaLAPACK stage is the suspected source,
# and a verdict at cache 200 would not transfer -- review, 2026-09-17), done
#   (A) twice inside ONE job with threads pinned (OMP/MKL 1) and Intel MPI's conditional
#       bitwise reproducibility on (I_MPI_CBWR=1),
#   (B) twice inside ONE job with the same pinning but CBWR OFF (= the production env), and
#   (C) once more in a THIRD job, CBWR off (different node placement).
# Compared afterwards (compare.py): the [PENCIL] line (qcE, nnz, fit/fallback counts),
# the [PENCIL-GLRD] line (kept rank, |lam|max), and the fit dumps bitwise.
#   bitwise within and across jobs -> reproducible at fixed rank count; single runs suffice
#   bitwise within a job only     -> placement-dependent; single runs still suffice
#   not bitwise                   -> the dumps say which stage differs (probe / fit / GLR)
# Linearization point: the pre-paper MAP (real_yolo's, job 3482656) restricted to nothing --
# it is the continental mesh -- until R1's MAP exists; the verdict does not depend on it.
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"; source "$HERE/../common/env.sh"; source "$HERE/../common/flags.sh"
source "$HERE/../common/manifest.sh"; source "$HERE/../common/submit.sh"
lga_require_flags pencil-fit-sweep pencil-fit-sweep-qc-base pencil-balance
INI=$(lga_ini antarctica_options_real_isaacprior_albmap75.ini)
BETA="${BETA:-$WORK/beta_real_isaacprior_real_yolo.petsc}"; [ -f "$BETA" ] || { echo "no beta $BETA" >&2; exit 1; }
MANIFEST_INPUTS=("$INI" "$LGA/results/common/ini/petsc.neumann_opt_local_tightface_cg" "$BETA" "$ANT/meshes/ymir_albmap_75_noshelves.p8c")
FLAGS="-o $INI --PETSc:file $LGA/results/common/ini/petsc.neumann_opt_local_tightface_cg --connfile $ANT/meshes/ymir_albmap_75_noshelves.p8c $FLAGS_PROBLEM --load-beta $BETA --optim-maxiter 1 --cg-maxiter 1 --strategy 0 --pencil-prec 1 --pencil-dist 1 $FLAGS_PENCIL --pencil-fit-sweep 50 --pencil-fit-sweep-qc 100 --pencil-fit-sweep-qc-base 1000"
for job in A B C; do
  D="$HERE/job$job"; mkdir -p "$D"
  reps=2; cbwr=0; [ $job = A ] && cbwr=1; [ $job = C ] && reps=1
  cat > "$D/body.sh" <<BODY
source "$LGA/results/common/env.sh"
export OMP_NUM_THREADS=1 MKL_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1 I_MPI_CBWR=$cbwr
cd "$BUILD_DIR/example/antarctica" && mkdir -p data
for rep in \$(seq 1 $reps); do
  mkdir -p "$D/fitdump\$rep"; export LGH_FIT_DUMP="$D/fitdump\$rep/fit"
  ibrun -n 192 ./ant_map_solve $FLAGS > "$D/build\$rep.log" 2>&1 || true
  grep -h "\[PENCIL\] iter\|\[PENCIL-GLRD\] iter\|\[PENCIL-SWEEP\]" "$D/build\$rep.log" || { echo "no PENCIL lines in build\$rep.log" >&2; exit 1; }
done
BODY
  write_manifest "$D" 4 192 03:00:00 "ibrun -n 192 ./ant_map_solve $FLAGS   (x$reps, OMP/MKL threads 1, I_MPI_CBWR=$cbwr)"
  submit_job "$D" 4 192 03:00:00 "R0-$job" "$D/body.sh"
done
