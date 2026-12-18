#!/bin/bash
# DEV2 -- development cycle, NOT a paper run: the GLR build's strong scaling with the balanced
# and blocked sparse matvec (dev/archive/GLR-BALANCE-DESIGN.md), against DEV1.  Same state, same B, same sketch
# as DEV1:
#   state   A1's MAP (gamma 1e-2, albmap_75)
#   B       DEV1's fitted B, loaded (--pencil-load-B $LGA_RES/DEV1_glr_scaling/fit/B.petsc): no fit
#   sketch  one-shot, ell = 22000, q = 1, the paper's pencil flags otherwise
# Variants, run one after the other IN THE SAME JOB (same nodes, so the comparisons are clean):
#   main    --glr-balance 1 --glr-matvec-block 1 --glrd-grid2d 1          every node count
#   noblk   --glr-balance 1 --glr-matvec-block 0 --glrd-grid2d 1          8 and 64 nodes: blocking's effect
#   nobal   --glr-balance 0 --glr-matvec-block 1 --glrd-grid2d 1          8 and 64 nodes: balance's effect
# Nodes 4 8 16 32 64 128, two passes.  Partition: skx-dev up to 16 nodes, skx above; 2 h each.
# skx-dev takes at most 4 queued jobs per user: the script submits in priority order (8, 4, 16 on
# skx-dev; then 32, 64, 128 on skx), reports every refusal and carries on; rerun later with
# SKIP_SUBMITTED=1 to submit the refused ones as slots free.
#   bash run.sh                  everything
#   NODES="8 64" PASSES=1 ...    subsets;  DRY=1 to look first (login node)
# Per job: run_<variant>.log (the [PENCIL-GLRD-TIME] breakdown, [PENCIL-GLRD-BAL], [PENCIL-B] loaded
# fingerprint = DEV1's), logview_<variant>.txt (-log_view), mem_node0.txt.  Read-out: readout.py /
# plot_scaling.py here, against DEV1.
# The binary: tag E worktrees ($WORK/ymir-uqice-E, $WORK/lgpsf-hessian-E); LGA_YMIR_REPO /
# LGA_LGH_REPO override.
set -e
export LGA_YMIR_REPO="${LGA_YMIR_REPO:-$WORK/ymir-uqice-E}" LGA_LGH_REPO="${LGA_LGH_REPO:-$WORK/lgpsf-hessian-E}"
HERE="$(cd "$(dirname "$0")" && pwd)"; source "$HERE/../common/env.sh"; source "$HERE/../common/flags.sh"
source "$HERE/../common/manifest.sh"; source "$HERE/../common/submit.sh"
lga_require_flags pencil-load-B glr-balance glr-matvec-block "PENCIL-GLRD-BAL" "PENCIL-GLRD-TIME"
G=1e-2; K=50; CACHE=21800; NODES="${NODES:-8 4 16 32 64 128}"; PASSES="${PASSES:-1 2}"
BETA="$LGA_RES/A1_smoke_lgpsf/g1e-2/beta/beta.petsc"; [ -f "$BETA" ] || { echo "no A1 MAP at $BETA" >&2; exit 1; }
B="$LGA_RES/DEV1_glr_scaling/fit/B.petsc"; [ -f "$B" ] || { echo "no DEV1 B at $B" >&2; exit 1; }
INI=$(lga_ini antarctica_options_real_h1exp_albmap75.ini)
MV="$LGA_RES/common/ini/petsc.neumann_opt_local_tightface_cg_memview"
{ cat "$LGA_RES/common/ini/petsc.neumann_opt_local_tightface_cg"; printf "\n  -memory_view\n"; } > "$MV.tmp" && mv "$MV.tmp" "$MV"
COMMON="-o $INI --reg-alpha $G --PETSc:file $MV $FLAGS_PROBLEM --load-beta $BETA --optim-maxiter 1 --cg-maxiter 1 --strategy 0 --sfn 0 --full-hessian 0 --pencil-prec 1 --pencil-k $K --pencil-build-gn 1 $FLAGS_PENCIL --glr-adapt 0 --pencil-cache $CACHE --pencil-load-B $B"
declare -A VAR=(
  [main]="--glr-balance 1 --glr-matvec-block 1 --glrd-grid2d 1"
  [noblk]="--glr-balance 1 --glr-matvec-block 0 --glrd-grid2d 1"
  [nobal]="--glr-balance 0 --glr-matvec-block 1 --glrd-grid2d 1"
)
REP="PENCIL-B\]|PENCIL-GLRD\] iter|PENCIL-GLRD-BAL\] iter 0 step 1|PENCIL-GLRD-TIME\] iter 0 step 1 ell|TIME\] iter 0 pencil build|process memory"
DONE="PENCIL-GLRD-TIME\] iter 0 step 1 row zs_local"
part () { [ "$1" -le 16 ] && echo skx-dev || echo skx; }

