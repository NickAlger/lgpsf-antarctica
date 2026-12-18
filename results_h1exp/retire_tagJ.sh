#!/bin/bash
# retire_tagJ.sh -- move the sweep of record before tag K aside (-> *_tagJ), so that `bash B1_sweep/run.sh` can create fresh
# directories under the same names for the tag K sweep (newton_job refuses a directory with a submitted job; common/map.env
# names the MAP of record as B1_sweep/g1e-2).  Tag K (2026-10-20) is a NEW CONFIGURATION: delta 2e-7 (D5a; was 1e-8), ELPA
# as the GLR's eigensolver, the own outer CG with the M^-1 stop, the economic rebuild rule and the line-search fixes -- every
# run is redone (Nick, 2026-10-19).  ALL SEVEN sweep runs are retired: the four completed on tag I (g1e0, g3.16e-1, g1e-1,
# g3.16e-2), g1e-2 and g1e-3 on tag J, g3.16e-3 on tag I (the "mixed tag I / tag J" sweep of record); their suffix is _tagJ.
# Also retired: the tag J gate's verdict and outputs (-> *_tagJ).  Idempotent; run on the laptop (the synced copies) AND on
# TACC (the originals), from any directory:
#     bash $WORK/lgpsf-antarctica/results_h1exp/retire_tagJ.sh
# Pattern: retire_tagI.sh.  A directory with an identical *_tagJ twin (a re-sync) is removed; differing twins warn.
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
retire () {   # retire <dir> <target>
  local d="$HERE/$1" t="$HERE/$2"
  if [ -d "$d" ] && [ ! -e "$t" ]; then mv "$d" "$t"; echo "retired $1 -> $2"
  elif [ -d "$d" ] && [ -d "$t" ]; then
    if diff -rq "$d" "$t" >/dev/null 2>&1; then rm -rf "$d"; echo "already retired: $2 (an identical re-synced copy of $1 removed)"
    else echo "WARNING: both $1 and $2 exist and DIFFER -- left as they are, reconcile by hand:"; diff -rq "$d" "$t" | head -5; fi
  elif [ -d "$t" ]; then echo "already retired: $2"
  else echo "absent: $1"; fi
}
for g in g1e0 g3.16e-1 g1e-1 g3.16e-2 g1e-2 g3.16e-3 g1e-3; do retire "B1_sweep/$g" "B1_sweep/${g}_tagJ"; done
v="$HERE/G0_gate/verdict.txt"
if [ -f "$v" ] && [ ! -e "$HERE/G0_gate/verdict_tagJ.txt" ]; then mv "$v" "$HERE/G0_gate/verdict_tagJ.txt"; echo "retired G0_gate/verdict.txt -> verdict_tagJ.txt ($(head -1 "$HERE/G0_gate/verdict_tagJ.txt"))"
elif [ -f "$HERE/G0_gate/verdict_tagJ.txt" ]; then echo "already retired: G0_gate/verdict_tagJ.txt"
else echo "no tag J verdict to retire"; fi
for f in golden_n4.log cholmod_n4.log env_check.txt cholmod_config_check.txt golden_fp_compare.txt antarctica_options_a001_tight_2457_tacc.ini; do
  g="$HERE/G0_gate/$f"; t="$HERE/G0_gate/${f%.*}_tagJ.${f##*.}"
  if [ -f "$g" ] && [ ! -e "$t" ]; then mv "$g" "$t"; echo "retired G0_gate/$f -> $(basename "$t")"; fi
done
echo "=== the sweep of record before tag K:"; ls -d "$HERE"/B1_sweep/*_tagJ 2>/dev/null | sed "s|$HERE/|  |"
echo "=== must be absent before the tag K sweep:"; ls -d "$HERE"/B1_sweep/g{1e0,3.16e-1,1e-1,3.16e-2,1e-2,3.16e-3,1e-3} 2>/dev/null | sed "s|$HERE/|  |" || true
