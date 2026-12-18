#!/bin/bash
# I7 -- true impulse responses phi = M^-1 H_d M^-1 e_i (M3 gallery, M4 deep dive) with ymir
# --spectral impulse (tag B).  One job per mesh at that mesh's MAP:
#   MESH=albmap75 bash run.sh                          the production mesh, rep6's MAP, 4 nodes
#   MESH=albmap150 BETA=<interpolated MAP> bash run.sh  the T5 meshes (R9's interpolated MAPs)
#   MESH=albmap50 ... / MESH=albmap40 ...
# POINTS: "x,y;x,y;..." in km, the M3 candidate set (20-30 spots: slow interior, margin,
# stream trunk, shear margin, near a nunatak, near the grounding line); each point is mapped
# to its nearest basal node on the mesh, so the same spots are found on every mesh (M4).
# Default: the candidate list in points.txt next to this script (one "x,y" per line).
# Output <MESH>/phi_<k>.petsc (the --save-beta DOF order of THAT mesh; ~3.3 MB each on
# albmap_75, not committed), impulse.txt (k node x y asked_x asked_y dist phi_own max min
# mass), x.petsc / y.petsc (the coordinates, for the plots).  One misfit-Hessian apply per
# point at the ini's incremental tolerance; GN (--full-hessian 0), as the pencil is built.
set -e
MESH="${MESH:?set MESH=albmap75|albmap150|albmap50|albmap40}"
# tag B binary: a second checkout/build ($WORK/ymir-uqice-B, git worktree at paper-det-B) so the
# queued tag A jobs keep their binary; override with LGA_YMIR_REPO=... (env.sh)
export LGA_YMIR_REPO="${LGA_YMIR_REPO:-$WORK/ymir-uqice-B}"
export LGA_LGH_REPO="${LGA_LGH_REPO:-$WORK/lgpsf-hessian-B}"
HERE="$(cd "$(dirname "$0")" && pwd)"; source "$HERE/../common/env.sh"; source "$HERE/../common/flags.sh"
source "$HERE/../common/manifest.sh"; source "$HERE/../common/submit.sh"
lga_require_flags "SPEC-IMPULSE" spectral-points write-beta-x
case "$MESH" in
  albmap75)  CONN="$ANT/meshes/ymir_albmap_75_noshelves.p8c";  NODES=4;  DEFBETA="$LGA/results/R2_newton_fn/rep6/beta/beta.petsc";;
  albmap150) CONN="$ANT/meshes/ymir_albmap_150_noshelves.p8c"; NODES=2;  DEFBETA="";;
  albmap50)  CONN="$ANT/meshes/ymir_albmap_50_noshelves.p8c";  NODES=8;  DEFBETA="";;
  albmap40)  CONN="$ANT/meshes/ymir_albmap_40_noshelves.p8c";  NODES=12; DEFBETA="";;
  *) echo "MESH must be albmap75|albmap150|albmap50|albmap40" >&2; exit 1;;
esac
RANKS=$((48 * NODES)); BETA="${BETA:-$DEFBETA}"
[ -n "$BETA" ] && [ -f "$BETA" ] || { echo "no beta for $MESH (set BETA=<the MAP interpolated to this mesh>)" >&2; exit 1; }
[ -f "$CONN" ] || { echo "no mesh $CONN" >&2; exit 1; }
if [ -z "${POINTS:-}" ]; then
  [ -f "$HERE/points.txt" ] || { echo "no POINTS and no points.txt" >&2; exit 1; }
  POINTS=$(grep -v '^#' "$HERE/points.txt" | grep -v '^\s*$' | tr -d ' ' | paste -sd';')
fi
INI=$(lga_ini antarctica_options_real_isaacprior_albmap75.ini)
POPTS="$LGA/results/common/ini/petsc.neumann_opt_local_tightface_cg"
D="$HERE/$MESH"; mkdir -p "$D"
FLAGS="-o $INI --PETSc:file $POPTS --connfile $CONN $FLAGS_PROBLEM --load-beta $BETA --optim-maxiter 1 --cg-maxiter 1 --strategy 0 --sfn 0 --full-hessian 0 --pencil-prec 0 --pencil-engine 0 --spectral impulse --spectral-dir $D --spectral-points $POINTS --write-beta-x $D/x.petsc --write-beta-y $D/y.petsc"
MANIFEST_INPUTS=("$INI" "$POPTS" "$CONN" "$BETA")
NP=$(echo "$POINTS" | tr ';' '\n' | wc -l)
MANIFEST_NOTES=("impulse responses at $NP points on $MESH, beta $BETA, GN misfit Hessian")
cat > "$D/body.sh" <<BODY
export LGA_YMIR_REPO="$YMIR_REPO" LGA_LGH_REPO="$LGH_REPO"
source "$LGA/results/common/env.sh"
export OMP_NUM_THREADS=1 MKL_NUM_THREADS=1
cd "$BUILD_DIR/example/antarctica" && mkdir -p data
ibrun -n $RANKS ./ant_map_solve $FLAGS > "$D/run.log" 2>&1 || true
grep -h "SPEC-IMPULSE" "$D/run.log" | cut -c1-200
grep -q "SPEC-IMPULSE\] done" "$D/run.log" || { echo "no '[SPEC-IMPULSE] done'"; tail -30 "$D/run.log"; exit 1; }
BODY
WALL=02:00:00
write_manifest "$D" $NODES $RANKS "$WALL" "ibrun -n $RANKS ./ant_map_solve $FLAGS"
submit_job "$D" $NODES $RANKS "$WALL" "I7-$MESH" "$D/body.sh"
