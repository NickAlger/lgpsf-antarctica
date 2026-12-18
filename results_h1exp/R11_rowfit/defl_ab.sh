#!/bin/bash
# defl_ab.sh -- the TACC test of the GLR extension fix (2026-10-15).  Diagnosis under test: at gamma 1e-3 every tag J build climbs
# the fixed ladder 4k -> 8k -> 16k -> 32k -> 48k by INCREMENTAL extension; once the old basis holds the dominant modes, a new
# block's power pass (internal orthonormalization only) leaves the new columns numerically inside the old span, BCGS2 cannot make
# them orthogonal to it to O(eps), the kept basis U loses orthonormality against the stiffest modes, and the GLR inverse
# (positive only while the defect between two kept directions stays below ~c / sqrt(lam_i lam_j), 5.6e-9 at lam_max 1.8e8) goes
# indefinite: DIVERGED_INDEFINITE_PC.  The fix: --glr-extend-deflate 1 (lgpsf-hessian extend_deflate, the new default) runs the
# power pass on the complement of the old basis.  Laptop record: (maintainer's notes, not public).
#
# TWO jobs, identical but for the arm, both on the -L binary (environment/70-71), both replaying the probe of job 3602137 (the -K
# binary): iterate 77 of B1_sweep/g1e-3 with that iteration's probe seed, the full-Hessian phase from iteration 1 (two builds at
# the 48,000 ceiling, each followed by lgh_glr_check_basis over every kept column), 4 Newton iterations with [PC-WATCH]:
#   arm defl0 = tags G-J's extension (the diagnosis' control: the defect and the INDEFINITE_PC should appear)
#   arm defl1 = the fix (the defect gone, the preconditioner positive)
# Both print the old x new block of Q^T Q after every rung ("ext" on [PENCIL-GLRD-ADAPT]).  24 nodes, skx, 4 h each (3 h for
# 3602137; the fix adds ~2 projection sweeps per rung and the check one GEMM sweep, ~+10 min per build).
#   bash R11_rowfit/defl_ab.sh            (DRY=1 to look first; ARMS="1" to submit one arm; WALL=, IT=, PSEED= override)
# Read-out: R11_rowfit/defl_verdict.sh after `common/sync.sh R11_rowfit/g1e-3_it77_probe_V4_defl0` (and _defl1).
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
# the -L trees ALWAYS (2026-10-15: a shell still exporting LGA_YMIR_REPO=...-K from the diag-basis-K probe recipe won over a
# ${LGA_YMIR_REPO:-...} default, and run.sh refused the -K binary); DEFL_YMIR_REPO / DEFL_LGH_REPO override
export LGA_YMIR_REPO="${DEFL_YMIR_REPO:-$WORK/ymir-uqice-L}" LGA_LGH_REPO="${DEFL_LGH_REPO:-$WORK/lgpsf-hessian-L}"
echo "defl_ab: ymir $LGA_YMIR_REPO ($(git -C "$LGA_YMIR_REPO" rev-parse --short=8 HEAD 2>/dev/null)), lgpsf-hessian $LGA_LGH_REPO ($(git -C "$LGA_LGH_REPO" rev-parse --short=7 HEAD 2>/dev/null)); expect d994b28f / 6182183"
for a in ${ARMS:-0 1}; do
  MODE=probe GAMMA=1e-3 IT="${IT:-77}" PSEED="${PSEED:-20260882}" FULL=1 DEFL=$a WALL="${WALL:-04:00:00}" \
    bash "$HERE/run.sh"
done
