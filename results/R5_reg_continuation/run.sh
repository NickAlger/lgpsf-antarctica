#!/bin/bash
# R5 -- the regularization sweep by continuation, alpha = 100 -> 31.6 -> 10 -> 3.16 -> 1:
#   ALPHA=100 bash run.sh                   cold start (the same initial guess as R1)
#   ALPHA=31.6 bash run.sh                  warm start from alpha_100's final beta, and so on
# LGPSF-GN-FN throughout (R2's flags; --sfn 0 since 2026-09-20, when SFN left the paper --
# the alpha=100 rung run with SFN on 09-19 is kept as alpha_100_sfn and was rerun).  A warm-started rung is judged as if it had started
# cold (Nick, review A4): the job first evaluates the gradient at the STANDARD initial guess
# with this rung's alpha (a one-iteration run with a 1-iteration inner solve and no
# preconditioner: --optim-maxiter 0 skips the gradient entirely, --optim-maxiter 1 prints
# the initial "Gradient norm:" before its single cheap step), and passes that norm as
# --forcing-g0 to the warm run.  ymir uses the reference for the termination test,
# the forcing rule AND the rel_g switch (ant_optimize.c:670), so every rung converges to the
# same definition of convergence as a cold run and the warm start is only an accelerator.
# PAUSE between rungs (PLAN.md): assess convergence, the indefinite band, the GLR cache
# (kept vs ell; raise PENCIL_CACHE for small alpha if the sketch saturates), build cost,
# before submitting the next.  The ini's reg-alpha is rewritten per rung.
# CHAIN mode (Nick, 2026-09-18): submit several rungs at once, each waiting on the previous
# through a slurm dependency; the job body checks at run time that the previous rung
# finished and left its MAP.  Production (resubmitted 2026-09-20 with FN): CHAIN="100 31.6 10 3.16"
# bash run.sh, then PAUSE
# and inspect before ALPHA=1 bash run.sh.
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
if [ -n "${CHAIN:-}" ]; then
  # CHAIN_AFTER=<jobid>: start the chain behind an already-queued rung
  unset SBATCH_DEP; [ -n "${CHAIN_AFTER:-}" ] && export SBATCH_DEP="afterany:$CHAIN_AFTER"
  for a in $CHAIN; do CHAIN= ALPHA=$a CHAINED=1 bash "$HERE/run.sh" || exit 1; SBATCH_DEP="afterany:$(cat "$HERE/.last_job")"; export SBATCH_DEP; done; exit 0
fi
ALPHA="${ALPHA:?set ALPHA=100|31.6|10|3.16|1}"
case "$ALPHA" in 100) PREV="";; 31.6) PREV=100;; 10) PREV=31.6;; 3.16) PREV=10;; 1) PREV=3.16;; *) echo "ALPHA must be one of 100 31.6 10 3.16 1" >&2; exit 1;; esac
PENCIL_CACHE="${PENCIL_CACHE:-8000}"
HERE="$(cd "$(dirname "$0")" && pwd)"; source "$HERE/../common/env.sh"; source "$HERE/../common/flags.sh"
source "$HERE/../common/manifest.sh"; source "$HERE/../common/submit.sh"; source "$HERE/../common/newton_run.sh"
lga_require_flags "FALLBACK solve, rate not judged" pencil-build-gn strategy-stage3-relg
D="$HERE/alpha_$ALPHA"; mkdir -p "$D"
BASE=$(lga_ini antarctica_options_real_isaacprior_albmap75.ini)
NEWTON_INI="$D/antarctica_options_alpha_${ALPHA}_tacc.ini"
sed "s#^\(\s*reg-alpha\s*=\s*\).*#\1${ALPHA}#" "$BASE" > "$NEWTON_INI"
grep -q "reg-alpha\s*=\s*${ALPHA}$" "$NEWTON_INI" || { echo "reg-alpha rewrite failed" >&2; exit 1; }
EXTRA="--pencil-prec 1 --sfn 0 --strategy-stage3-relg 1e-1 --optim-rtol 1e-5 --pencil-cache $PENCIL_CACHE"
if [ -n "$PREV" ]; then
  PBETA="$HERE/alpha_$PREV/beta/beta.petsc"
  if [ -z "${CHAINED:-}" ]; then [ -f "$PBETA" ] || { echo "no MAP for alpha=$PREV at $PBETA" >&2; exit 1; }; fi
  EXTRA="$EXTRA --load-beta $PBETA"; MANIFEST_EXTRA_INPUTS=("$PBETA")
  # at run time (chained or not): the previous rung must have finished and left its MAP
  NEWTON_PRELUDE="[ -f $PBETA ] && grep -q 'Done optimizing' $HERE/alpha_$PREV/run.log || { echo 'previous rung alpha=$PREV did not finish: no MAP / no Done optimizing'; exit 1; }
"
  # the job body computes the cold g0 first and appends --forcing-g0 (newton_run.sh's
  # NEWTON_PRELUDE hook runs before the main ibrun and may extend EXTRA_RUNTIME)
  NEWTON_PRELUDE="$NEWTON_PRELUDE
ibrun -n 192 ./ant_map_solve -o $NEWTON_INI --PETSc:file $LGA/results/common/ini/petsc.neumann_opt_local_tightface_cg $FLAGS_PROBLEM --pencil-prec 0 --pencil-engine 0 --strategy 0 --optim-maxiter 1 --cg-maxiter 1 > $D/cold_g0.log 2>&1 || true
G0=\$(grep -m1 'Gradient norm:' $D/cold_g0.log | awk '{print \$NF}'); [ -n \"\$G0\" ] || { echo 'no cold gradient norm'; exit 1; }
echo \"cold-start gradient norm at alpha=$ALPHA: \$G0\"; EXTRA_RUNTIME=\"--forcing-g0 \$G0\""
fi
newton_job "$D" "R5-a$ALPHA" 24:00:00 "$EXTRA"
echo "$LGA_LAST_JOB" > "$HERE/.last_job"
