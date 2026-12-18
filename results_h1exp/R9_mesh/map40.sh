#!/bin/bash
# R9 -- the albmap_40 MAP run and its impulses (Nick, 2026-10-08: "test the complete Newton pipeline on the finer
# mesh, then compute a lot of impulses at the MAP").  Three jobs, the last two chained on the first (afterany):
#   newton   the production Newton solve on albmap_40 (LGPSF-GN-FN, gamma 1e-2, the B1 flags, cold start from the
#            ini's initial guess, the bank every iteration) on 24 nodes = albmap_75's load per rank (1,033 rows
#            per rank against 1,066; B2 measured 153 GB per node for a 50-probe build at 12 nodes, the sketch
#            21,678 columns, so 8 nodes do not fit and 12 leave no headroom)  -> albmap40_newton/
#   apriori  the a-priori dump at the MAP (I8_apriori/run.sh, BETA = the bank; skx-dev, 16 nodes) -> ../I8_apriori/albmap40_map/
#   impulse  the impulses at the MAP (I7_impulse/run.sh): the 31 points of points_dev.txt + 500 random albmap_40
#            nodes (points_map40.txt), with the element dump; 24 nodes, 4 h on skx (~12 s per apply) -> ../I7_impulse/albmap40_map/
#   bash map40.sh                         all three
#   PARTS="newton" bash map40.sh          one part; NEWTON_JOB=<id> PARTS="apriori impulse" bash map40.sh chains on an existing run
#   NODES=24 WALL_NEWTON=24:00:00 NODES_IMP=24 WALL_IMP=04:00:00 NODES_AP=16; DRY=1 as usual.
# A chained job checks the bank and the Newton log's "Done optimizing" at its start and exits if the run did not
# finish (afterany fires either way).  If the Newton run hits the walltime, B1_sweep/continue.sh's recipe applies.
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"; source "$HERE/../common/env.sh"; source "$HERE/../common/flags.sh"
source "$HERE/../common/manifest.sh"; source "$HERE/../common/submit.sh"; source "$HERE/../common/newton_run.sh"; source "$HERE/../common/map.env"
lga_require_flags pencil-seed strategy-stage3-relg
G="$LGA_ADOPTED_GAMMA"; [ -n "$G" ] || { echo "map.env did not set LGA_ADOPTED_GAMMA" >&2; exit 1; }; N="${NODES:-24}"
CONN="$ANT/meshes/ymir_albmap_40_noshelves.p8c"; [ -f "$CONN" ] || { echo "no mesh $CONN" >&2; exit 1; }
NEWTON_DIR="$HERE/albmap40_newton"; BANK="$NEWTON_DIR/beta/beta.petsc"
want () { case " ${PARTS:-newton apriori impulse} " in *" $1 "*) return 0;; *) return 1;; esac; }
if want newton; then
  MANIFEST_EXTRA_INPUTS=("$CONN"); MANIFEST_NOTES=("the albmap_40 MAP run (R9, 2026-10-08): B1's flags on albmap_40, $N nodes, cold start; the bank feeds I8/I7 at the MAP")
  NEWTON_NODES=$N NEWTON_RANKS=$((48 * N)) NEWTON_MEMLOG=1 \
  newton_job "$NEWTON_DIR" "R9-albmap40-newton" "${WALL_NEWTON:-24:00:00}" "$G" "--connfile $CONN --pencil-prec 1 --sfn 0 --strategy-stage3-relg 1e-1 --optim-rtol 1e-5 --pencil-seed 20260805"
  NEWTON_JOB="${LGA_LAST_JOB:-${NEWTON_JOB:-}}"
fi
DEP=""; [ -n "${NEWTON_JOB:-}" ] && DEP="afterany:$NEWTON_JOB"
[ -n "$DEP" ] || [ -f "$BANK" ] || [ "${DRY:-0}" = 1 ] || { echo "no Newton job to chain on and no bank at $BANK (NEWTON_JOB=<id> or run the newton part first)" >&2; exit 1; }
if want apriori; then
  SBATCH_DEP="$DEP" BETA="$BANK" MESH=albmap40 OUT=albmap40_map NODES="${NODES_AP:-16}" PARTITION="${PARTITION_AP:-skx-dev}" MEMLOG=1 bash "$HERE/../I8_apriori/run.sh"
fi
if want impulse; then
  SBATCH_DEP="$DEP" BETA="$BANK" MESH=albmap40 OUT=albmap40_map NODES="${NODES_IMP:-24}" WALL="${WALL_IMP:-04:00:00}" POINTS_FILE="$HERE/../I7_impulse/points_map40.txt" BASAL_MESH=1 MEMLOG=1 bash "$HERE/../I7_impulse/run.sh"
fi
