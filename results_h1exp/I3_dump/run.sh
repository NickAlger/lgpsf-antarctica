#!/bin/bash
# I3 -- wave D: field dumps (surf.rank*: x y z uobs umodel mass mask; basal.rank*: x y z beta mass)
# at the wave-D MAP (F4) and at F5's milestone iterates of the same run (F5's third row, the
# relative speed misfit; Nick: dump and see).  ymir --spectral dump, no pencil, albmap_40 on 12 nodes, minutes.
#   bash run.sh              map + every iterate in LGA_F5_ITERS (common/map.env)  -> map/, it<NN>/
#   ITERS="7 13" bash run.sh ;  NOMAP=1 bash run.sh ;  DRY=1 bash run.sh
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"; source "$HERE/../common/env.sh"; source "$HERE/../common/flags.sh"
source "$HERE/../common/manifest.sh"; source "$HERE/../common/submit.sh"; source "$HERE/../common/oneshot.sh"; source "$HERE/../common/map.env"
INI=$(lga_ini antarctica_options_real_h1exp_albmap75.ini); POPTS="$LGA_RES/common/ini/petsc.neumann_opt_local_tightface_cg"
lga_require_flags "SPEC-DUMP" spectral-dir; lga_map
G="$LGA_ADOPTED_GAMMA"
CONN="$ANT/meshes/ymir_albmap_40_noshelves.p8c"; [ -f "$CONN" ] || { echo "no mesh $CONN" >&2; exit 1; }   # albmap_40 (2026-10-26): the ini names albmap_75
dump () {   # dump <tag> <beta>
  MANIFEST_INPUTS=("$INI" "$POPTS" "$2"); MANIFEST_NOTES=("wave D, I3 field dump at $2 (tag $1), gamma $G")
  oneshot_job "$HERE/$1" "I3-$1" 12 00:30:00 "$G" 0 "-o $INI --reg-alpha $G --PETSc:file $POPTS --connfile $CONN $FLAGS_PROBLEM --load-beta $2 --optim-maxiter 1 --cg-maxiter 1 --strategy 0 --sfn 0 --full-hessian 0 --pencil-prec 0 --pencil-engine 0 --spectral dump --spectral-dir $HERE/$1" "SPEC-DUMP\] done" "SPEC-DUMP|misfit component"
}
[ -n "${ITERS:-$LGA_F5_ITERS}" ] || { echo "I3: no iterations to dump: set ITERS=... or map.env LGA_F5_ITERS (unset until the tag H MAP run is read out)" >&2; exit 1; }
[ "${NOMAP:-0}" = 1 ] || dump map "$MAP_BETA"
for it in ${ITERS:-$LGA_F5_ITERS}; do
  b="$MAP_BANK.it$(printf %02d $((10#$it)))"; [ -f "$b" ] || { echo "no bank iterate $b" >&2; exit 1; }
  dump "it$(printf %02d $((10#$it)))" "$b"
done
