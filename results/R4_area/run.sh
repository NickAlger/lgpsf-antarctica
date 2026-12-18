#!/bin/bash
# R4 -- the area-scalability sweep at the PAPER'S MAP (R2 rep6, the median of the five
# seeds): one nested probe sweep per rung, fitted from ONE probe pool (hashed 0..99) at
# N = 10 / 25 / 50 / 100 against ONE held-out set of 100 (hashed QCBASE..QCBASE+99), the
# same probe indices on every rung.  F3's table (qcE per N, the decay exponent, the fallback
# fraction at N = 100) comes from the [PENCIL-SWEEP] lines; the continental job is also R4c:
# T5's albmap_75 column (production sketch 8000, so the kept GLR rank is the paper's) and the
# fit dumps M1 / M3 / M4 read.  Run on the LOGIN node from anywhere:
#   RUNG=albmap75 bash run.sh                     R4c, held-out set 1000..1099 (4 nodes, ~3 h)
#   RUNG=albmap75 QCBASE=1100 bash run.sh         R4c again with a DISJOINT held-out set:
#                                                 the held-out SAMPLING error (review B5)
#   RUNG=r300 bash run.sh ; RUNG=r500 ... ; RUNG=r1000 ... ; RUNG=r2000 ...   the discs
#   CUT=1 on a disc clamps u = 0 on the artificial cut (the bracket; caption only, optional)
# Inputs: the disc meshes in inputs/meshes/ (the area study's, committed), the MAP restricted
# to each disc in inputs/beta_<rung>.petsc (tools/restrict_beta.py on the laptop from rep6's
# beta and the coordinate dumps; committed with git add -f), rep6's own beta for the
# continent.  Pencil flags = the paper's (flags.sh: surrogate a-priori, 50 km cap, window
# coarsening, row balance) -- the 2026-09-15 study used the local a-priori and cache 200, so
# its numbers are NOT reused; --pencil-cache 200 on the discs (the GLR takes no part in qcE,
# which scores the fitted B alone), 8000 on the continent.  Probe ladder OFF (--strategy 0).
set -e
RUNG="${RUNG:?set RUNG=albmap75|r300|r500|r1000|r2000}"
# tag B binary by default since 2026-09-23 (the second checkouts; env.sh); the 09-21/22 runs were
# on tag A, which is identical for a build.  --apriori-dump added the same day: M1 needs the
# a-priori ellipsoids at the MAP and only a build writes them (rerun RUNG=albmap75 once on tag B:
# also gives M3 a v6 fit dump, where the mode table is per rank).
export LGA_YMIR_REPO="${LGA_YMIR_REPO:-$WORK/ymir-uqice-B}"
export LGA_LGH_REPO="${LGA_LGH_REPO:-$WORK/lgpsf-hessian-B}"
QCBASE="${QCBASE:-1000}"; CUT="${CUT:-0}"; COUNTS="${COUNTS:-10,25,50,100}"; NQC="${NQC:-100}"
HERE="$(cd "$(dirname "$0")" && pwd)"; source "$HERE/../common/env.sh"; source "$HERE/../common/flags.sh"
source "$HERE/../common/manifest.sh"; source "$HERE/../common/submit.sh"
lga_require_flags pencil-fit-sweep pencil-fit-sweep-qc-base cut-disc-r apriori-method pencil-balance
case "$RUNG" in
  albmap75) CONN="$ANT/meshes/ymir_albmap_75_noshelves.p8c"; BETA="$LGA/results/R2_newton_fn/rep6/beta/beta.petsc"; NODES=4; RANKS=192; CACHE=8000; WALL=03:00:00; RADIUS="";;
  r300)  NODES=1; RANKS=4;  RADIUS=300;;
  r500)  NODES=1; RANKS=12; RADIUS=500;;
  r1000) NODES=1; RANKS=30; RADIUS=1000;;
  r2000) NODES=2; RANKS=96; RADIUS=2000;;
  *) echo "RUNG must be albmap75|r300|r500|r1000|r2000" >&2; exit 1;;
esac
if [ -n "$RADIUS" ]; then CONN="$HERE/inputs/meshes/$RUNG.p8c"; BETA="$HERE/inputs/beta_$RUNG.petsc"; CACHE=200; WALL=02:00:00; fi
[ -f "$CONN" ] || { echo "no mesh: $CONN" >&2; exit 1; }
[ -f "$BETA" ] || { echo "no beta: $BETA (discs: tools/restrict_beta.py on the laptop, committed; continent: sync rep6)" >&2; exit 1; }
CUTFLAGS=""; TAG="$RUNG"
if [ "$CUT" = 1 ]; then [ -n "$RADIUS" ] || { echo "CUT=1 needs a disc" >&2; exit 1; }; CUTFLAGS="--cut-disc-x -1375 --cut-disc-y -150 --cut-disc-r $RADIUS"; TAG="${RUNG}_clamped"; fi
[ "$QCBASE" = 1000 ] || TAG="${TAG}_qc$QCBASE"
TAG="${RUN_TAG:-$TAG}"        # RUN_TAG=albmap75_B for the tag B rerun, keeping the 09-21 folder
D="$HERE/$TAG"; mkdir -p "$D/apriori"
INI=$(lga_ini antarctica_options_real_isaacprior_albmap75.ini)
POPTS="$LGA/results/common/ini/petsc.neumann_opt_local_tightface_cg"
MANIFEST_INPUTS=("$INI" "$POPTS" "$CONN" "$BETA")
MANIFEST_NOTES=("rung $RUNG, held-out probes hashed $QCBASE..$((QCBASE+NQC-1)), fit counts $COUNTS from one pool, cut=$CUT, cache $CACHE, probe seed 20260805 (default)")
# --pencil-cache last: the later flag wins (R5's convention)
FLAGS="-o $INI --PETSc:file $POPTS --connfile $CONN $FLAGS_PROBLEM --load-beta $BETA --optim-maxiter 1 --cg-maxiter 1 --strategy 0 --pencil-prec 1 --pencil-dist 1 $FLAGS_PENCIL --pencil-cache $CACHE $CUTFLAGS --pencil-fit-sweep $COUNTS --pencil-fit-sweep-qc $NQC --pencil-fit-sweep-qc-base $QCBASE --apriori-dump $D/apriori/ap"
cat > "$D/body.sh" <<BODY
export LGA_YMIR_REPO="$YMIR_REPO" LGA_LGH_REPO="$LGH_REPO"
source "$LGA/results/common/env.sh"
export OMP_NUM_THREADS=1 MKL_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1
cd "$BUILD_DIR/example/antarctica" && mkdir -p data
mkdir -p "$D/fitdump"; export LGH_FIT_DUMP="$D/fitdump/fit"
ibrun -n $RANKS ./ant_map_solve $FLAGS > "$D/run.log" 2>&1 || true
grep -h "CUT-DISC\|\[PENCIL-SWEEP\]\|\[PENCIL-GLRD\]" "$D/run.log"
n=\$(grep -c "\[PENCIL-SWEEP\] k=" "$D/run.log"); [ "\$n" -ge 4 ] || { echo "only \$n [PENCIL-SWEEP] k= lines -- the sweep did not finish"; tail -30 "$D/run.log"; exit 1; }
BODY
write_manifest "$D" $NODES $RANKS "$WALL" "ibrun -n $RANKS ./ant_map_solve $FLAGS   (LGH_FIT_DUMP=$D/fitdump/fit)"
submit_job "$D" $NODES $RANKS "$WALL" "R4-$TAG" "$D/body.sh"
