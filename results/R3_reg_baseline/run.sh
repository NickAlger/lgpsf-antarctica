#!/bin/bash
# R3 -- REG-GN-FN: regularization preconditioning, the identical outer loop (GN -> full
# Hessian at rel_g 1e-1, same forcing, line search, cap 300), CG inner solve, 25 Newton
# iterations as the budget, in chained 48 h segments:
#   SEG=1 bash run.sh                       cold start
#   SEG=2 bash run.sh                       restarts from seg1's latest beta (after seg1 ENDS)
#   SEG=3 bash run.sh
# A restart needs the ORIGINAL run's first gradient norm for the forcing reference
# (--forcing-g0), read from seg1's log, and the iteration budget reduced by what was done.
# --strategy-cg-budget 0: the budget trigger exists to decide pencil rebuilds and would
# otherwise stop every solve at kmin.  If a segment had switched to the full Hessian before
# it ended (a "[PHASE] ... stage-3 transition" line in its log), the next one starts in
# stage 3: the script detects that and adds --strategy-stage3-iter 0.  (Needs ymir with the
# no-pencil stage transition, 2026-09-17; before it a REG run could never switch.)
set -e
SEG="${SEG:?set SEG=1|2|3}"; TOTAL_ITERS=25
HERE="$(cd "$(dirname "$0")" && pwd)"; source "$HERE/../common/env.sh"; source "$HERE/../common/flags.sh"
source "$HERE/../common/manifest.sh"; source "$HERE/../common/submit.sh"; source "$HERE/../common/newton_run.sh"
lga_require_flags forcing-g0 strategy-cg-budget iter-offset "transition without a pencil"
D="$HERE/seg$SEG"; mkdir -p "$D"
EXTRA="--pencil-prec 0 --pencil-engine 0 --strategy-cg-budget 0 --sfn 0 --strategy-stage3-relg 1e-1 --optim-rtol 1e-5"
if [ "$SEG" = 1 ]; then
  EXTRA="$EXTRA --optim-maxiter $TOTAL_ITERS"
else
  P="$HERE/seg$((SEG-1))"; PLOG="$P/run.log"
  # the bank names the iterate AFTER each completed iteration (.itNN written at the top of
  # iteration NN); restart from the LAST one and count what was done from the bank, not
  # from log stamps, which can be one ahead of the saved beta (review finding)
  PBETA=$(ls "$P"/beta/beta.petsc.it[0-9][0-9] 2>/dev/null | sort | tail -1)
  [ -f "$PLOG" ] && [ -n "$PBETA" ] || { echo "previous segment has no log or no bank: $P" >&2; exit 1; }
  G0="${G0:-$(grep -m1 "Forcing gradient norm reference" "$HERE/seg1/run.log" | awk '{print $NF}')}"
  [ -n "$G0" ] || { echo "cannot read the forcing reference from seg1/run.log; set G0" >&2; exit 1; }
  DONE=0; for s in $(seq 1 $((SEG-1))); do L=$(ls "$HERE/seg$s"/beta/beta.petsc.it[0-9][0-9] 2>/dev/null | sort | tail -1); DONE=$((DONE + 10#${L##*.it})); done
  LEFT=$((TOTAL_ITERS - DONE)); [ "$LEFT" -gt 0 ] || { echo "the $TOTAL_ITERS iterations are done" >&2; exit 1; }
  echo "restart: $DONE iterations done, $LEFT left, forcing reference $G0, from $PBETA"
  # --iter-offset: the line search starts at alpha 0.5 for the first three iterations of a
  # RUN; with the offset the restarted run continues the unbroken rule (ymir c52a569f)
  EXTRA="$EXTRA --optim-maxiter $LEFT --load-beta $PBETA --forcing-g0 $G0 --iter-offset $DONE"
  if grep -q "\[PHASE\] iter [0-9]*: strategy stage-3 transition" "$PLOG"; then
    echo "previous segment had switched to the full Hessian: restarting in stage 3"
    EXTRA="$EXTRA --strategy-stage3-iter 0"
  fi
  MANIFEST_EXTRA_INPUTS=("$PBETA")
fi
newton_job "$D" "R3-seg$SEG" 48:00:00 "$EXTRA"
