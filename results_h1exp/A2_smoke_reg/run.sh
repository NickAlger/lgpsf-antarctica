#!/bin/bash
# A2 -- wave A smoke test, REG arm (dev/archive/WAVES-PLAN.md wave A; was the P2 pilot): REG-GN-FN with R3's
# flags, cold start, albmap_75, 4 nodes / 192 ranks, capped at 5 Newton iterations, gamma 1e-2
# (as A1).  Measures REG's CG iterations per Newton step, the inner regularization solves (logged,
# never an abort) and the time per iteration under H1.  Self-gated on G0's verdict (as A1).
#   bash run.sh                 -> g1e-2/   (login node; normally via ../waveA.sh)
#   DRY=1 bash run.sh           write manifest / job script, no sbatch
# WALL=hh:mm:ss overrides the walltime (24 h; R3 took ~4.7 h per iteration in the old
# configuration).
set -e
G="${1:-1e-2}"
HERE="$(cd "$(dirname "$0")" && pwd)"; source "$HERE/../common/env.sh"; source "$HERE/../common/flags.sh"
source "$HERE/../common/manifest.sh"; source "$HERE/../common/submit.sh"; source "$HERE/../common/newton_run.sh"
lga_require_flags '\[CONFIG\] beta-type' delta_eff basal-heat-flux-scale netcdf-fill-missing strategy-cg-budget "transition without a pencil"
MANIFEST_NOTES=("wave A smoke (A2), albmap_75, REG-GN-FN (R3 flags), gamma $G, cold start, capped at 5 Newton iterations, gated on G0")
NEWTON_GATE="$LGA_RES/G0_gate/verdict.txt" \
  newton_job "$HERE/g$G" "A2-g$G" "${WALL:-24:00:00}" "$G" "--pencil-prec 0 --pencil-engine 0 --strategy-cg-budget 0 --sfn 0 --strategy-stage3-relg 1e-1 --optim-rtol 1e-5 --optim-maxiter 5"
