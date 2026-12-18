#!/bin/bash
# retire_cap60.sh -- move a sweep run that ended at the 60-iteration Newton cap (or is to be rerun for
# another reason) aside, g<gamma> -> g<gamma>_cap60, so that run.sh can create a fresh g<gamma>
# (newton_job refuses a directory that already has a submitted job).  The retired run stays as the record.
# Idempotent; run on TACC (the originals) AND on the laptop (the synced copies):
#   GAMMAS="1e-3 3.16e-4" bash results_h1exp/B1_sweep/retire_cap60.sh
# Refuses a gamma whose first job (B1-g<gamma>) is still queued or running: scancel it first, or wait.
GAMMAS="${GAMMAS:?set GAMMAS, e.g. GAMMAS=\"1e-3 3.16e-4\"}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
for G in $GAMMAS; do
  d="g$G"
  if command -v squeue >/dev/null 2>&1 && squeue -u "$USER" -h -o "%j" 2>/dev/null | grep -qxF "B1-g$G"; then
    echo "NOT retired: job B1-g$G is still in the queue (scancel it first, or wait for it to end)"; continue
  fi
  if [ -d "$HERE/$d" ] && [ ! -e "$HERE/${d}_cap60" ]; then mv "$HERE/$d" "$HERE/${d}_cap60"; echo "retired $d -> ${d}_cap60"
  elif [ -d "$HERE/${d}_cap60" ] && [ -d "$HERE/$d" ]; then echo "already retired: ${d}_cap60 (and a new $d exists)"
  elif [ -d "$HERE/${d}_cap60" ]; then echo "already retired: ${d}_cap60"
  else echo "absent: $d"; fi
done
