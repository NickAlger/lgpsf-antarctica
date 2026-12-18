#!/bin/bash
# R6 / R7 / R8 -- the spectral study (F7, T4) on the I4 drivers (ymir --spectral, tag B).
# One job = one (Hessian, preconditioner, alpha, mode).  Run on the LOGIN node:
#   PAIR=gn_reg   MODE=lanczos K=8000 NODES=8 SEGMENTS=3 bash run.sh    R7: REG on GN, chained
#   PAIR=full_reg MODE=lanczos K=8000 NODES=8 SEGMENTS=3 bash run.sh    R7: REG on the full H
#   PAIR=gn_lg50  MODE=lanczos K=500 bash run.sh                        R6a (8 pairs, alpha 10)
#   PAIR=gn_lg50  MODE=lanczos K=200 ALPHA=1 bash run.sh                R6b (40 pairs, R5's MAPs)
#   PAIR=gn_lg50  MODE=pcg K=300 bash run.sh                            R8 (10 pairs, random b)
#   PAIR=gn_lg50  MODE=pcg K=300 RHS=gradient BETA=<it17> bash run.sh   R8's physical curve
#   PAIR=gn_reg   MODE=slq K=80 PROBES=20 bash run.sh                   R7's SLQ count check
#   PAIR=<gn|full>_<reg|lg10|lg25|lg50|lg100>   H = GN or full (--full-hessian); Htilde = the
#          regularization or the pencil at exactly N probes (--pencil-k N --strategy 0, ladder
#          off), ALWAYS built from the GN Hessian (--pencil-build-gn 1, production sketch 8000)
#   ALPHA  10 (default: the MAP is R2 rep6's) or one of R5's rungs (its MAP); the ini's
#          reg-alpha is rewritten as in R5
#   K      Lanczos steps (lanczos, slq) or PCG iterations (pcg); CKPT 100; SEED 20260921
#   SEGMENTS=n  submit n chained 48 h jobs, segments 2..n restart from the directory's last
#          checkpoint (--spectral-restart) and continue to K
#   RESTART=1   resume a single job from the directory's checkpoint
# The pair's directory: a<ALPHA>/<PAIR>_<MODE>_K<K>[_<RHS>]/ with run.log, T.txt, state.txt,
# the basis chunks (*.petsc, not committed), slq.txt.  Post-processing: tools/spectra.py.
set -e
PAIR="${PAIR:?set PAIR=<gn|full>_<reg|lg10|lg25|lg50|lg100>}"; MODE="${MODE:-lanczos}"
# tag B binary: a second checkout/build ($WORK/ymir-uqice-B, git worktree at paper-det-B) so the
# queued tag A jobs keep their binary; override with LGA_YMIR_REPO=... (env.sh)
export LGA_YMIR_REPO="${LGA_YMIR_REPO:-$WORK/ymir-uqice-B}"
export LGA_LGH_REPO="${LGA_LGH_REPO:-$WORK/lgpsf-hessian-B}"
K="${K:-200}"; ALPHA="${ALPHA:-10}"; CKPT="${CKPT:-100}"; SEED="${SEED:-20260921}"
NODES="${NODES:-4}"; RANKS=$((48 * NODES)); WALL="${WALL:-48:00:00}"; RHS="${RHS:-random}"
PROBES="${PROBES:-20}"; TRUE_EVERY="${TRUE_EVERY:-25}"; SEGMENTS="${SEGMENTS:-1}"; RESTART="${RESTART:-0}"
HERE="$(cd "$(dirname "$0")" && pwd)"; source "$HERE/../common/env.sh"; source "$HERE/../common/flags.sh"
source "$HERE/../common/manifest.sh"; source "$HERE/../common/submit.sh"
lga_require_flags spectral-restart "SPEC-LANCZOS" "SPEC-PCG" pencil-build-gn pencil-seed
H="${PAIR%%_*}"; PC="${PAIR#*_}"
case "$H" in gn) FH=0;; full) FH=1;; *) echo "PAIR must start with gn_ or full_" >&2; exit 1;; esac
case "$PC" in
  reg) PCFLAGS="--pencil-prec 0 --pencil-engine 0";;
  lg10|lg25|lg50|lg100) PCFLAGS="--pencil-prec 1 --pencil-k ${PC#lg} --pencil-build-gn 1 $FLAGS_PENCIL";;
  *) echo "PAIR's preconditioner must be reg|lg10|lg25|lg50|lg100" >&2; exit 1;;
