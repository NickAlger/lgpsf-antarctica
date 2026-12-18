#!/bin/bash
# waveB.sh -- submit WAVE B in one go (dev/archive/WAVES-PLAN.md), AFTER read-out A: the gamma sweep (B1, ten
# jobs; A1 is the 1e-2 point) the albmap_40 memory check (B2) and the
# T5 meshes' coordinate dumps (B3, for interpolating the wave-C MAP; mesh-only).  Login node.
#   DRY=1 bash waveB.sh      look first (manifests + job scripts, no sbatch)
#   bash waveB.sh            submit
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
bash "$HERE/B1_sweep/run.sh"
bash "$HERE/B2_memcheck_albmap40/run.sh"
bash "$HERE/B3_coords/run.sh"
[ "${DRY:-0}" = 1 ] && { echo "(DRY) nothing submitted"; exit 0; }
echo "wave B submitted; squeue -u \$USER.  Laptop: for r in B1_sweep B2_memcheck_albmap40 B3_coords; do results_h1exp/common/sync.sh \$r; done"