job () {   # job <nodes> <pass>
  # not "n": write_manifest loops over a global n, which would overwrite it
  local nn=$1 p=$2 D ranks variants v cmds=""
  D="$HERE/n$(printf %03d $nn)_p$p"; ranks=$((48 * nn))
  if grep -q "^job [0-9]* submitted" "$D/manifest.md" 2>/dev/null; then
    [ "${SKIP_SUBMITTED:-0}" = 1 ] && { echo "skip (already submitted): $D"; return 0; }
    echo "$D already has a submitted job (manifest.md); SKIP_SUBMITTED=1 to skip" >&2; return 1
  fi
  mkdir -p "$D"
  variants="main"; { [ "$nn" = 8 ] || [ "$nn" = 64 ]; } && variants="main noblk nobal"
  {
    echo "export LGA_YMIR_REPO=\"$YMIR_REPO\" LGA_LGH_REPO=\"$LGH_REPO\""
    echo "source \"$LGA_RES/common/env.sh\""
    echo "export OMP_NUM_THREADS=1 MKL_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1"
    echo "export LGA_GLR_CHECK=0   # development variants (balance, fixed ell): skip the paper GLR check"
    echo "lga_env_check \"$D\" || exit 1"
    echo "cd \"\$BUILD_DIR/example/antarctica\" && mkdir -p data"
    echo "( while :; do echo \"\$(date +%s) \$(free -m | awk '/^Mem:/{print \$3}')\"; sleep 10; done > $D/mem_node0.txt ) &"
    echo "fail=0"
    for v in $variants; do
      echo "echo \"=== variant $v: ${VAR[$v]}\""
      echo "export PETSC_OPTIONS=\"-log_view :$D/logview_$v.txt\""
      echo "ibrun -n $ranks ./ant_map_solve $COMMON ${VAR[$v]} > \"$D/run_$v.log\" 2>&1 || true"
      echo "grep -hE \"$REP\" \"$D/run_$v.log\" | cut -c1-220"
      echo "lga_check_config \"$D/run_$v.log\" $G 1 > \"$D/config_check_$v.txt\" 2>&1 || { echo \"CONFIG CHECK FAILED ($v)\"; cat \"$D/config_check_$v.txt\"; fail=1; }"
      echo "grep -qE \"$DONE\" \"$D/run_$v.log\" || { echo \"variant $v did not finish\"; tail -30 \"$D/run_$v.log\"; fail=1; }"
      cmds="$cmds
ibrun -n $ranks ./ant_map_solve $COMMON ${VAR[$v]}"
    done
    echo "exit \$fail"
  } > "$D/body.sh"
  MANIFEST_GAMMA=$G MANIFEST_INPUTS=("$INI" "$MV" "$BETA" "$B")
  MANIFEST_NOTES=("DEV2 (development, not a paper run): GLR build, B loaded from DEV1, ell $((CACHE + 200)) one-shot, gamma $G, $nn nodes, pass $p, variants: $variants")
  write_manifest "$D" "$nn" "$ranks" 02:00:00 "$cmds"
  PARTITION=$(part $nn) submit_job "$D" "$nn" "$ranks" 02:00:00 "DEV2-n$nn-p$p" "$D/body.sh"
}
refused=""
for nodes in $NODES; do for pass in $PASSES; do
  job "$nodes" "$pass" || refused="$refused n$nodes-p$pass"
done; done
[ -z "$refused" ] || echo "NOT SUBMITTED:$refused -- rerun with SKIP_SUBMITTED=1 when skx-dev has slots"
