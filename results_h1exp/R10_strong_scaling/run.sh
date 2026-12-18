#!/bin/bash
# ON HOLD (Nick, 2026-10-05): DO NOT SUBMIT AS IT IS.  With the tag G sketch (~22,000 columns at gamma
# 1e-2) one build needs about 0.81 GB per rank + 420 GB: ~460 GB on 1 node and ~250 GB per node on 2
# (192 GB nodes), ~145 on 4.  To be redesigned (start at 4 or 8 nodes, or cap the sketch for the test).
# waveD.sh submits this only with PARTS=scaling.
# R10 -- wave D: strong scaling of the preconditioner (F2) at the wave-D MAP, as the old R10
# (results/R10_strong_scaling): per job the build at EXACTLY K probes (ladder off, hashed probes:
# the same probes at every rank count), production sketch (flags.sh FLAGS_GLR: adaptive, blocked matvec, 1D eigensolve grid), then ymir
# --spectral timing: APPLIES inverse and forward applies, HAPPLIES reference Hessian applies;
# -memory_view.  48 ranks per node, threads 1.
#   bash run.sh                          N = 1..64, two passes, + the four K builds at 4 nodes
#   NODES=8 PASS=1 bash run.sh           one job;   NODES=4 K=25 TAG=k025_n04 bash run.sh
# N = 1 is a memory risk; if it dies the series starts at N = 2 and the paper says so.
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"; source "$HERE/../common/env.sh"; source "$HERE/../common/flags.sh"
source "$HERE/../common/manifest.sh"; source "$HERE/../common/submit.sh"; source "$HERE/../common/oneshot.sh"; source "$HERE/../common/map.env"
INI=$(lga_ini antarctica_options_real_h1exp_albmap75.ini); POPTS="$LGA_RES/common/ini/petsc.neumann_opt_local_tightface_cg"
lga_require_flags "SPEC-TIMING" spectral-applies pencil-build-gn glr-matvec-block "PENCIL-GLRD-TIME"; lga_map
G="$LGA_ADOPTED_GAMMA"; APPLIES="${APPLIES:-100}"; HAPPLIES="${HAPPLIES:-10}"; SEED="${SEED:-20260921}"
MV="$LGA_RES/common/ini/petsc.neumann_opt_local_tightface_cg_memview"
{ cat "$POPTS"; printf "\n  -memory_view\n"; } > "$MV.$$" && mv -f "$MV.$$" "$MV"
one () {   # one <nodes> <tag> <K>
  local n=$1 tag=$2 k=$3 wall=02:00:00; [ "$n" = 1 ] && wall=04:00:00
  MANIFEST_INPUTS=("$INI" "$MV" "$MAP_BETA"); MANIFEST_NOTES=("wave D, R10 $n nodes, tag $tag, K $k, gamma $G")
  oneshot_job "$HERE/$tag" "R10-$tag" $n $wall "$G" 1 "-o $INI --reg-alpha $G --PETSc:file $MV $FLAGS_PROBLEM --load-beta $MAP_BETA --optim-maxiter 1 --cg-maxiter 300 --strategy 0 --sfn 0 --full-hessian 0 --pencil-prec 1 --pencil-k $k --pencil-build-gn 1 $FLAGS_PENCIL --spectral timing --spectral-dir $HERE/$tag --spectral-seed $SEED --spectral-applies $APPLIES --spectral-hessian-applies $HAPPLIES" "SPEC-TIMING\] done" "TIME\] iter 0|PENCIL\] iter|PENCIL-GLRD\] iter|SPEC-TIMING|process memory"
}
if [ -n "${NODES:-}" ]; then one "$NODES" "${TAG:-n$(printf %02d $NODES)_pass${PASS:-1}}" "${K:-50}"; exit 0; fi
for P in 1 2; do for n in 2 4 8 16 32 64 1; do one $n "n$(printf %02d $n)_pass$P" 50; done; done
for k in 10 25 50 100; do one 4 "k$(printf %03d $k)_n04" $k; done
