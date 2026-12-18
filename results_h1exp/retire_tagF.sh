#!/bin/bash
# retire_tagF.sh -- move the tag F job directories of wave B aside (-> *_tagF) so that the tag G
# resubmission (2026-10-03) can create fresh ones; newton_job / oneshot_job refuse a directory that
# already has a submitted job.  Idempotent; run on the laptop (the synced copies) AND on TACC (the
# originals) from any directory:   bash $WORK/lgpsf-antarctica/results_h1exp/retire_tagF.sh
# The tag F results stay as the record (they carry the a-priori flow stretch, the angular cap and
# the old calibration); the *_ell64k directories (the 64000-ceiling attempts) stay as they are.
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
for d in B1_sweep/g1e0 B1_sweep/g3.16e-1 B1_sweep/g1e-1 B1_sweep/g3.16e-2 B1_sweep/g1e-2 \
         B1_sweep/g3.16e-3 B1_sweep/g1e-3 B1_sweep/g3.16e-4 B1_sweep/g1e-4 \
         B2_memcheck_albmap40/g1e-2 B3_coords/albmap150 B3_coords/albmap50 B3_coords/albmap40; do
  if [ -d "$HERE/$d" ] && [ ! -e "$HERE/${d}_tagF" ]; then mv "$HERE/$d" "$HERE/${d}_tagF"; echo "retired $d -> ${d}_tagF"
  elif [ -d "$HERE/${d}_tagF" ]; then echo "already retired: ${d}_tagF"
  else echo "absent: $d"; fi
done
