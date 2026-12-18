#!/bin/bash
# I3 -- the fields at a beta for F4 (and F5's optional third row): ymir --spectral dump
# (tag B).  One short job (state solve + gradient + the dump, ~10 min on 4 nodes):
#   TAG=map bash run.sh                                   rep6's MAP (default BETA)
#   TAG=it17 BETA=$LGA/results/R2_newton_fn/rep6/beta/beta.petsc.it17 bash run.sh
#   TAG=reg_final BETA=$LGA/results/R3_reg_baseline/seg3/beta/beta.petsc bash run.sh
# Output <TAG>/surf.rank* (x y z uobs3 umodel3 mass mask) and basal.rank* (x y z beta mass),
# text, one line per owned node, joined offline by tools (figures/locked/map/map_i3.py).
# No pencil build: --pencil-prec 0.  The velocities are in the run's units (km/a).
set -e
TAG="${TAG:?set TAG=map|it17|...}"
# tag B binary: a second checkout/build ($WORK/ymir-uqice-B, git worktree at paper-det-B) so the
# queued tag A jobs keep their binary; override with LGA_YMIR_REPO=... (env.sh)
export LGA_YMIR_REPO="${LGA_YMIR_REPO:-$WORK/ymir-uqice-B}"
export LGA_LGH_REPO="${LGA_LGH_REPO:-$WORK/lgpsf-hessian-B}"
HERE="$(cd "$(dirname "$0")" && pwd)"; source "$HERE/../common/env.sh"; source "$HERE/../common/flags.sh"
source "$HERE/../common/manifest.sh"; source "$HERE/../common/submit.sh"
lga_require_flags "SPEC-DUMP" spectral-dir
BETA="${BETA:-$LGA/results/R2_newton_fn/rep6/beta/beta.petsc}"; [ -f "$BETA" ] || { echo "no beta at $BETA" >&2; exit 1; }
INI=$(lga_ini antarctica_options_real_isaacprior_albmap75.ini)
POPTS="$LGA/results/common/ini/petsc.neumann_opt_local_tightface_cg"
D="$HERE/$TAG"; mkdir -p "$D"
FLAGS="-o $INI --PETSc:file $POPTS $FLAGS_PROBLEM --load-beta $BETA --optim-maxiter 1 --cg-maxiter 1 --strategy 0 --sfn 0 --full-hessian 0 --pencil-prec 0 --pencil-engine 0 --spectral dump --spectral-dir $D"
MANIFEST_INPUTS=("$INI" "$POPTS" "$BETA")
MANIFEST_NOTES=("field dump at $BETA (tag $TAG)")
cat > "$D/body.sh" <<BODY
export LGA_YMIR_REPO="$YMIR_REPO" LGA_LGH_REPO="$LGH_REPO"
source "$LGA/results/common/env.sh"
export OMP_NUM_THREADS=1 MKL_NUM_THREADS=1
cd "$BUILD_DIR/example/antarctica" && mkdir -p data
ibrun -n 192 ./ant_map_solve $FLAGS > "$D/run.log" 2>&1 || true
grep -h "SPEC-DUMP\|Optimization cost functional\|misfit component" "$D/run.log" | head -6
grep -q "SPEC-DUMP\] done" "$D/run.log" || { echo "no '[SPEC-DUMP] done'"; tail -30 "$D/run.log"; exit 1; }
BODY
write_manifest "$D" 4 192 00:30:00 "ibrun -n 192 ./ant_map_solve $FLAGS"
submit_job "$D" 4 192 00:30:00 "I3-$TAG" "$D/body.sh"
