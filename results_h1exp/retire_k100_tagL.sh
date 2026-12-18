#!/bin/bash
# retire_k100_tagL.sh -- move aside the tag L runs that are redone on TAG M (2026-10-28; dev/BADROW-GUARD-2026-10-28.md): every run
# whose 100-probe fit carried the bad row (seed 20260805 at the gamma 1e-2 MAP), plus FR c so that the three FR runs share one
# binary.  <dir> -> <dir>_tagL (kept as the record of the failure).  The held job 3652229 (full_lg100 tight) must be CANCELLED
# first: its directory is retired here and the run is submitted fresh on tag M.
#   R6_spectra/g{1e0,1e-1,1e-2,1e-3}/gn_lg100_lanczos       T4's LGPSF100 column
#   R6_spectra/g1e-2/gn_lg100_lanczos_tight, gn_lg100_pcg_random, full_lg100_lanczos_tight
#   R4_area/albmap40, albmap40_qc1100                        R4c
#   R11_rowfit/fr_{a,b,c}_sweep_V4                           FR
# Idempotent; run on TACC (the originals) and on the laptop (the synced copies), from any directory:
#   bash $WORK/lgpsf-antarctica/results_h1exp/retire_k100_tagL.sh
# Pattern: retire_waves_tagG.sh.  A directory with an identical retired twin (a re-sync) is removed; differing twins warn.
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
retire () {   # retire <dir>  ->  <dir>_tagL
  local d="$HERE/$1" t="$HERE/$1_tagL"
  if [ -d "$d" ] && [ ! -e "$t" ]; then mv "$d" "$t"; echo "retired $1 -> $1_tagL"
  elif [ -d "$d" ] && [ -d "$t" ]; then
    if diff -rq "$d" "$t" >/dev/null 2>&1; then rm -rf "$d"; echo "already retired: $1_tagL (an identical re-synced copy of $1 removed)"
    else echo "WARNING: both $1 and $1_tagL exist and DIFFER -- left as they are, reconcile by hand:"; diff -rq "$d" "$t" | head -5; fi
  elif [ -d "$t" ]; then echo "already retired: $1_tagL"
  else echo "absent: $1"; fi
}
for g in 1e0 1e-1 1e-2 1e-3; do retire "R6_spectra/g$g/gn_lg100_lanczos"; done
for p in gn_lg100_lanczos_tight gn_lg100_pcg_random full_lg100_lanczos_tight; do retire "R6_spectra/g1e-2/$p"; done
for r in albmap40 albmap40_qc1100; do retire "R4_area/$r"; done
for r in fr_a fr_b fr_c; do retire "R11_rowfit/${r}_sweep_V4"; done
