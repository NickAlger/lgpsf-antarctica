#!/bin/bash
# I5 -- the scaling / memory / beta-load probe (PLAN.md, instrumentation I5).  Login node,
# from $WORK/lgpsf-antarctica/results/I5_probe.
#
# Three jobs at 192 / 384 / 768 ranks (4 / 8 / 16 nodes), each: load the same beta, write the
# basal coordinates (--write-beta-x/y: the order check across rank counts, verify_order.py),
# do 30 probe applies at inc-rtol 1e-10 (20 fit + 10 held-out) (a fixed-count fit sweep with the probes at the
# solve tolerance: the cost of a Hessian apply at each rank count), and report memory
# (-memory_view).  Answers: does the beta load at 384/768; how do applies scale; is N = 1
# feasible for F2 (memory at 192 extrapolated).
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"; source "$HERE/../common/env.sh"; source "$HERE/../common/flags.sh"
source "$HERE/../common/manifest.sh"; source "$HERE/../common/submit.sh"
lga_require_flags pencil-fit-sweep write-beta-x pencil-probe-inc-rtol
INI=$(lga_ini antarctica_options_real_isaacprior_albmap75.ini)
# -memory_view is a PETSc option: it goes in the options file, never on ymir's command line
# (ymir drops every flag after one it does not know)
POPTS="$LGA/results/common/ini/petsc.neumann_opt_local_tightface_cg_memview"
{ cat "$LGA/results/common/ini/petsc.neumann_opt_local_tightface_cg"; printf "\n  -memory_view\n"; } > "$POPTS"
BETA="${BETA:-$WORK/beta_real_isaacprior_real_yolo.petsc}"; [ -f "$BETA" ] || { echo "no beta $BETA" >&2; exit 1; }
MANIFEST_INPUTS=("$INI" "$POPTS" "$BETA")
for N in 4 8 16; do
  RANKS=$((48 * N)); D="$HERE/n$RANKS"; mkdir -p "$D"
  FLAGS="-o $INI --PETSc:file $POPTS --connfile $ANT/meshes/ymir_albmap_75_noshelves.p8c $FLAGS_PROBLEM --write-beta-x $D/beta_x.petsc --write-beta-y $D/beta_y.petsc --load-beta $BETA --optim-maxiter 1 --cg-maxiter 1 --strategy 0 --pencil-prec 1 --pencil-dist 1 $FLAGS_PENCIL --pencil-cache 200 --pencil-probe-inc-rtol 1e-10 --pencil-fit-sweep 20 --pencil-fit-sweep-qc 10"
  cat > "$D/body.sh" <<BODY
source "$LGA/results/common/env.sh"
export OMP_NUM_THREADS=1
cd "$BUILD_DIR/example/antarctica" && mkdir -p data
ibrun -n $RANKS ./ant_map_solve $FLAGS > "$D/probe.log" 2>&1 || true
grep -h "krylov_count\|\[PENCIL\] iter\|\[TIME\]" "$D/probe.log" | tail -30
grep -h -A4 "Summary of Memory Usage\|Maximum (over computational time) process memory" "$D/probe.log" | head -12
grep -q "\[PENCIL\] iter" "$D/probe.log" || { echo "NO [PENCIL] line -- the probe did not finish"; tail -30 "$D/probe.log"; exit 1; }
BODY
  write_manifest "$D" $N $RANKS 01:00:00 "ibrun -n $RANKS ./ant_map_solve $FLAGS"
  submit_job "$D" $N $RANKS 01:00:00 "I5-n$RANKS" "$D/body.sh"
done
