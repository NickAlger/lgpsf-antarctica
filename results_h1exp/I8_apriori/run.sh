#!/bin/bash
# I8 -- the a-priori ellipsoid inputs and the surrogate's moments on a mesh at the MAP (2026-10-07, the
# undermeshing investigation: fitting the albmap_40 impulses on the laptop with the SURROGATE MEAN as the
# centre).  ymir writes them (--apriori-dump) only inside a pencil build, so this is the CHEAPEST build that
# reaches the dump: the a-priori stage itself is seconds (twelve basal CG+GAMG solves); around it K probes
# (10), no held-out QC, the fixed 200-column sketch (--glr-adapt 0, as the R4 discs), one CG iteration and
# one line search.  Written for build 1 (the only one here), in the --save-beta DOF order:
#   <out>/apriori/ap_b1_{x,y,mass,H,eta,bcoef,ux,uy,ell,Sxx,Sxy,Syy,bprime[,mtdir]}.petsc
#        the inputs of the a-priori stage; Sxx,Sxy,Syy here are the LOCAL RECIPE's covariance (0.627 ell with
#        the 1.67 stretch, ell capped at 50 km): the fallback's source, NOT what the fit takes (read on the
#        laptop 2026-10-07: the trunk rows show the cap, 40 x 24 km); x,y = the pencil frame (= the mesh frame,
#        checked: identical to coords_x/y); mass = the lumped basal mass (identical to ymir's)
#   <out>/apriori/ap_b1_{V0,mux0,muy0,T0xx,T0xy,T0yy,V1,mux1,muy1,T1xx,T1xy,T1yy,Sxx_s,Sxy_s,Syy_s,W,f}.petsc
#        the surrogate's raw moments per kernel (0 = plain, 1 = hessian-like = the selected one, flags.sh
#        --apriori-kernel hessian): V the zeroth moment, (mux, muy) the SURROGATE MEAN (first moment over V,
#        in the x,y frame; a flagged row, V = 0, carries its own node), T the second moment about the mean;
#        Sxx_s,Sxy_s,Syy_s = the selected kernel's Sigma = THE COVARIANCE THE FIT TAKES (floor 0.25 and the
#        isotropic fallback 2 ell^2 I on flagged rows applied after); W the misfit weight, f the f-weighting
#   (ant_prec_pencil.c, ant_apriori_surrogate.c; the docs/pencil/apriori_ellipsoids.tex symbols)
#   MESH=albmap40 bash run.sh       the default (16 nodes) -> albmap40/;   MESH=albmap75 (4 nodes) | albmap150 (3) | albmap50 (16)
# NODES=, PARTITION=, OUT=, MEMLOG=1 as for I7; K= the probe count (10).  The in-job [CONFIG] check skips
# the GLR flags (LGA_GLR_CHECK=0: a fixed sketch).  DRY=1 as usual.  The dev job:
#   PARTITION=skx-dev NODES=16 MESH=albmap40 MEMLOG=1 bash run.sh
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"; source "$HERE/../common/env.sh"; source "$HERE/../common/flags.sh"
source "$HERE/../common/manifest.sh"; source "$HERE/../common/submit.sh"; source "$HERE/../common/oneshot.sh"; source "$HERE/../common/map.env"
INI=$(lga_ini antarctica_options_real_h1exp_albmap75.ini); POPTS="$(lga_popts "$LGA_RES/common/ini/petsc.neumann_opt_local_tightface_cg")"
lga_require_flags "APRIORI-DUMP" apriori-dump apriori-method pencil-balance glr-adapt; lga_map
G="$LGA_ADOPTED_GAMMA"; MESH="${MESH:-albmap40}"; K="${K:-10}"; BETA_IN="${BETA:-}"
case "$MESH" in
  albmap75)  N=4;  BETA="$MAP_BETA";;
  albmap150) N=3;  BETA="$HERE/../R9_mesh/inputs/beta_albmap150.petsc";;
  albmap50)  N=16; BETA="$HERE/../R9_mesh/inputs/beta_albmap50.petsc";;
  albmap40)  N=16; BETA="$HERE/../R9_mesh/inputs/beta_albmap40.petsc";;
  *) echo "MESH must be albmap75|albmap150|albmap50|albmap40" >&2; exit 1;;
esac
N="${NODES:-$N}"
[ -n "$BETA_IN" ] && BETA="$BETA_IN"          # BETA=<file> overrides the mesh's default MAP (e.g. the albmap_40 MAP run's bank)
CONN="$ANT/meshes/ymir_${MESH/albmap/albmap_}_noshelves.p8c"
PRE_BANK=""
if [ -n "${SBATCH_DEP:-}" ]; then   # chained on the run that writes the bank: check it inside the job, with its log's "Done optimizing"
  PRE_BANK="[ -f \"$BETA\" ] || { echo \"no bank at $BETA\"; exit 1; }; grep -q \"Done optimizing\" \"$(dirname "$BETA")/../run.log\" || { echo \"the run that writes $BETA did not finish\"; exit 1; }"
else [ -f "$BETA" ] || { echo "no beta for $MESH at $BETA" >&2; exit 1; }; fi
D="$HERE/${OUT:-$MESH}"; mkdir -p "$D/apriori"
MANIFEST_INPUTS=("$INI" "$POPTS" "$CONN" "$BETA")
MANIFEST_NOTES=("a-priori dump on $MESH at $BETA, gamma $G: the cheapest pencil build that writes it (k=$K, no QC, fixed sketch 200, GN)")
ONESHOT_PRE="export LGA_GLR_CHECK=0; $PRE_BANK" \
oneshot_job "$D" "I8-${OUT:-$MESH}" $N "${WALL:-02:00:00}" "$G" 1 "-o $INI --reg-alpha $G --PETSc:file $POPTS --connfile $CONN $FLAGS_PROBLEM --load-beta $BETA --optim-maxiter 1 --cg-maxiter 1 --strategy 0 --sfn 0 --full-hessian 0 --pencil-prec 1 --pencil-dist 1 $FLAGS_PENCIL --pencil-cache 200 --glr-adapt 0 --pencil-k $K --pencil-k-gn $K --pencil-k-full $K --pencil-qc 0 --apriori-dump $D/apriori/ap" "APRIORI-DUMP\] build 1" "APRIORI|\[PENCIL\]|PENCIL-GLRD-ADAPT"
