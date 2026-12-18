#!/bin/bash
# orth_ab.sh -- where does the kept-basis defect come from?  (2026-10-16.)  The A/B of the extension fix (defl_ab.sh) found, on the
# replay of iterate 77 of B1_sweep/g1e-3 (the build that preceded a flagged solve in the run), |U^T U - I| = 2e-2 in the kept
# basis U = Q V (low-|lam| Ritz columns, ~37-38k of 43.9k) in BOTH arms, while the old x new block of Q^T Q was 1e-16.  Two
# candidates: Q within a block (CholQR inside BCGS2, a silent jitter path) or V (MKL pdsyevd at n 48000 on a 1 x 1152 grid, 402
# ranks owning no block of T).  The laptop reproduces neither.
#
# TWO jobs, identical but for the ScaLAPACK block size, both on the -M binary (environment/72-73; the extension at tags G-J's
# default), both replaying that build (iterate 77, its probe seed, FULL=0: one build at the 48k ceiling, the basis check over all
# kept columns, ITS = 2 Newton iterations with [PC-WATCH]) with the RUN'S FORCING (--forcing-g0 from B1_sweep/g1e-3/run.log, so the
# solves run at rtol ~2e-2 as the run's did, not at the cap 0.5 of the earlier probes) and [GLR-DIAG] on:
#   nb 64 = production: [GLR-DIAG] says whether Q (a BCGS2 block against itself / the columns before it, the jitter) or V (the
#           eigenvector columns' norms and |V^T V x - x| right after pdsyevd) carries the defect;
#   nb 32 = 1500 blocks >= 1152 ranks, no rank without a block of T: if V carries it, does the layout trigger it?
# 24 nodes, skx, 3 h each (one build ~75 min + the check ~30 min + two solves ~20 min + the diagnostics ~10 min).
#   bash R11_rowfit/orth_ab.sh            (DRY=1 to look first; NBS="64" for one arm; WALL=, IT=, PSEED=, ITS= override)
#   CAP=0.02 (2026-10-18): the solves at rtol 0.02 (run.sh's CAP; the directory gets _cap0.02) -- REQUIRED to see the flag: every
#   probe before ran its solves at the cap 0.5 (2 CG iterations), --forcing-g0 does not tighten a cold restart's iteration 0.
# Read-out: R11_rowfit/orth_verdict.sh after `common/sync.sh R11_rowfit/g1e-3_it77_orth_probe_V4_nb64` (and _nb32).
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
# the -M trees ALWAYS (a stale LGA_YMIR_REPO export must not pick another binary; ORTH_YMIR_REPO / ORTH_LGH_REPO override)
export LGA_YMIR_REPO="${ORTH_YMIR_REPO:-$WORK/ymir-uqice-M}" LGA_LGH_REPO="${ORTH_LGH_REPO:-$WORK/lgpsf-hessian-M}"
echo "orth_ab: ymir $LGA_YMIR_REPO ($(git -C "$LGA_YMIR_REPO" rev-parse --short=8 HEAD 2>/dev/null)), lgpsf-hessian $LGA_LGH_REPO ($(git -C "$LGA_LGH_REPO" rev-parse --short=7 HEAD 2>/dev/null)); expect 0bf9810c / e51ac18"
for nb in ${NBS:-64 32}; do
  MODE=probe GAMMA=1e-3 IT="${IT:-77}" PSEED="${PSEED:-20260882}" FULL=0 ITS="${ITS:-2}" DIAG=1 NB=$nb DEFL= CAP="${CAP:-}" \
    OUT=g1e-3_it77_orth WALL="${WALL:-03:00:00}" bash "$HERE/run.sh"
done
