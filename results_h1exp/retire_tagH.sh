#!/bin/bash
# retire_tagH.sh -- move the tag H sweep directories (the seven albmap_40 attempts of 2026-10-11/12: five converged runs and
# the two small gammas that ran out of memory / were cancelled, first parked as *_n24) aside (-> *_tagH) so that the tag I
# sweep (dev/GLR-MEMORY-REDESIGN.md, 2026-10-12: the fixed sketch ladder, the shared prior factor; every gamma re-run) can create
# fresh ones under the same names: newton_job refuses a directory that already has a submitted job, and common/map.env names
# the MAP of record as B1_sweep/g1e-2.  Idempotent; run on the laptop (the synced copies) AND on TACC (the originals), from
# any directory:
#     bash $WORK/lgpsf-antarctica/results_h1exp/retire_tagH.sh
# The tag H results stay as the record (their MAPs are valid MAPs; their timings are superseded); every file a job writes
# (run.log, beta/, mem_node0.txt, slurm_*.out) lives inside its directory, so the move is the whole run.  Also retired: the
# tag H gate's verdict and outputs (-> *_tagH; the CHOLMOD log becomes the tag I gate's same-machine reference) and the two
# tag H smokes of R11_rowfit.  As retire_tagG.sh (2026-10-11).
# If a directory AND its *_tagH twin both exist (a laptop sync re-created the original after an earlier retire, 2026-10-12),
# the original is removed when the two are identical and left alone with a warning when they differ.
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
for g in g1e0 g3.16e-1 g1e-1 g3.16e-2 g1e-2; do retire "B1_sweep/$g" "B1_sweep/${g}_tagH"; done
for g in g3.16e-3 g1e-3; do                                   # the two 24-node attempts, parked as *_n24 on 2026-10-12 before the decision
  [ -d "$HERE/B1_sweep/${g}_n24" ] && retire "B1_sweep/${g}_n24" "B1_sweep/${g}_tagH"
  retire "B1_sweep/$g" "B1_sweep/${g}_tagH"
done
for d in R11_rowfit/albmap40map_H_sweep_V4 R11_rowfit/albmap40map_ladder_V4; do retire "$d" "${d}_tagH"; done
# the gate's verdict (gitignored), UNCONDITIONALLY: the tag H verdict carries the binary's sha256 line, so a tag I job would
# find a PASS for another binary and exit 3 -- safe, but a wasted queue slot (review 2026-10-12)
v="$HERE/G0_gate/verdict.txt"
if [ -f "$v" ] && [ ! -e "$HERE/G0_gate/verdict_tagH.txt" ]; then mv "$v" "$HERE/G0_gate/verdict_tagH.txt"; echo "retired G0_gate/verdict.txt -> verdict_tagH.txt ($(head -1 "$HERE/G0_gate/verdict_tagH.txt"))"
elif [ -f "$HERE/G0_gate/verdict_tagH.txt" ]; then echo "already retired: G0_gate/verdict_tagH.txt"
else echo "no tag H verdict to retire"; fi
# the tag H gate's own outputs (gate.slurm overwrites them; the tag H record keeps them as *_tagH)
for f in golden_n4.log cholmod_n4.log env_check.txt cholmod_config_check.txt golden_fp_compare.txt antarctica_options_a001_tight_2457_tacc.ini; do
  g="$HERE/G0_gate/$f"; t="$HERE/G0_gate/${f%.*}_tagH.${f##*.}"
  if [ -f "$g" ] && [ ! -e "$t" ]; then mv "$g" "$t"; echo "retired G0_gate/$f -> $(basename "$t")"; fi
done
echo "=== tag H record now:"; ls -d "$HERE"/B1_sweep/*_tagH "$HERE"/R11_rowfit/*_tagH 2>/dev/null | sed "s|$HERE/|  |"
ls "$HERE"/G0_gate/*_tagH* 2>/dev/null | sed "s|$HERE/|  |" | tr '\n' ' '; echo
echo "=== still present under a tag I name (should be none before the tag I sweep):"; ls -d "$HERE"/B1_sweep/g{1e0,3.16e-1,1e-1,3.16e-2,1e-2,3.16e-3,1e-3} "$HERE"/B1_sweep/*_n24 2>/dev/null | sed "s|$HERE/|  |" || true
