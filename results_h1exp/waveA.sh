#!/bin/bash
# waveA.sh -- submit WAVE A in one go (dev/archive/WAVES-PLAN.md): the G0 gate (skx-dev) and the two smoke
# jobs A1 (LGPSF) / A2 (REG) at gamma 1e-2, which read the gate's verdict when they start.
# Run on the LOGIN node from anywhere, after environment/41 + 42 passed:
#   DRY=1 bash waveA.sh         look first: A1 / A2 manifests + job scripts, no sbatch
#   bash waveA.sh               submit all three
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
if [ "${DRY:-0}" = 1 ]; then echo "(DRY) would run: cd $HERE/G0_gate && sbatch gate.slurm"
else rm -f "$HERE/G0_gate/verdict.txt"; (cd "$HERE/G0_gate" && sbatch gate.slurm); fi
bash "$HERE/A1_smoke_lgpsf/run.sh" 1e-2
bash "$HERE/A2_smoke_reg/run.sh" 1e-2
[ "${DRY:-0}" = 1 ] && { echo "(DRY) nothing submitted"; exit 0; }
echo "wave A submitted; squeue -u \$USER.  Afterwards, on the laptop: for r in G0_gate A1_smoke_lgpsf A2_smoke_reg; do results_h1exp/common/sync.sh \$r; done"
