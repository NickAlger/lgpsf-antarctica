#!/bin/bash
# B1 continuation (2026-10-05): carry on a sweep run that stopped at the Newton iteration cap (or at the
# walltime) from its own bank, as a new segment g<gamma>_seg<n> next to g<gamma>.
#   GAMMAS="1e-3 3.16e-4" bash continue.sh           60 more iterations each (MORE), 48 h (WALL)
#   GAMMAS=3.16e-4 MORE=120 bash continue.sh
#   DRY=1 GAMMAS=... bash continue.sh                manifests + job scripts, no sbatch
#
# ymir has no checkpoint of the optimizer: a continuation is a WARM RESTART.  What carries over:
#   --load-beta       the last banked iterate (beta.petsc.itNN = the parameter after NN iterations)
#   --forcing-g0      the cold start's gradient norm ("Forcing gradient norm reference" in the first
#                     segment's log): the 1e-5 test, the forcing term and the switch to the full Hessian
#                     keep their reference
#   --iter-offset     the line search's first-three-iterations rule is not replayed
#   --pencil-seed     base + iterations done, so the probe seeds continue the sequence (seed + iteration)
# What does not (dev/H1EXP-HANDOFF.md, "Continuing a capped run"):
#   - the preconditioner: rebuilt at the restart iterate (iteration 0 of the segment), and built AGAIN at
#     iteration 1 if the run was past the switch (the stage machine starts every run in the Gauss-Newton
#     stage and moves to the full Hessian one iteration later, with the build that goes with the switch);
#   - the first step: Gauss-Newton, CG tolerance 0.5 (--cg-rtol-init), whatever the stage was;
#   - the velocity: the first state solve starts cold (nonlinear cap 30; a later solve warm-starts from it).
# From iteration 2 on the segment runs the same algorithm as an uninterrupted run would.
# The tools join the segments: <dir>/run.log+<dir>_seg2/run.log (tools/diag_tables.py parse_any).
set -e
GAMMAS="${GAMMAS:?set GAMMAS, e.g. GAMMAS=\"1e-3 3.16e-4\"}"; MORE="${MORE:-60}"; SEED0=20260805
HERE="$(cd "$(dirname "$0")" && pwd)"; source "$HERE/../common/env.sh"; source "$HERE/../common/flags.sh"
source "$HERE/../common/manifest.sh"; source "$HERE/../common/submit.sh"; source "$HERE/../common/newton_run.sh"
lga_require_flags forcing-g0 iter-offset load-beta strategy-stage3-relg pencil-seed
# (the "|| true": env.sh sets pipefail, and a glob without a match made ls fail and this script exit in
# silence for any run with fewer than 100 iterations -- found in review, 2026-10-05)
last_bank () { { ls "$1"/beta/ 2>/dev/null | grep -E '^beta\.petsc\.it[0-9]+$' | sort -V | tail -1 | sed "s#^#$1/beta/#"; } || true; }
for G in $GAMMAS; do
  FIRST="$HERE/g$G"; [ -f "$FIRST/run.log" ] || { echo "no first segment at $FIRST" >&2; exit 1; }
  # the segments so far: g<gamma>, g<gamma>_seg2, ...; the new one is the first that does not exist
  SEGS=("$FIRST"); N=2; while [ -d "$HERE/g${G}_seg$N" ]; do SEGS+=("$HERE/g${G}_seg$N"); N=$((N + 1)); done
  D="$HERE/g${G}_seg$N"; P="${SEGS[-1]}"
  # count what was done from the banks, not from log stamps (a killed run's log can be one ahead)
  DONE=0; for S in "${SEGS[@]}"; do B=$(last_bank "$S"); [ -n "$B" ] || { echo "no bank in $S" >&2; exit 1; }; DONE=$((DONE + 10#${B##*.it})); done
  PBETA=$(last_bank "$P")
  G0=$(grep -m1 "Forcing gradient norm reference" "$FIRST/run.log" | awk '{print $NF}')
  [ -n "$G0" ] || { echo "cannot read the forcing reference from $FIRST/run.log" >&2; exit 1; }
  if squeue -u "$USER" -h -o "%j" 2>/dev/null | grep -q "^B1-g$G"; then echo "a B1-g$G job is still in the queue: not continuing $G" >&2; exit 1; fi
  echo "gamma $G: segment $N from $PBETA ($DONE iterations done), $MORE more, forcing reference $G0, probe seed $((SEED0 + DONE))"
  MANIFEST_NOTES=("wave B sweep (B1), gamma $G, CONTINUATION segment $N: warm restart from $(basename "$P")/beta/$(basename "$PBETA") after $DONE iterations, $MORE more; cold-start reference |g0| = $G0")
  MANIFEST_EXTRA_INPUTS=("$PBETA")
  NEWTON_GATE="$LGA_RES/G0_gate/verdict.txt" \
  newton_job "$D" "B1-g$G-s$N" "${WALL:-48:00:00}" "$G" "--pencil-prec 1 --sfn 0 --strategy-stage3-relg 1e-1 --optim-rtol 1e-5 --pencil-seed $((SEED0 + DONE)) --optim-maxiter $MORE --load-beta $PBETA --forcing-g0 $G0 --iter-offset $DONE"
done
