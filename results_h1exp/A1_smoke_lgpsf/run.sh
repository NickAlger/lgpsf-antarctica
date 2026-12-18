#!/bin/bash
# A1 -- wave A smoke test, LGPSF arm (dev/archive/WAVES-PLAN.md wave A; was the P1 pilot): LGPSF-GN-FN with
# R2's flags (seed 20260805, --optim-rtol 1e-5), cold start, albmap_75, 4 nodes / 192 ranks,
# gamma 1e-2 (decided 2026-09-26), memory logging on.  Self-gated on G0's verdict
# (NEWTON_GATE): FAIL -> exits at start; RUNNING / missing -> runs, logs "gate pending".
#   bash run.sh                 -> g1e-2/   (login node; normally via ../waveA.sh)
#   DRY=1 bash run.sh           write manifest / job script, no sbatch
# WALL=hh:mm:ss overrides the walltime (36 h, as R2).  A2 is the REG arm at the same gamma.
set -e
G="${1:-1e-2}"
HERE="$(cd "$(dirname "$0")" && pwd)"; source "$HERE/../common/env.sh"; source "$HERE/../common/flags.sh"
source "$HERE/../common/manifest.sh"; source "$HERE/../common/submit.sh"; source "$HERE/../common/newton_run.sh"
lga_require_flags '\[CONFIG\] beta-type' delta_eff basal-heat-flux-scale netcdf-fill-missing "FALLBACK solve, rate not judged" strategy-stage3-relg pencil-seed
MANIFEST_NOTES=("wave A smoke (A1), albmap_75, LGPSF-GN-FN (R2 flags), gamma $G, cold start, probe seed 20260805, gated on G0")
NEWTON_GATE="$LGA_RES/G0_gate/verdict.txt" NEWTON_MEMLOG=1 \
  newton_job "$HERE/g$G" "A1-g$G" "${WALL:-36:00:00}" "$G" "--pencil-prec 1 --sfn 0 --strategy-stage3-relg 1e-1 --optim-rtol 1e-5 --pencil-seed 20260805"
