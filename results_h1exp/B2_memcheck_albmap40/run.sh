#!/bin/bash
# TAG G (2026-10-03): rerun under tag G after `bash ../retire_tagF.sh` (the tag F result is g1e-2_tagF; the fit
# changed: a-priori ellipsoids and ladder, dev/H1EXP-HANDOFF.md section 0).  Optional but recommended: the memory
# number is a wave D input.
# B2 -- wave B, the albmap_40 memory check before R9 (H1EXP-PLAN 6.2; dev/archive/WAVES-PLAN.md wave B):
# setup only -- the forward/adjoint state and ONE pencil build at exactly N = 50 probes (ladder
# off, --strategy 0) at the albmap_40 mesh (294,277 elements, 1.19 M basal parameters),
# 12 nodes / 576 ranks (T5's rank count), gamma 1e-2, cold start, one Newton iteration with a
# one-iteration inner solve.  Memory: PETSc -memory_view (an options file generated here) and the
# head node's used memory every 30 s (mem_node0.txt).  Question answered: does option (i) (the
# production per-rank load, the GLR sketch at 8200) fit at albmap_40?  Else option (ii).
#   bash run.sh / DRY=1 bash run.sh      -> g1e-2/
set -e
G="${1:-1e-2}"
HERE="$(cd "$(dirname "$0")" && pwd)"; source "$HERE/../common/env.sh"; source "$HERE/../common/flags.sh"
source "$HERE/../common/manifest.sh"; source "$HERE/../common/submit.sh"; source "$HERE/../common/newton_run.sh"
lga_require_flags '\[CONFIG\] beta-type' delta_eff connfile pencil-k
NEWTON_POPTS="$LGA_RES/common/ini/petsc.neumann_opt_local_tightface_cg_logview_memview"
{ cat "$LGA_RES/common/ini/petsc.neumann_opt_local_tightface_cg_logview"; printf "\n  -memory_view\n"; } > "$NEWTON_POPTS.$$" && mv -f "$NEWTON_POPTS.$$" "$NEWTON_POPTS"
MANIFEST_NOTES=("wave B memory check (B2), albmap_40, one N = 50 pencil build at the initial guess, gamma $G, 12 nodes / 576 ranks")
NEWTON_NODES=12 NEWTON_RANKS=576 NEWTON_MEMLOG=1 \
  NEWTON_GATE="$LGA_RES/G0_gate/verdict.txt" \
  newton_job "$HERE/g$G" "B2-mem40" "${WALL:-03:00:00}" "$G" "--connfile $ANT/meshes/ymir_albmap_40_noshelves.p8c --pencil-prec 1 --pencil-k 50 --strategy 0 --sfn 0 --optim-maxiter 1 --cg-maxiter 1"