esac
case "$MODE" in lanczos|pcg|slq) ;; *) echo "MODE must be lanczos|pcg|slq" >&2; exit 1;; esac
# the MAP at this alpha
if [ "$ALPHA" = 10 ]; then DEFBETA="$LGA/results/R2_newton_fn/rep6/beta/beta.petsc"
else DEFBETA="$LGA/results/R5_reg_continuation/alpha_$ALPHA/beta/beta.petsc"; fi
BETA="${BETA:-$DEFBETA}"; [ -f "$BETA" ] || { echo "no MAP at $BETA" >&2; exit 1; }
BASE=$(lga_ini antarctica_options_real_isaacprior_albmap75.ini)
TAG="${PAIR}_${MODE}_K${K}"; [ "$MODE" = pcg ] && TAG="${TAG}_${RHS}"
D="$HERE/a$ALPHA/$TAG"; mkdir -p "$D"
INI="$D/antarctica_options_alpha_${ALPHA}_tacc.ini"
sed "s#^\(\s*reg-alpha\s*=\s*\).*#\1${ALPHA}#" "$BASE" > "$INI"
grep -q "reg-alpha\s*=\s*${ALPHA}$" "$INI" || { echo "reg-alpha rewrite failed" >&2; exit 1; }
POPTS="$LGA/results/common/ini/petsc.neumann_opt_local_tightface_cg"
SPEC="--spectral $MODE --spectral-dir $D --spectral-steps $K --spectral-seed $SEED --spectral-ckpt $CKPT --spectral-rhs $RHS --spectral-true-res-every $TRUE_EVERY --spectral-slq-probes $PROBES"
FLAGS="-o $INI --PETSc:file $POPTS $FLAGS_PROBLEM --load-beta $BETA --optim-maxiter 1 --cg-maxiter 300 --strategy 0 --sfn 0 --full-hessian $FH $PCFLAGS $SPEC"
MANIFEST_INPUTS=("$INI" "$POPTS" "$BETA")
MANIFEST_NOTES=("pair $PAIR (full_hessian $FH, $PC), mode $MODE, K $K, alpha $ALPHA, seed $SEED, ckpt $CKPT, rhs $RHS, segments $SEGMENTS")
body () {   # $1 = 1 for a fresh start, 0 for a restart
  local fresh="$1"
  cat > "$D/body.sh" <<BODY
export LGA_YMIR_REPO="$YMIR_REPO" LGA_LGH_REPO="$LGH_REPO"
source "$LGA/results/common/env.sh"
export OMP_NUM_THREADS=1 MKL_NUM_THREADS=1
cd "$BUILD_DIR/example/antarctica" && mkdir -p data
RS=""
if [ "$fresh" = 0 ]; then
  [ -f "$D/state.txt" ] || { echo "restart requested but $D/state.txt does not exist"; exit 1; }
  grep -q "^k $K\$" "$D/state.txt" && { echo "already at K=$K, nothing to do"; exit 0; }
  RS="--spectral-restart $D"
fi
ibrun -n $RANKS ./ant_map_solve $FLAGS \$RS > "$D/run.log.\$SLURM_JOB_ID" 2>&1 || true
cat "$D/run.log.\$SLURM_JOB_ID" >> "$D/run.log"
grep -h "SPEC-\|\[PHASE\]\|\[PENCIL\] iter\|\[PENCIL-GLRD\]" "$D/run.log.\$SLURM_JOB_ID" | tail -8
grep -q "SPEC-[A-Z]*\] done" "$D/run.log.\$SLURM_JOB_ID" || { echo "no 'done' line: the driver did not finish (walltime? the next segment restarts from the checkpoint)"; exit 1; }
BODY
}
if [ "$SEGMENTS" -gt 1 ]; then
  body 1; write_manifest "$D" $NODES $RANKS "$WALL" "ibrun -n $RANKS ./ant_map_solve $FLAGS   (segment 1 of $SEGMENTS)"
  unset SBATCH_DEP; submit_job "$D" $NODES $RANKS "$WALL" "R7-$TAG-s1" "$D/body.sh"; prev="$LGA_LAST_JOB"
  for s in $(seq 2 $SEGMENTS); do
    body 0; export SBATCH_DEP="afterany:$prev"
    submit_job "$D" $NODES $RANKS "$WALL" "R7-$TAG-s$s" "$D/body.sh"; prev="$LGA_LAST_JOB"
  done
  unset SBATCH_DEP
else
  body $(( RESTART ? 0 : 1 ))
  write_manifest "$D" $NODES $RANKS "$WALL" "ibrun -n $RANKS ./ant_map_solve $FLAGS$([ "$RESTART" = 1 ] && echo " --spectral-restart $D")"
  submit_job "$D" $NODES $RANKS "$WALL" "R6-$TAG" "$D/body.sh"
fi
