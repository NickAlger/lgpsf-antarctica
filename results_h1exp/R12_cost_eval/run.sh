#!/bin/bash
# R12 -- J at full precision at the late Newton iterates of the three LGPSF seeds (2026-10-29; Nick: show the real J - J*
# near the MAP, not the 7-digit print).  One ant_map_solve per (iterate bank, tolerance): --load-beta <bank> --optim-maxiter 1
# --cg-maxiter 1 evaluates the cost and the gradient at the bank first (the first [COST-FULL] line is the one), then one cheap step; no pencil, no build; the binary prints [COST-FULL] (17 digits; tag M).
# Two tolerance levels, so the accuracy of J itself is measured: TOL=prod (the ini's: state solve 1e-10) and TOL=tight (the
# state solve to 1e-12).  albmap_40 on 24 nodes / 1152 ranks, minutes each: the SAME rank count as the Newton runs, because J
# at a fixed beta depends on the rank count (2026-11-01: the first R12, on 12 nodes / 576 ranks, gave misfit 1571.420 at the
# MAP against 1571.452 at 1152 ranks; regularization identical; those runs are kept as R12_cost_eval_n576/).  NODES=<n> to vary.
#   bash run.sh                       the default set: the last 5 iterates of each seed, both tolerances (30 jobs)
#   RUNS="R2_newton_fn/g1e-2/rep3" ITERS="26 27 28 29 30" TOLS=prod bash run.sh ;  DRY=1 bash run.sh
# Output: R12_cost_eval/<seed tag>/it<NN>_<tol>/run.log; tools: grep '\[COST-FULL\]' R12_cost_eval/*/*/run.log
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"; source "$HERE/../common/env.sh"; source "$HERE/../common/flags.sh"
source "$HERE/../common/manifest.sh"; source "$HERE/../common/submit.sh"; source "$HERE/../common/oneshot.sh"; source "$HERE/../common/map.env"
INI=$(lga_ini antarctica_options_real_h1exp_albmap75.ini); POPTS="$LGA_RES/common/ini/petsc.neumann_opt_local_tightface_cg"
lga_require_flags "COST-FULL"
G="$LGA_ADOPTED_GAMMA"
CONN="$ANT/meshes/ymir_albmap_40_noshelves.p8c"; [ -f "$CONN" ] || { echo "no mesh $CONN" >&2; exit 1; }
# the seeds and their last five iterates (the anchor 35 its, rep3 30, rep4 40)
DEFAULT="B1_sweep/g1e-2:31,32,33,34,35 R2_newton_fn/g1e-2/rep3:26,27,28,29,30 R2_newton_fn/g1e-2/rep4:36,37,38,39,40"
SPECS="${RUNS:+$(for r in $RUNS; do echo "$r:$(echo ${ITERS:?set ITERS with RUNS} | tr ' ' ',')"; done)}"
for spec in ${SPECS:-$DEFAULT}; do
  run="${spec%%:*}"; its="${spec#*:}"; tag=$(echo "$run" | sed 's|/|_|g')
  for it in $(echo "$its" | tr ',' ' '); do
    b="$LGA_RES/$run/beta/beta.petsc.it$(printf %02d $((10#$it)))"
    [ -f "$b" ] || { echo "no bank $b" >&2; exit 1; }
    for tol in ${TOLS:-prod tight}; do
      case $tol in
        prod)  TF="";;
        tight) TF="--newton-rtol-min 1e-12 --state-rtol-min 1e-12 --state-rtol-max 1e-12";;
        *) echo "TOLS: prod | tight" >&2; exit 1;;
      esac
      MANIFEST_INPUTS=("$INI" "$POPTS" "$b"); MANIFEST_NOTES=("R12: J at full precision at $run iterate $it, tolerance $tol, gamma $G")
      oneshot_job "$HERE/$tag/it$(printf %02d $((10#$it)))_$tol" "R12-$it-$tol" ${NODES:-24} 00:30:00 "$G" 0 \
        "-o $INI --reg-alpha $G --PETSc:file $POPTS --connfile $CONN $FLAGS_PROBLEM --load-beta $b --optim-maxiter 1 --cg-maxiter 1 --strategy 0 --sfn 0 --full-hessian 0 --pencil-prec 0 --pencil-engine 0 $TF" \
        "COST-FULL" "COST-FULL|Gradient norm"
    done
  done
done
