#!/bin/bash
# retire_tagI.sh -- move the tag I runs that the tag J rerun replaces aside (-> *_tagI), so that `GAMMAS="1e-2 1e-3" bash
# B1_sweep/run.sh` can create fresh directories under the same names (newton_job refuses a directory with a submitted job;
# common/map.env names the MAP of record as B1_sweep/g1e-2).  Tag J (2026-10-12, evening) is tag I plus the failed-trial
# fix (dev/GLR-MEMORY-REDESIGN.md section 9): the two crashed runs -- g1e-2 (iteration 23) and g1e-3 (iteration 16), both
# aborted by tag I's guard on a line-search trial with friction 1e30-1e34 -- are the record of the failure and stay as
# *_tagI.  THE FOUR COMPLETED TAG I RUNS (g1e0, g3.16e-1, g1e-1, g3.16e-2) ARE NOT TOUCHED: tag J changes only code they
# never executed (no stalled or non-finite trial in their logs), so they stand as the paper's runs.  g3.16e-3 runs on while
# this is written: RETIRE_316=1 retires it too (if it crashed and is rerun); without it, it is left alone.
# Also retired: the tag I gate's verdict and outputs (-> *_tagI; the CHOLMOD log becomes the tag J gate's same-machine
# reference).  Idempotent; run on the laptop (the synced copies) AND on TACC (the originals), from any directory:
#     bash $WORK/lgpsf-antarctica/results_h1exp/retire_tagI.sh            # add RETIRE_316=1 to retire g3.16e-3 as well
# Pattern: retire_tagH.sh (2026-10-12).  A directory with an identical *_tagI twin (a re-sync) is removed; differing twins warn.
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
for g in g1e-2 g1e-3; do retire "B1_sweep/$g" "B1_sweep/${g}_tagI"; done
[ -n "${RETIRE_316:-}" ] && retire "B1_sweep/g3.16e-3" "B1_sweep/g3.16e-3_tagI"
v="$HERE/G0_gate/verdict.txt"
if [ -f "$v" ] && [ ! -e "$HERE/G0_gate/verdict_tagI.txt" ]; then mv "$v" "$HERE/G0_gate/verdict_tagI.txt"; echo "retired G0_gate/verdict.txt -> verdict_tagI.txt ($(head -1 "$HERE/G0_gate/verdict_tagI.txt"))"
elif [ -f "$HERE/G0_gate/verdict_tagI.txt" ]; then echo "already retired: G0_gate/verdict_tagI.txt"
else echo "no tag I verdict to retire"; fi
for f in golden_n4.log cholmod_n4.log env_check.txt cholmod_config_check.txt golden_fp_compare.txt antarctica_options_a001_tight_2457_tacc.ini; do
  g="$HERE/G0_gate/$f"; t="$HERE/G0_gate/${f%.*}_tagI.${f##*.}"
  if [ -f "$g" ] && [ ! -e "$t" ]; then mv "$g" "$t"; echo "retired G0_gate/$f -> $(basename "$t")"; fi
done
echo "=== tag I record now:"; ls -d "$HERE"/B1_sweep/*_tagI 2>/dev/null | sed "s|$HERE/|  |"
ls "$HERE"/G0_gate/*_tagI* 2>/dev/null | sed "s|$HERE/|  |" | tr '\n' ' '; echo
echo "=== the tag I runs that stand (completed; untouched):"; ls -d "$HERE"/B1_sweep/g{1e0,3.16e-1,1e-1,3.16e-2} 2>/dev/null | sed "s|$HERE/|  |"
echo "=== must be absent before the tag J rerun:"; ls -d "$HERE"/B1_sweep/g1e-2 "$HERE"/B1_sweep/g1e-3 2>/dev/null | sed "s|$HERE/|  |" || true
