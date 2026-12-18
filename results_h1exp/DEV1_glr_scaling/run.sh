#!/bin/bash
# DEV1 -- development cycle, NOT a paper run (R10 is separate, on hold with its wave): strong
# scaling of the GLR build alone, with the build-time breakdown ([PENCIL-GLRD-TIME]).
#   state   A1's MAP (gamma 1e-2, albmap_75)
#   B       ONE fitted B: 50 probes, ladder off, fitted once by the fit job on 8 nodes and saved
#           (--pencil-save-B); every timing job loads it (--pencil-load-B: no probes, no fit), so
#           every rank count factors the same matrix (the parameter numbering is partition-
#           independent; the [PENCIL-B] fingerprints show it)
#   sketch  one-shot, ell = 22000 (--pencil-cache 21800, --glr-adapt 0), q = 1, 1D eigensolve grid
#   flags   the paper's pencil flags otherwise (flags.sh)
#   bash run.sh                  the fit job, then the timing jobs N = 8 16 32 64, two passes each,
#                                queued behind the fit job (afterany: a timing job exits at once
#                                if B.petsc is missing)
#   STEP=fit bash run.sh         the fit job only
#   STEP=time bash run.sh        the timing jobs only (fit/B.petsc already there)
#   NODES="8 16" PASSES="1" ...  subsets;  DRY=1 to look first (login node)
#   FITJOB=<id> STEP=time ...    timing jobs queued behind an already-submitted fit job
# Partition: skx-dev up to 16 nodes (its node limit), skx above; 2 h each.  skx-dev takes at most
# 4 queued jobs per user (QOSMaxSubmitJobPerUserLimit, 2026-09-28): submit the rest as slots free.
# Per timing job: run.log ([PENCIL-GLRD-TIME] per region, [PENCIL-B] loaded fingerprint = the
# saved one), logview.txt (-log_view: the LghGlr* events with message counts), -memory_view,
# mem_node0.txt (head node's used memory every 10 s).
# The binary: tag D worktrees (instrumentation + save/load); LGA_YMIR_REPO / LGA_LGH_REPO override.
set -e
export LGA_YMIR_REPO="${LGA_YMIR_REPO:-$WORK/ymir-uqice-D}" LGA_LGH_REPO="${LGA_LGH_REPO:-$WORK/lgpsf-hessian-D}"
HERE="$(cd "$(dirname "$0")" && pwd)"; source "$HERE/../common/env.sh"; source "$HERE/../common/flags.sh"
source "$HERE/../common/manifest.sh"; source "$HERE/../common/submit.sh"; source "$HERE/../common/oneshot.sh"
lga_require_flags pencil-save-B pencil-load-B glr-adapt "PENCIL-GLRD-TIME"
G=1e-2; K=50; CACHE=21800; STEP="${STEP:-all}"; NODES="${NODES:-8 16 32 64}"; PASSES="${PASSES:-1 2}"
BETA="$LGA_RES/A1_smoke_lgpsf/g1e-2/beta/beta.petsc"; [ -f "$BETA" ] || { echo "no A1 MAP at $BETA" >&2; exit 1; }
B="$HERE/fit/B.petsc"
INI=$(lga_ini antarctica_options_real_h1exp_albmap75.ini)
MV="$LGA_RES/common/ini/petsc.neumann_opt_local_tightface_cg_memview"
{ cat "$LGA_RES/common/ini/petsc.neumann_opt_local_tightface_cg"; printf "\n  -memory_view\n"; } > "$MV.tmp" && mv "$MV.tmp" "$MV"
COMMON="-o $INI --reg-alpha $G --PETSc:file $MV $FLAGS_PROBLEM --load-beta $BETA --optim-maxiter 1 --cg-maxiter 1 --strategy 0 --sfn 0 --full-hessian 0 --pencil-prec 1 --pencil-k $K --pencil-build-gn 1 $FLAGS_PENCIL --glr-adapt 0 --glrd-grid2d 0"
REP="PENCIL-B\]|PENCIL\] iter|PENCIL-FIT\] iter 0: fit wall|PENCIL-GLRD\] iter|PENCIL-GLRD-TIME\] iter 0 step 1 ell|TIME\] iter 0 pencil build|process memory"
part () { [ "$1" -le 16 ] && echo skx-dev || echo skx; }
pre () {   # pre <dir> <need B 0|1>: memory monitor, -log_view to the run dir, B present
  local s="export LGA_GLR_CHECK=0; export PETSC_OPTIONS=\"-log_view :$1/logview.txt\"; ( while :; do echo \"\$(date +%s) \$(free -m | awk '/^Mem:/{print \$3}')\"; sleep 10; done > $1/mem_node0.txt ) &"
  [ "$2" = 1 ] && s="[ -f $B ] || { echo \"no B at $B: the fit job failed\"; exit 1; }; $s"
  echo "$s"
}
FITJOB="${FITJOB:-}"
if [ "$STEP" = all ] || [ "$STEP" = fit ]; then
  D="$HERE/fit"; mkdir -p "$D"
  MANIFEST_INPUTS=("$INI" "$MV" "$BETA")
  MANIFEST_NOTES=("DEV1 (development, not a paper run): fit B once ($K probes, ladder off) at A1's MAP, gamma $G, 8 nodes; saved to $B; its own GLR build is small (ell 2000)")
  PARTITION=skx-dev ONESHOT_PRE="$(pre "$D" 0)" \
  oneshot_job "$D" "DEV1-fit" 8 02:00:00 "$G" 1 "$COMMON --pencil-cache 1800 --pencil-save-B $B" "PENCIL-B\] saved" "$REP"
  FITJOB="$LGA_LAST_JOB"
fi
if [ "$STEP" = all ] || [ "$STEP" = time ]; then
  for p in $PASSES; do for n in $NODES; do
    D="$HERE/n$(printf %02d $n)_p$p"; mkdir -p "$D"
    MANIFEST_INPUTS=("$INI" "$MV" "$BETA" "$B")
    MANIFEST_NOTES=("DEV1 (development, not a paper run): GLR build timing, B loaded from $B, ell $((CACHE + 200)) one-shot, gamma $G, $n nodes, pass $p")
    PARTITION=$(part $n) SBATCH_DEP="${FITJOB:+afterany:$FITJOB}" ONESHOT_PRE="$(pre "$D" 1)" \
    oneshot_job "$D" "DEV1-n$n-p$p" "$n" 02:00:00 "$G" 1 "$COMMON --pencil-cache $CACHE --pencil-load-B $B" "PENCIL-GLRD-TIME\] iter 0 step 1 row zs_local" "$REP"
  done; done
fi
