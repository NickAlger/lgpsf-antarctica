#!/bin/bash
# A4 -- the adaptive GLR sketch at production scale, before wave B (Nick, 2026-09-29).  FIRST RUN
# (tag E, 2026-09-30, jobs 3550950/1): BOTH jobs ran out of memory inside an extension (g1e-2 at
# 15415 -> 21971, g1e-4 at 8000 -> 16000): the border Q_all^T F Q_new was one replicated ell2 x k_new
# block per rank (2.3 / 2.0 GB, x 48 per node).  Tag F forms it in 128-column panels; this script is
# unchanged and is rerun on tag F (the A4 read-out then decides the ceiling).  Tag F, the
# paper flag block (flags.sh FLAGS_COMMON: the qcE ladder, the adaptive sketch, the blocked matvec,
# --glr-balance 0), 8 nodes, ONE preconditioner build at A1's final iterate (gamma 1e-2's MAP),
# then stop (--optim-maxiter 1 --cg-maxiter 1).  Two jobs on skx-dev (2 h cap):
#   g1e-2   gamma 1e-2: grows to TOLERANCE -- expect 4000 -> 8000 -> 16000 -> ~22-23k, stopping
#           with kept ~15k (A3: 15,229 at ell 40200; DEV1/DEV2: 14,977 at 22000; the ladder's own
#           probe count may differ from DEV's fixed 50)
#   g1e-4   the SAME state at gamma 1e-4 (F x 100) with --glr-ell-max 64000 (Nick, 2026-09-29: the
#           candidate new ceiling): the rank at 1e-4 is ~240k by the spectrum extrapolation, so the
#           build must end RANK-CAPPED at 64000 via 4000 -> 8000 -> 16000 -> 32000 -> 64000.  Tests
#           the memory peak of the last extension (old Q + new Q + 3 new blocks = 192000 slab
#           columns; model: ~158 GB/node mean at 8 nodes + the fit's residual + node spread; adopt if the head node stays < ~165 GB; mem_node0.txt), the first
#           eigensolve at 64000 (1D grid), and the per-step times (model: GLR ~3300 s).  If it
#           holds, flags.sh's --glr-ell-max goes 30000 -> 64000 (fallback 60000, ~10 GB/node lighter).
#           RESULT (tag F, 2026-10-01, jobs after the gate 3552663): g1e-2 TOLERANCE at 21971, kept 15029, GLR 462 s;
#           g1e-4 RANK-CAPPED at 64000 in 7 steps (4000 8000 16000 25139 39494 61992 64000), kept 63741, GLR 3004 s
#           (dense 2035: pdsyevd 297 s at 61992, 432 s at 64000), head node peak 133 GB -> 64000 adopted in flags.sh,
#           then WITHDRAWN 2026-10-02 (48000): this test reaches the ceiling by extension only; a run's later builds
#           are one-shot at the ceiling and ran out of memory at 64000 (B1).  A future ceiling test must add
#           --glr-ell0 <ceiling> (a one-shot build at the ceiling).
# Read-out: [PENCIL-GLRD-ADAPT] steps, final ell, kept, status; [PENCIL-GLRD-TIME] per step; the
# head node's memory (mem_node0.txt) and -memory_view; no ScaLAPACK errors; the [CONFIG] check (the
# paper GLR settings).  Wall at 8 nodes: fit ~20 min + GLR steps; 2 h is ample for g1e-2, and should
# be for g1e-4 (five steps up to 64000, GLR ~55 min by the model).  ELLMAX_1E4=30000 reverts the test.
#   DRY=1 bash run.sh;  bash run.sh;  GAMMAS="1e-4" bash run.sh for one
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"; source "$HERE/../common/env.sh"; source "$HERE/../common/flags.sh"
source "$HERE/../common/manifest.sh"; source "$HERE/../common/submit.sh"; source "$HERE/../common/oneshot.sh"
lga_require_flags glr-adapt glr-matvec-block "PENCIL-GLRD-ADAPT" "PENCIL-GLRD-TIME" "PENCIL-GLRD-BAL"
BETA="$LGA_RES/A1_smoke_lgpsf/g1e-2/beta/beta.petsc"; [ -f "$BETA" ] || { echo "no A1 MAP at $BETA" >&2; exit 1; }
INI=$(lga_ini antarctica_options_real_h1exp_albmap75.ini)
MV="$LGA_RES/common/ini/petsc.neumann_opt_local_tightface_cg_memview"
{ cat "$LGA_RES/common/ini/petsc.neumann_opt_local_tightface_cg"; printf "\n  -memory_view\n"; } > "$MV.tmp" && mv "$MV.tmp" "$MV"
REP="PENCIL-GLRD-ADAPT\]|PENCIL-GLRD\] iter|PENCIL\] iter|PENCIL-LADDER|PENCIL-FIT\] iter 0: fit wall|TIME\] iter 0 pencil build|process memory"
for G in ${GAMMAS:-1e-2 1e-4}; do
  D="$HERE/g$G"; mkdir -p "$D"
  MANIFEST_INPUTS=("$INI" "$MV" "$BETA")
  MANIFEST_NOTES=("A4: one production preconditioner build (tag E, paper flags) at A1's MAP, gamma $G, 8 nodes, skx-dev")
  EXTRA=""; [ "$G" = 1e-4 ] && EXTRA="--glr-ell-max ${ELLMAX_1E4:-64000}"   # the candidate ceiling
  PARTITION=skx-dev ONESHOT_PRE="export PETSC_OPTIONS=\"-log_view :$D/logview.txt\"; ( while :; do echo \"\$(date +%s) \$(free -m | awk '/^Mem:/{print \$3}')\"; sleep 10; done > $D/mem_node0.txt ) &" \
  oneshot_job "$D" "A4-g$G" 8 02:00:00 "$G" 1 "-o $INI --reg-alpha $G --PETSc:file $MV --load-beta $BETA $FLAGS_COMMON --pencil-prec 1 --sfn 0 --strategy-stage3-relg 1e-1 --optim-maxiter 1 --cg-maxiter 1 $EXTRA" "PENCIL-GLRD-ADAPT\] iter 0: final" "$REP"
done
