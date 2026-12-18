#!/bin/bash
# retire_tagG.sh -- move the tag G Newton-run directories of the albmap_75 campaign aside (-> *_tagG) so that the tag H
# campaign on albmap_40 (dev/CAMPAIGN-PLAN-2026-10-10.md; 2026-10-11) can create fresh ones under the same names: newton_job
# refuses a directory that already has a submitted job, and common/map.env names the MAP of record as B1_sweep/g1e-2.
# Idempotent; run on the laptop (the synced copies) AND on TACC (the originals), from any directory:
#     bash $WORK/lgpsf-antarctica/results_h1exp/retire_tagG.sh
# The tag G results stay as the record (the albmap_75 L-curve, the REG baseline and the repeats of 2026-10-04..07).  Wave B
# and C directories of other runs (R4, R6, R8, I3, I7 on albmap_75) are not touched here; their tag H counterparts are
# created when those waves are prepared.  As retire_tagF.sh (2026-10-03).
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
for d in B1_sweep/g1e0 B1_sweep/g3.16e-1 B1_sweep/g1e-1 B1_sweep/g3.16e-2 B1_sweep/g1e-2 \
         B1_sweep/g3.16e-3 B1_sweep/g1e-3 B1_sweep/g3.16e-4 B1_sweep/g1e-4 \
         R3_reg_baseline/g1e-2 R2_newton_fn/g1e-2; do
  if [ -d "$HERE/$d" ] && [ ! -e "$HERE/${d}_tagG" ]; then mv "$HERE/$d" "$HERE/${d}_tagG"; echo "retired $d -> ${d}_tagG"
  elif [ -d "$HERE/${d}_tagG" ]; then echo "already retired: ${d}_tagG"
  else echo "absent: $d"; fi
done
# the gate's verdict (gitignored): the tag G PASS must not be read by a tag H job before the tag H gate has run (gate.slurm
# rewrites it as RUNNING at its start; a Newton job reads the first word at ITS start)
v="$HERE/G0_gate/verdict.txt"
if [ -f "$v" ] && ! grep -q "binary sha256" "$v"; then mv "$v" "$HERE/G0_gate/verdict_tagG.txt"; echo "retired G0_gate/verdict.txt -> verdict_tagG.txt ($(head -1 "$HERE/G0_gate/verdict_tagG.txt"))"
elif [ -f "$HERE/G0_gate/verdict_tagG.txt" ]; then echo "already retired: G0_gate/verdict_tagG.txt"
else echo "no tag G verdict to retire"; fi
# the tag G gate's own outputs (gate.slurm overwrites them; the tag G record keeps them as *_tagG)
for f in golden_n4.log cholmod_n4.log env_check.txt cholmod_config_check.txt golden_fp_compare.txt; do
  g="$HERE/G0_gate/$f"; t="$HERE/G0_gate/${f%.*}_tagG.${f##*.}"
  if [ -f "$g" ] && [ ! -e "$t" ]; then mv "$g" "$t"; echo "retired G0_gate/$f -> $(basename "$t")"; fi
done
