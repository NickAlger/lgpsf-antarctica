#!/bin/bash
# R10 -- strong scaling of the preconditioner (F2) on the I6 timing driver (ymir --spectral
# timing, tag B).  One job per node count, each run TWICE (PASS=1|2):
#   for N in 1 2 4 8 16 32 64; do NODES=$N PASS=1 bash run.sh; done        (login node)
#   for K in 10 25 50 100; do NODES=4 K=$K TAG=k$(printf %03d $K)_n04 bash run.sh; done   F2 panel (c)
# Per job, at the paper's MAP (R2 rep6), alpha = 10, 48 ranks per node, threads 1:
#   the build at EXACTLY 50 probes (--pencil-k 50 --strategy 0, ladder off; hashed probes,
#   so the same probes at every rank count), production sketch 8000, the 2D ScaLAPACK grid
#   (--glrd-grid2d 1) so the dense stage is not artificially bad at large P;
#   then --spectral timing: 100 inverse applies (the Woodbury solve CG pays per iteration),
#   100 forward applies (B v + c R v), 10 reference Hessian applies at the ini's incremental
#   tolerance, each on seeded random vectors after a warm-up with a barrier per apply;
#   -memory_view and the driver's max-RSS line answer the N = 1 question from data.
# The build phases come from the [TIME] / [PENCIL] / [PENCIL-GLRD] / [PENCIL-FIT] lines.
# N = 1 is a memory risk (~160 GB of 192 on paper): submit it last, and if it dies the series
# starts at N = 2 and the paper says so.  Walltime: 4 h at N = 1 (every phase < ~2 h at 48
# ranks), 2 h elsewhere.
set -e
NODES="${NODES:?set NODES=1|2|4|8|16|32|64}"; PASS="${PASS:-1}"; RANKS=$((48 * NODES))
# tag B binary: a second checkout/build ($WORK/ymir-uqice-B, git worktree at paper-det-B) so the
# queued tag A jobs keep their binary; override with LGA_YMIR_REPO=... (env.sh)
export LGA_YMIR_REPO="${LGA_YMIR_REPO:-$WORK/ymir-uqice-B}"
export LGA_LGH_REPO="${LGA_LGH_REPO:-$WORK/lgpsf-hessian-B}"
K="${K:-50}"; APPLIES="${APPLIES:-100}"; HAPPLIES="${HAPPLIES:-10}"; SEED="${SEED:-20260921}"
HERE="$(cd "$(dirname "$0")" && pwd)"; source "$HERE/../common/env.sh"; source "$HERE/../common/flags.sh"
source "$HERE/../common/manifest.sh"; source "$HERE/../common/submit.sh"
lga_require_flags "SPEC-TIMING" spectral-applies glrd-grid2d pencil-build-gn
BETA="${BETA:-$LGA/results/R2_newton_fn/rep6/beta/beta.petsc}"; [ -f "$BETA" ] || { echo "no MAP at $BETA" >&2; exit 1; }
INI=$(lga_ini antarctica_options_real_isaacprior_albmap75.ini)
POPTS="$LGA/results/common/ini/petsc.neumann_opt_local_tightface_cg_memview"
{ cat "$LGA/results/common/ini/petsc.neumann_opt_local_tightface_cg"; printf "\n  -memory_view\n"; } > "$POPTS"
D="$HERE/${TAG:-n$(printf %02d $NODES)_pass$PASS}"; mkdir -p "$D"   # TAG=k<K>_n04 for the probe-count panel (F2c)
WALL=02:00:00; [ "$NODES" = 1 ] && WALL=04:00:00
FLAGS="-o $INI --PETSc:file $POPTS $FLAGS_PROBLEM --load-beta $BETA --optim-maxiter 1 --cg-maxiter 300 --strategy 0 --sfn 0 --full-hessian 0 --pencil-prec 1 --pencil-k $K --pencil-build-gn 1 $FLAGS_PENCIL --glrd-grid2d 1 --spectral timing --spectral-dir $D --spectral-seed $SEED --spectral-applies $APPLIES --spectral-hessian-applies $HAPPLIES"
MANIFEST_INPUTS=("$INI" "$POPTS" "$BETA")
MANIFEST_NOTES=("strong scaling: $NODES nodes / $RANKS ranks, pass $PASS, build at exactly $K probes (ladder off), $APPLIES forward+inverse applies, $HAPPLIES Hessian applies, seed $SEED, 2D ScaLAPACK grid")
cat > "$D/body.sh" <<BODY
export LGA_YMIR_REPO="$YMIR_REPO" LGA_LGH_REPO="$LGH_REPO"
source "$LGA/results/common/env.sh"
export OMP_NUM_THREADS=1 MKL_NUM_THREADS=1
cd "$BUILD_DIR/example/antarctica" && mkdir -p data
ibrun -n $RANKS ./ant_map_solve $FLAGS > "$D/run.log" 2>&1 || true
grep -h "\[TIME\] iter 0\|\[PENCIL\] iter\|\[PENCIL-GLRD\] iter\|\[PENCIL-FIT\] iter 0: fit wall\|SPEC-TIMING\|Maximum (over computational time) process memory" "$D/run.log" | cut -c1-200
grep -q "SPEC-TIMING\] done" "$D/run.log" || { echo "no '[SPEC-TIMING] done' -- the job did not finish (memory at N=$NODES?)"; tail -30 "$D/run.log"; exit 1; }
BODY
write_manifest "$D" $NODES $RANKS "$WALL" "ibrun -n $RANKS ./ant_map_solve $FLAGS"
submit_job "$D" $NODES $RANKS "$WALL" "R10-n$NODES-p$PASS" "$D/body.sh"
