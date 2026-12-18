#!/bin/bash
# table.sh -- T4, the condition-number table, at ONE MAP (Nick, 2026-10-05; it replaces "each column at its
# own gamma's MAP", waveC.sh's old C3 and waveD.sh's adopted column):
#   BETA=<the adopted gamma's MAP> bash R6_spectra/table.sh          DRY=1 looks first
#   GAMMAS="1e0 1e-1" BETA=... bash R6_spectra/table.sh              a subset of the columns
# 4 gammas (1e0 1e-1 1e-2 1e-3) x 5 preconditioners on the GAUSS-NEWTON Hessian = 20 loose kappa runs (inc-rtol
# 1e-4, the stopping rule, the tight check: SPECTRAL-PLAN), every one at the SAME beta; only the regularization
# weight changes.  The full-Hessian block was dropped on 2026-10-05 (Nick): condition numbers and PCG are
# reported for the Gauss-Newton Hessian, which is positive definite at any field and any gamma; the full Hessian
# keeps its type-2 spectrum and, in T1, the CG counts of the real full-Newton solves.  HESSIANS="gn full"
# brings the block back.  Directories R6_spectra/g<gamma>/<pair>_lanczos; a directory that already has a run is
# skipped, so the script can be rerun.  Nodes: 24 for every pair (run.sh, 2026-10-26); probe counts 10 / 25 / 55 / 100 (Nick, 2026-10-26).
# Things to know when reading the result (dev/H1EXP-HANDOFF.md, 2026-10-05):
#   - the REG rows scale exactly with gamma at a fixed beta, mu(g) - 1 = (g0 / g)(mu(g0) - 1): the REG jobs
#     away from the adopted gamma are a check of the driver, not new information;
#   - (only with HESSIANS="gn full") at gamma below the adopted one the full Hessian need not be positive
#     definite at this beta.  The driver flags a theta_min <= 0 in an LGPSF pair; REG's bottom is not computed
#     (its lambda_min is taken as 1), so a flag in ANY LGPSF pair of a (Hessian, gamma) flags that column's REG
#     entry too (dev/SPECTRAL-PLAN.md, the 2026-10-05 note);
#   - at 1e-3 the low-rank sketch hits the 48,000 ceiling (as in production at that gamma).
set -e
BETA="${BETA:?set BETA=<the MAP of the adopted gamma: B1_sweep/g1e-2/beta/beta.petsc or the median repeat>}"
GAMMAS="${GAMMAS:-1e0 1e-1 1e-2 1e-3}"
HERE="$(cd "$(dirname "$0")" && pwd)"
[ -f "$BETA" ] || { echo "no MAP at $BETA" >&2; exit 1; }
for g in $GAMMAS; do for h in ${HESSIANS:-gn}; do for p in reg lg10 lg25 lg55 lg100; do
  # every mode variable is pinned, so nothing exported in the caller's shell (K, MODE, INC_RTOL, ...) leaks in
  PAIR="${h}_$p" GAMMA="$g" BETA="$BETA" MODE=lanczos INC_RTOL=1e-4 K="${TABLE_K:-200}" RHS=random SEGMENTS=1 RESTART=0 \
    WALL="${R6B_WALL:-05:00:00}" SKIP_SUBMITTED=1 bash "$HERE/run.sh"
done; done; done
[ "${DRY:-0}" = 1 ] && echo "(DRY) nothing submitted"
exit 0
