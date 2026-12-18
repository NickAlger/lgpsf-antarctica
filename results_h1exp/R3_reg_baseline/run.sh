#!/bin/bash
# R3 -- THE REG BASELINE (dev/CAMPAIGN-PLAN-2026-10-10.md D9 / D13; tag H): albmap_40 on 24 NODES, the same as the LGPSF runs (Nick,
# 2026-10-11: matched for fairness -- F1 / T1 / T2 compare wall clock; the review had flagged 12 nodes as a bias towards our
# method), ONE 48 h run, submitted AFTER read-out A at the gamma Nick chooses from the L-curve and the MAP renders (the sweep
# gates everything that depends on gamma).  The tag G run on albmap_75 (8 nodes, 2026-10-05) is the record in g1e-2_tagG
# (`bash ../retire_tagG.sh` first).  MESH=albmap75 / NODES=8 reproduce the old setup.
# It needs only the adopted gamma, not the MAP.  SINCE 2026-10-05 (Nick) IT IS
# ONE 48 h RUN BY DEFAULT (SEGMENTS=1): no restart inside the timing record.  The text below describes the
# chain, which SEGMENTS=2 or more still gives:
# REG-GN-FN, regularization preconditioning with the identical outer loop (GN -> full Hessian at
# rel_g 1e-1, same forcing, line search, CG cap 300), cold start, toward rel_g 1e-5 within a TIME
# budget of two 48 h segments (96 h; Nick, 2026-09-28: once every CG solve hits the 300 cap the cost
# curve is a straight line on a log scale and the behaviour is clear), as a CHAIN of segments
# submitted at once, each waiting on the previous one (afterany).  The iteration budget
# TOTAL_ITERS (default 250 since 2026-10-10; 60 before) is set high so that the walltime binds, not the count:
#   bash run.sh <gamma>                         SEGMENTS=1 (default since 2026-10-05, Nick: ONE 48 h run,
#                                               no restart inside the timing record) -> g<gamma>/seg1/
#   SEGMENTS=2 bash run.sh <gamma>              the two-segment chain of the 2026-09-28 plan, if ever wanted
#   DRY=1 bash run.sh <gamma>
# A segment n > 1 decides AT RUN TIME (NEWTON_PRELUDE, so the chain needs no login session between
# segments): the latest earlier segment with a run.log is the one to continue; if it converged
# (last gradient norm < 1e-5 x the forcing reference of seg1) or the budget is spent, this segment
# exits at once (a few seconds of node time); otherwise it restarts from that segment's last
# banked iterate with --forcing-g0 <seg1's reference> (termination, forcing and the rel_g switch
# keep seg1's definition), --iter-offset <iterations done> (the line-search rule continues), the
# remaining budget, and --strategy-stage3-iter 0 if any earlier segment had switched to the full
# Hessian.  --strategy-cg-budget 0: the budget trigger decides pencil rebuilds and would otherwise
# stop every REG solve at kmin.  The restart's own initial state + adjoint solves are subtracted
# from R3's totals by tools/diag_tables.py (parse_segments; seg paths joined with '+').
set -e
G="${1:?usage: bash run.sh <gamma>  (the adopted gamma)}"
SEGMENTS="${SEGMENTS:-1}"; TOTAL_ITERS="${TOTAL_ITERS:-250}"   # 250 since 2026-10-10 (Nick; was 60): the wall binds, never the count
HERE="$(cd "$(dirname "$0")" && pwd)"; source "$HERE/../common/env.sh"; source "$HERE/../common/flags.sh"
source "$HERE/../common/manifest.sh"; source "$HERE/../common/submit.sh"; source "$HERE/../common/newton_run.sh"
lga_require_flags '\[CONFIG\] beta-type' delta_eff forcing-g0 strategy-cg-budget iter-offset "transition without a pencil"
case "$YMIR_REPO" in *-tagM) ;; *) echo "REFUSING: YMIR_REPO=$YMIR_REPO is not the tag M worktree (a stale LGA_YMIR_REPO / LGA_LGH_REPO / LGA_LGPSF_REPO export in this shell? unset them)" >&2; exit 1;; esac
export NEWTON_POPTS="$(MEMLOG=1 lga_popts "$LGA_RES/common/ini/petsc.neumann_opt_local_tightface_cg_logview")"   # -memory_view: PETSc's peak over ALL ranks in the log (mem_node0.txt samples the head node only)
MESH="${MESH:-albmap40}"; N="${NODES:-24}"
CONN="$ANT/meshes/ymir_${MESH/albmap/albmap_}_noshelves.p8c"; [ -f "$CONN" ] || { echo "no mesh $CONN" >&2; exit 1; }
export NEWTON_CONN="$CONN" NEWTON_NODES=$N NEWTON_RANKS=$((48 * N)) NEWTON_MEMLOG=1
export NEWTON_GATE="$LGA_RES/G0_gate/verdict.txt"   # self-gated like the sweep (both go in together after the gate)
GD="$HERE/g$G"
BASE="--pencil-prec 0 --pencil-engine 0 --strategy-cg-budget 0 --sfn 0 --strategy-stage3-relg 1e-1 --optim-rtol 1e-5"
unset SBATCH_DEP
for n in $(seq 1 "$SEGMENTS"); do
  if [ "$n" = 1 ]; then
    MANIFEST_NOTES=("wave B (tag H; after read-out A), R3 REG baseline segment 1 of $SEGMENTS, $MESH, $N nodes (= the LGPSF runs), gamma $G, cold start, budget $TOTAL_ITERS iterations (the wall binds)")
    NEWTON_PRELUDE="" \
      newton_job "$GD/seg1" "R3-g$G-s1" 48:00:00 "$G" "$BASE --optim-maxiter $TOTAL_ITERS"
  else
    PRE=$(cat <<PRELUDE
# ---- R3 restart logic (run time) ----
P=""; for s in \$(seq $((n-1)) -1 1); do [ -f "$GD/seg\$s/run.log" ] && { P="$GD/seg\$s"; break; }; done
[ -n "\$P" ] || { echo "R3 seg$n: no earlier segment has a run.log -- nothing to continue"; exit 1; }
G0=\$(grep -m1 "Forcing gradient norm reference" "$GD/seg1/run.log" | awk '{print \$NF}')
[ -n "\$G0" ] || { echo "R3 seg$n: no forcing reference in seg1/run.log"; exit 1; }
LASTG=\$(grep "Gradient norm:" "\$P/run.log" | tail -1 | awk '{print \$NF}')
if awk -v g="\$LASTG" -v g0="\$G0" 'BEGIN{exit !(g != "" && g < 1e-5 * g0)}'; then
  echo "R3 seg$n: converged in \$P (|g| \$LASTG < 1e-5 x \$G0) -- nothing to do"; exit 0
fi
DONE=0; for s in \$(seq 1 $((n-1))); do L=\$(ls -v "$GD/seg\$s"/beta/beta.petsc.it[0-9]* 2>/dev/null | grep -v '\.info\$' | tail -1); [ -n "\$L" ] && DONE=\$((DONE + 10#\${L##*.it})); done   # ls -v: it100+ sorts after it99 (cap 250)
LEFT=\$(( $TOTAL_ITERS - DONE ))
[ "\$LEFT" -gt 0 ] || { echo "R3 seg$n: the budget of $TOTAL_ITERS iterations is spent -- nothing to do"; exit 0; }
PBETA=\$(ls -v "\$P"/beta/beta.petsc.it[0-9]* 2>/dev/null | grep -v '\.info\$' | tail -1)
[ -n "\$PBETA" ] || { echo "R3 seg$n: \$P has no banked iterate"; exit 1; }
EXTRA_RUNTIME="--optim-maxiter \$LEFT --load-beta \$PBETA --forcing-g0 \$G0 --iter-offset \$DONE"
if grep -qh "\[PHASE\] iter [0-9]*: strategy stage-3 transition" "$GD"/seg*/run.log 2>/dev/null; then
  EXTRA_RUNTIME="\$EXTRA_RUNTIME --strategy-stage3-iter 0"
fi
echo "R3 seg$n: restart from \$PBETA; \$DONE iterations done, \$LEFT left; forcing reference \$G0; runtime flags: \$EXTRA_RUNTIME"
PRELUDE
)
    MANIFEST_NOTES=("R3 segment $n of $SEGMENTS, $MESH, $N nodes, gamma $G, restart decided at run time (see body.sh)")
    NEWTON_PRELUDE="$PRE" \
      newton_job "$GD/seg$n" "R3-g$G-s$n" 48:00:00 "$G" "$BASE"
  fi
  if [ -n "${LGA_LAST_JOB:-}" ]; then export SBATCH_DEP="afterany:$LGA_LAST_JOB"; fi
done
