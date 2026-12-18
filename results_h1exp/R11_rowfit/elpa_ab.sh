#!/bin/bash
# elpa_ab.sh -- the ELPA arm of the kept-basis defect probe (2026-10-18; dev/H1EXP-HANDOFF.md START HERE 2026-10-18 evening).  Runs
# ONLY if J1 (orth_ab.sh, job 3611326) indicts V, the eigenvectors of MKL's pdsyevd: the same replay of iterate 77 of
# B1_sweep/g1e-3 (one build at the 48k ceiling, the basis check over all kept columns, ITS = 3 Newton iterations with [PC-WATCH],
# the run's forcing, the solves at rtol 0.02, [GLR-DIAG] on) with the GLR's T eigendecomposed by ELPA (lgpsf-hessian eigsolver 2,
# ELPA 2026.02.002 two-stage on the near-square 32 x 36 grid; nb 64) instead of MKL's pdsyevd on 1 x 1152.  The -N binary
# (environment/74 ELPA, 75 worktrees, 76 build).  Verdict: [GLR-BASIS] |U^T U - I| max (J1's 2e-2 against ELPA's), [GLR-DIAG]
# elpa2's eigenvector columns, and the solves' reasons at rtol 0.02 (orth_verdict.sh on the directory).
# 24 nodes, skx, 3 h.   bash R11_rowfit/elpa_ab.sh      (DRY=1 to look first; EIG=0 for the control on the same binary; WALL=, ITS=, CAP=, NB= override)
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
export LGA_YMIR_REPO="${ELPA_YMIR_REPO:-$WORK/ymir-uqice-N}" LGA_LGH_REPO="${ELPA_LGH_REPO:-$WORK/lgpsf-hessian-N}"
echo "elpa_ab: ymir $LGA_YMIR_REPO ($(git -C "$LGA_YMIR_REPO" rev-parse --short=8 HEAD 2>/dev/null)), lgpsf-hessian $LGA_LGH_REPO ($(git -C "$LGA_LGH_REPO" rev-parse --short=7 HEAD 2>/dev/null)); expect the diag-elpa-N heads"
MODE=probe GAMMA=1e-3 IT="${IT:-77}" PSEED="${PSEED:-20260882}" FULL=0 ITS="${ITS:-3}" DIAG=1 NB="${NB:-64}" DEFL= CAP="${CAP:-0.02}" EIG="${EIG:-2}" \
  OUT=g1e-3_it77_elpa WALL="${WALL:-03:00:00}" bash "$HERE/run.sh"
