#!/bin/bash
# waveC.sh -- submit WAVE C (dev/archive/WAVES-PLAN.md), after read-out B:
#   bash waveC.sh <adopted gamma>            e.g.  bash waveC.sh 1e-2          DRY=1 looks first
# C1  R2 x 6 at the adopted gamma          (R2_newton_fn/g<gamma>/rep1..6; 8 nodes, 12 h requested)
# C2  R3, REG at the adopted gamma         (R3_reg_baseline/g<gamma>/seg1; ONE 48 h run since 2026-10-05)
# Read-out C waits only for C1.
# 2026-10-05 (Nick): the old C3, the T4 columns at the other sweep gammas on their own MAPs, is GONE.  T4 is
# computed at ONE MAP for every gamma (R6_spectra/table.sh), so it needs no sweep MAP and does not belong
# to this script.  The MAP of record is the sweep's own 1e-2 run (common/map.env, set), so wave D does not
# wait for this wave: the repeats give T1 / F1 / T2 and the spread across seeds.
set -e
G="${1:?usage: bash waveC.sh <adopted gamma>}"
HERE="$(cd "$(dirname "$0")" && pwd)"
bash "$HERE/R2_newton_fn/run.sh" "$G"
bash "$HERE/R3_reg_baseline/run.sh" "$G"
[ "${DRY:-0}" = 1 ] && { echo "(DRY) nothing submitted"; exit 0; }
echo "wave C submitted (6 R2 + R3).  Wave D is independent of it (PARTS=... bash waveD.sh).  Read-out C after the R2 reps: T1 / F1 / T2 and the spread."
