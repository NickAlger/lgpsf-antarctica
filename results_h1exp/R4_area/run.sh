#!/bin/bash
# R4 -- wave D: the area-scalability sweep (F3) at the wave-D MAP (the ANCHOR, the sweep's 1e-2 run, since
# 2026-10-05; common/map.env), as the old R4 (results/R4_area):
# one nested probe sweep per rung from ONE probe pool (hashed 0..99) at N = 10/25/55/100 (55 since 2026-10-26: a ladder rung) against
# ONE held-out set of 100 (hashed QCBASE..+99), the same indices on every rung; [PENCIL-SWEEP]
# lines give F3's table.  The continental job (albmap75) is also R4c: T5's albmap_75 column
# (the flag block's adaptive sketch, ~23,000 columns at gamma 1e-2; "sketch 8000" was the old
# configuration's), the a-priori dump (M1) and the v6 fit dump (M3 / M4).
#   RUNG=albmap40 bash run.sh                 R4c (tag K, 2026-10-26: albmap_40 on 24 nodes; albmap75 = the tag G record)
#   RUNG=albmap40q1100 bash run.sh            R4c with a DISJOINT held-out set (sampling error)
#   RUNG=r300 bash run.sh ; r500 ; r1000 ; r2000     the discs (albmap_40 density since 2026-10-30; RUNGS="r300 r500 r1000 r2000")
#   bash run.sh                               R4c on albmap_40, both held-out sets (RUNGS="albmap40 albmap40q1100", the default since 2026-10-26)
# Discs: meshes and coordinates from the frozen results/R4_area/inputs/ (mesh-only), the MAP
# restricted to each disc in inputs/beta_<rung>.petsc here (tools/restrict_beta.py on the laptop; done
# 2026-10-05 from the anchor MAP and tracked in git by a one-off .gitignore exception); --pencil-cache 200 on the discs (qcE scores B
# alone), 8000 on the continent.  Probe ladder off (--strategy 0).  DRY=1 as usual.
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"; source "$HERE/../common/env.sh"; source "$HERE/../common/flags.sh"
source "$HERE/../common/manifest.sh"; source "$HERE/../common/submit.sh"; source "$HERE/../common/oneshot.sh"; source "$HERE/../common/map.env"
INI=$(lga_ini antarctica_options_real_h1exp_albmap75.ini); POPTS="$(lga_popts "$LGA_RES/common/ini/petsc.neumann_opt_local_tightface_cg")"
lga_require_flags pencil-fit-sweep pencil-fit-sweep-qc-base apriori-method pencil-balance; lga_map
G="$LGA_ADOPTED_GAMMA"; COUNTS="${COUNTS:-10,25,55,100}"; NQC="${NQC:-100}"; OLD="$LGA/results/R4_area/inputs"
for R in ${RUNGS:-${RUNG:-albmap40 albmap40q1100}}; do
  QB="${QCBASE:-1000}"; TAG="$R"; RK=""
  case "$R" in
    albmap75q1100) QB=1100; R=albmap75; TAG=albmap75_qc1100;;
    albmap40q1100) QB=1100; R=albmap40; TAG=albmap40_qc1100;;
  esac
  case "$R" in
    albmap40) CONN="$ANT/meshes/ymir_albmap_40_noshelves.p8c"; BETA="$MAP_BETA"; N=24; CACHE=8000; WALL=04:00:00;;   # tag K (2026-10-26): R4c on the production mesh and node count
    albmap75) CONN="$ANT/meshes/ymir_albmap_75_noshelves.p8c"; BETA="$MAP_BETA"; N=8; CACHE=8000; WALL=03:00:00;;   # 8 nodes since 2026-10-05 (sketch ~23,000 at 1e-2: ~145 GB per node on 4)
    # the discs at albmap_40 density (2026-10-30, dev/AREA-MESH-PREP-2026-10-30.md): ranks proportional to the basal rows at R4c's
    # load (1,190,403 rows on 1152 ranks, ~1,033 per rank): 22,285 / 67,383 / 176,339 / 656,211 rows
    r300)  N=1; RK=22;;  r500) N=2; RK=66;;  r1000) N=4; RK=171;;  r2000) N=14; RK=635;;
    *) echo "RUNG must be albmap40|albmap40q1100|albmap75|albmap75q1100|r300|r500|r1000|r2000" >&2; exit 1;;
  esac
  # DISCS: a FIXED sketch of --pencil-cache 200 (--glr-adapt 0).  Since tag E the flag block's adaptive sketch
  # ignored the cache, so a disc job would have run the whole adaptive low-rank step from 4,000 columns: time
  # and memory F3 has no use for (qcE scores the fitted operator alone), and on r2000 at 2 nodes more than the
  # job has.  The in-job [CONFIG] check insists on glr-adapt=1, hence LGA_GLR_CHECK=0 for these jobs only.
  GLRX=""; PREX=""
  # the disc meshes (ymir_meshsheet --maxaspect 40, recipe in reproduce/meshes/; checksums in inputs/meshes40/CHECKSUMS.sha256;
  # not in git: copied to TACC) and the MAP of record restricted to them (tools/restrict_beta.py, 2026-10-30)
  if [ -n "$RK" ]; then CONN="$HERE/inputs/meshes40/$R.p8c"; BETA="$HERE/inputs/beta_$R.petsc"; CACHE=200; WALL=02:00:00; GLRX=" --glr-adapt 0"; PREX="; export LGA_GLR_CHECK=0"; fi
  [ "$QB" = 1000 ] || [ "$TAG" != "$R" ] || TAG="${R}_qc$QB"
  [ -f "$CONN" ] && [ -f "$BETA" ] || { echo "rung $R: missing $CONN or $BETA (discs: restrict_beta.py on the laptop)" >&2; exit 1; }
  D="$HERE/$TAG"; mkdir -p "$D/apriori"
  MANIFEST_INPUTS=("$INI" "$POPTS" "$CONN" "$BETA")
  MANIFEST_NOTES=("wave D, R4 rung $R, held-out $QB..$((QB+NQC-1)), counts $COUNTS, cache $CACHE, gamma $G")
  ONESHOT_RANKS="$RK" ONESHOT_PRE="mkdir -p $D/fitdump; export LGH_FIT_DUMP=$D/fitdump/fit$PREX" \
  # --write-beta-x/y (2026-11-01): the node order this run used, for tools/verify_order.py (the 2026-10-31 disc runs lacked it;
  # their order was checked by the regularization term instead, which depends only on beta and the mesh)
  oneshot_job "$D" "R4-$TAG" $N $WALL "$G" 1 "-o $INI --reg-alpha $G --PETSc:file $POPTS --connfile $CONN $FLAGS_PROBLEM --load-beta $BETA --optim-maxiter 1 --cg-maxiter 1 --strategy 0 --pencil-prec 1 --pencil-dist 1 $FLAGS_PENCIL --pencil-cache $CACHE$GLRX --pencil-fit-sweep $COUNTS --pencil-fit-sweep-qc $NQC --pencil-fit-sweep-qc-base $QB --apriori-dump $D/apriori/ap --write-beta-x $D/x.petsc --write-beta-y $D/y.petsc" "\[PENCIL\] iter 0: rc=0" "PENCIL-SWEEP\]|PENCIL-GLRD\]"
done
