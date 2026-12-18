#!/bin/bash
# A3 -- wave A2 (read-out A, 2026-09-28): the GLR rank question.  A1's builds all SATURATED the
# 8200-column sketch (kept 8161-8200 of 8200, the first with nothing below the cut), so the true
# rank of F above the cut is unknown.  One build at A1's final iterate with a sketch of CACHE
# (default 20000; ell = CACHE + 200), everything else production (4 nodes / 192 ranks, 30 probes
# as A1's later builds, the paper's pencil flags, the 1D eigensolve grid), then ymir --spectral
# timing.  skx-dev (short queue; 2 h cap).  Reports:
#   rank          [PENCIL-GLRD] kept / ell, next; the full kept spectrum in lam.txt
#                 (--glrd-lam-dump): the decay of lambda_i gives where it crosses the cut if 20k
#                 saturates too (use the middle of the curve: with q = 1 the last Ritz values of
#                 a randomized sketch are biased low)
#   time          the build phases (t=probes/fit/..., t_engine = F + dense), the applies
#   memory        -memory_view (options file generated here) and the head node's used memory
#                 every 10 s (mem_node0.txt); A1 used 85-87 GB between builds, 99.7 GB at most
#   bash run.sh                                   20k, 4 nodes, 1D grid: production timing / memory
#   CACHE=40000 NODES=16 GRID2D=1 bash run.sh     rank headroom: the actual numerical rank at the cut
#                                                 if 20k saturates (16 = skx-dev's node limit)
#   DRY=1 ... to look first                       (login node)
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"; source "$HERE/../common/env.sh"; source "$HERE/../common/flags.sh"
source "$HERE/../common/manifest.sh"; source "$HERE/../common/submit.sh"; source "$HERE/../common/oneshot.sh"
lga_require_flags glrd-lam-dump "SPEC-TIMING" spectral-applies pencil-build-gn
G=1e-2; CACHE="${CACHE:-20000}"; K="${K:-30}"; NODES="${NODES:-4}"; GRID2D="${GRID2D:-0}"
BETA="$LGA_RES/A1_smoke_lgpsf/g1e-2/beta/beta.petsc"; [ -f "$BETA" ] || { echo "no A1 MAP at $BETA" >&2; exit 1; }
INI=$(lga_ini antarctica_options_real_h1exp_albmap75.ini)
MV="$LGA_RES/common/ini/petsc.neumann_opt_local_tightface_cg_memview"
{ cat "$LGA_RES/common/ini/petsc.neumann_opt_local_tightface_cg"; printf "\n  -memory_view\n"; } > "$MV.tmp" && mv "$MV.tmp" "$MV"
D="$HERE/cache${CACHE}_n$(printf %02d $NODES)"; mkdir -p "$D"
MANIFEST_INPUTS=("$INI" "$MV" "$BETA")
MANIFEST_NOTES=("wave A2: GLR rank at A1's final iterate, sketch $CACHE (+200), $K probes, gamma $G, $NODES nodes, grid2d $GRID2D, skx-dev")
PARTITION=skx-dev ONESHOT_PRE="( while :; do echo \"\$(date +%s) \$(free -m | awk '/^Mem:/{print \$3}')\"; sleep 10; done > $D/mem_node0.txt ) &" \
oneshot_job "$D" "A3-glr$CACHE" "$NODES" 02:00:00 "$G" 1 "-o $INI --reg-alpha $G --PETSc:file $MV $FLAGS_PROBLEM --load-beta $BETA --optim-maxiter 1 --cg-maxiter 300 --strategy 0 --sfn 0 --full-hessian 0 --pencil-prec 1 --pencil-k $K --pencil-build-gn 1 $FLAGS_PENCIL --pencil-cache $CACHE --glrd-grid2d $GRID2D --glrd-lam-dump $D/lam.txt --spectral timing --spectral-dir $D --spectral-seed 20260921 --spectral-applies 20 --spectral-hessian-applies 3" "SPEC-TIMING\] done" "TIME\] iter 0|PENCIL\] iter|PENCIL-GLRD\] iter|PENCIL-FIT\] iter 0|SPEC-TIMING|process memory"
