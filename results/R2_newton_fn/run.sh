#!/bin/bash
# R2 -- LGPSF-GN-FN, THE PAPER'S METHOD (2026-09-20: the saddle-free arm R1 left the paper;
# FN is the textbook method and its cost was within R1's spread).  The pencil from
# iteration 0, GN -> full Hessian at rel_g 1e-1, preconditioned CG in both phases, cold
# start, to rel_g < 1e-5.  SIX repeats in two families (Nick, 2026-09-20):
#   reps 1, 3, 4, 5, 6   five DIFFERENT probe seeds: the spread a user would see
#   reps 1, 2            the SAME seed: run-to-run rounding alone (R0 located it in the row fit)
# The headline spread, the median run (by total linearized Stokes solves) that T1 / F1 / T2 /
# F4 / F5 show, and the MAP every build-only run starts from all come from the five seeds.
#   REP=3 bash run.sh ; REP=4 bash run.sh ; ...                      (login node)
# The seed is passed explicitly (even the default) so the [INVOCATION] line and the
# manifest record it; SEED=<n> overrides the table below.
set -e
REP="${REP:?set REP=1|2|3|4|5|6}"
case "$REP" in 1|2) DEFSEED=20260805;; 3) DEFSEED=20260806;; 4) DEFSEED=20260807;; 5) DEFSEED=20260808;; 6) DEFSEED=20260809;; *) echo "REP must be 1..6" >&2; exit 1;; esac
SEED="${SEED:-$DEFSEED}"
HERE="$(cd "$(dirname "$0")" && pwd)"; source "$HERE/../common/env.sh"; source "$HERE/../common/flags.sh"
source "$HERE/../common/manifest.sh"; source "$HERE/../common/submit.sh"; source "$HERE/../common/newton_run.sh"
lga_require_flags "FALLBACK solve, rate not judged" strategy-stage3-relg pencil-seed
D="$HERE/rep$REP"; mkdir -p "$D"
MANIFEST_NOTES=("probe seed $SEED (rep $REP; reps 1,2 share 20260805; reps 3-6 are 20260806..09)")
newton_job "$D" "R2-rep$REP" 36:00:00 "--pencil-prec 1 --sfn 0 --strategy-stage3-relg 1e-1 --optim-rtol 1e-5 --pencil-seed $SEED"
