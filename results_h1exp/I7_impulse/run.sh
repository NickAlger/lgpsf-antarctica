#!/bin/bash
# I7 -- wave D: true impulse responses phi = M^-1 H_d M^-1 e_i (M3 gallery, M4 deep dive), ymir
# --spectral impulse, GN misfit Hessian at the MAP, one job per mesh:
#   bash run.sh                          albmap75 at the wave-D MAP (the anchor; 4 nodes) -> albmap75/
#   MESH=albmap150 bash run.sh           ... and albmap50 / albmap40: the MAP interpolated to that
#                                        mesh, ../R9_mesh/inputs/beta_<mesh>.petsc (laptop step)
# POINTS "x,y;x,y;..." (km, in the MESH's OWN frame, the one the I3 dump and the plotting mesh use -- NOT
# the polar-stereographic map frame of --write-beta-x/y; they differ by ~18 km at Pine Island, dev/PLAN.md
# "TWO COORDINATE FRAMES") or points.txt here (one "x,y" per line; chosen from
# the I3 dump of the anchor MAP), each mapped to its nearest basal node, so the same spots
# are found on every mesh.  Output phi_<k>.petsc, impulse.txt, coords_{x,y}.petsc (the mesh frame, the phi
# DOF order), x.petsc / y.petsc (the map frame).  DRY=1 as usual.
# Knobs (2026-10-07, the undermeshing investigation): NODES=<n> overrides the node count, PARTITION=skx-dev
# the queue (submit.sh; 16 nodes / 2 h there), POINTS_FILE=<file> the point list, OUT=<name> the output
# directory (default <mesh>), BASAL_MESH=1 also writes the basal face elements (--dump-basal-mesh
# <out>/mesh/basal, one text file per rank; tools/basal_mesh.py turns them into the exact plotting
# triangulation), MEMLOG=1 samples the head node's memory (oneshot.sh).  The dev job:
#   PARTITION=skx-dev NODES=16 MESH=albmap40 OUT=albmap40_dev POINTS_FILE=$PWD/points_dev.txt BASAL_MESH=1 MEMLOG=1 bash run.sh
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"; source "$HERE/../common/env.sh"; source "$HERE/../common/flags.sh"
source "$HERE/../common/manifest.sh"; source "$HERE/../common/submit.sh"; source "$HERE/../common/oneshot.sh"; source "$HERE/../common/map.env"
INI=$(lga_ini antarctica_options_real_h1exp_albmap75.ini); POPTS="$(lga_popts "$LGA_RES/common/ini/petsc.neumann_opt_local_tightface_cg")"
lga_require_flags "SPEC-IMPULSE" spectral-points write-beta-x; lga_map
G="$LGA_ADOPTED_GAMMA"; MESH="${MESH:-albmap75}"; BETA_IN="${BETA:-}"
case "$MESH" in
  albmap75)  N=4;  BETA="$MAP_BETA";;
  albmap150) N=3;  BETA="$HERE/../R9_mesh/inputs/beta_albmap150.petsc";;
  albmap50)  N=16; BETA="$HERE/../R9_mesh/inputs/beta_albmap50.petsc";;
  albmap40)  N=24; BETA="$HERE/../R9_mesh/inputs/beta_albmap40.petsc";;
  *) echo "MESH must be albmap75|albmap150|albmap50|albmap40" >&2; exit 1;;
esac
N="${NODES:-$N}"
[ -n "$BETA_IN" ] && BETA="$BETA_IN"          # BETA=<file> overrides the mesh's default MAP (e.g. the albmap_40 MAP run's bank)
CONN="$ANT/meshes/ymir_${MESH/albmap/albmap_}_noshelves.p8c"
PRE_BANK=""
if [ -n "${SBATCH_DEP:-}" ]; then   # chained on the run that writes the bank: check it inside the job, with its log's "Done optimizing"
  PRE_BANK="[ -f \"$BETA\" ] || { echo \"no bank at $BETA\"; exit 1; }; grep -q \"Done optimizing\" \"$(dirname "$BETA")/../run.log\" || { echo \"the run that writes $BETA did not finish\"; exit 1; }"
else [ -f "$BETA" ] || { echo "no beta for $MESH at $BETA" >&2; exit 1; }; fi
PF="${POINTS_FILE:-$HERE/points.txt}"
if [ -z "${POINTS:-}" ]; then
  [ -f "$PF" ] || { echo "no POINTS and no point list at $PF" >&2; exit 1; }
  POINTS=$(grep -v '^#' "$PF" | grep -v '^\s*$' | tr -d ' ' | paste -sd';')
fi
D="$HERE/${OUT:-$MESH}"
XTRA=""; NOTE=""
if [ "${BASAL_MESH:-0}" = 1 ]; then lga_require_flags dump-basal-mesh; mkdir -p "$D/mesh"; XTRA=" --dump-basal-mesh $D/mesh/basal"; NOTE="; basal face elements to mesh/"; fi
MANIFEST_INPUTS=("$INI" "$POPTS" "$CONN" "$BETA" "$PF"); MANIFEST_NOTES=("wave D, impulse responses on $MESH at $BETA, gamma $G, GN; points $(basename "$PF") ($(grep -c '^[-0-9]' "$PF"))$NOTE")
ONESHOT_PRE="$PRE_BANK" oneshot_job "$D" "I7-${OUT:-$MESH}" $N "${WALL:-02:00:00}" "$G" 0 "-o $INI --reg-alpha $G --PETSc:file $POPTS --connfile $CONN $FLAGS_PROBLEM --load-beta $BETA --optim-maxiter 1 --cg-maxiter 1 --strategy 0 --sfn 0 --full-hessian 0 --pencil-prec 0 --pencil-engine 0 --spectral impulse --spectral-dir $D --spectral-points '$POINTS' --write-beta-x $D/x.petsc --write-beta-y $D/y.petsc$XTRA" "SPEC-IMPULSE\] done" "SPEC-IMPULSE|DUMP-BASAL-MESH"
