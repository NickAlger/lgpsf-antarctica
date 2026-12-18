#!/bin/bash
# TAG G (2026-10-03): rerun under tag G after `bash ../retire_tagF.sh` (the tag F results are albmap*_tagF).
# B3 -- wave B: basal-node coordinate dumps of the T5 meshes (albmap_150, albmap_50, albmap_40),
# needed on the laptop to interpolate the wave-C MAP onto them (tools/restrict_beta.py) for R9 and
# I7.  Mesh-only (independent of beta and gamma), so it runs in wave B and wave D does not wait:
# setup + one cheap Newton iteration at the initial guess, no pencil, --write-beta-x/y (written at
# setup).  Ranks as R9 will use them (the order is rank-count independent, I5; R9 re-checks).
# 2026-10-05 (Nick): R9 runs on 3 / 16 / 24 nodes, so the dumps are redone at those rank counts (they were
# at 2 / 8 / 12; the order was checked across rank counts on albmap_75 only).  An existing dump at another
# node count is moved aside to <mesh>_n<NN>, not overwritten (DRY=1 only says so and skips that mesh).
#   bash run.sh              all three -> <mesh>/x.petsc, y.petsc      (login node)
#   MESHES="albmap50" bash run.sh ;  DRY=1 bash run.sh
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"; source "$HERE/../common/env.sh"; source "$HERE/../common/flags.sh"
source "$HERE/../common/manifest.sh"; source "$HERE/../common/submit.sh"; source "$HERE/../common/oneshot.sh"; source "$HERE/../common/map.env"
INI=$(lga_ini antarctica_options_real_h1exp_albmap75.ini); POPTS="$LGA_RES/common/ini/petsc.neumann_opt_local_tightface_cg"
lga_require_flags write-beta-x connfile
G=1e-2
for M in ${MESHES:-albmap150 albmap50 albmap40}; do
  case "$M" in albmap150) N=3;; albmap50) N=16;; albmap40) N=24;; *) echo "mesh $M?" >&2; exit 1;; esac
  CONN="$ANT/meshes/ymir_${M/albmap/albmap_}_noshelves.p8c"; D="$HERE/$M"
  if [ -f "$D/manifest.md" ]; then
    ON=$( { grep -m1 -o "^nodes [0-9]*" "$D/manifest.md" || true; } | awk '{print $2}')
    if [ -n "$ON" ] && [ "$ON" != "$N" ]; then
      OLD="${D}_n$(printf %02d "$ON")"
      if [ "${DRY:-0}" = 1 ]; then echo "(DRY) $M: would move the $ON-node dump to $(basename "$OLD") and submit at $N nodes"; continue; fi
      [ -e "$OLD" ] && { echo "$OLD already exists: not moving $D" >&2; exit 1; }
      mv "$D" "$OLD"; echo "$M: the $ON-node dump moved to $(basename "$OLD")"
    fi
  fi
  MANIFEST_INPUTS=("$INI" "$POPTS" "$CONN"); MANIFEST_NOTES=("wave B, basal coordinates of $M (setup only)")
  oneshot_job "$D" "B3-$M" $N 01:00:00 $G 0 "-o $INI --reg-alpha $G --PETSc:file $POPTS --connfile $CONN $FLAGS_PROBLEM --optim-maxiter 1 --cg-maxiter 1 --strategy 0 --sfn 0 --pencil-prec 0 --pencil-engine 0 --write-beta-x $D/x.petsc --write-beta-y $D/y.petsc" "Done optimizing" "Gradient norm"
done
