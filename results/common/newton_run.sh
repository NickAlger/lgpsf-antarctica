# newton_run.sh -- newton_job <run_dir> <jobname> <walltime> "<extra flags>"
# One continental Newton run (4 nodes / 192 ranks) with the paper's shared flag block plus
# the flags that define it.  NEWTON_PRELUDE (optional): shell lines run in the job before
# the main ibrun; they may set EXTRA_RUNTIME, appended to the command line (R5 uses this
# to compute the cold-start gradient norm and pass it as --forcing-g0).  Writes the bank to <run_dir>/beta/, the log to <run_dir>/run.log,
# the manifest, the job script, and submits.  Sourced by the R1/R2/R3/R5 run.sh scripts
# AFTER common/env.sh, flags.sh, manifest.sh, submit.sh.
newton_job () {
  local dir="$1" name="$2" wall="$3" extra="$4"
  local ini="${NEWTON_INI:-$(lga_ini antarctica_options_real_isaacprior_albmap75.ini)}"
  local popts="$LGA/results/common/ini/petsc.neumann_opt_local_tightface_cg_logview"
  mkdir -p "$dir/beta"
  # --save-beta FIRST: if a stale binary ever drops the tail of the command line, the
  # iterates are the one thing that must survive (script 42's rule)
  local flags="--save-beta $dir/beta/beta.petsc --save-beta-iters 1 -o $ini --PETSc:file $popts $FLAGS_COMMON $extra"
  MANIFEST_INPUTS=("$ini" "$popts" "${MANIFEST_EXTRA_INPUTS[@]}")
  cat > "$dir/body.sh" <<BODY
source "$LGA/results/common/env.sh"
export OMP_NUM_THREADS=1 MKL_NUM_THREADS=1
cd "$BUILD_DIR/example/antarctica" && mkdir -p data
echo "libmetis resolves to:"; ldd ./.libs/ant_map_solve | grep -E "libmetis|libparmetis" || true
${NEWTON_PRELUDE:-}
ibrun -n 192 ./ant_map_solve $flags \$EXTRA_RUNTIME > "$dir/run.log" 2>&1 || true
echo "--- last lines of the run:"; grep -h "Optimization cost functional\|Gradient norm:\|optimization done\|\[STRAT\] iter\|\[PHASE\] iter" "$dir/run.log" | tail -12
# the only reliable success signal (every good run exits nonzero at teardown)
grep -q "Done optimizing" "$dir/run.log" || { echo "NO 'Done optimizing' in run.log -- the run did not finish (walltime, crash, or bad input)"; tail -40 "$dir/run.log"; exit 1; }
BODY
  write_manifest "$dir" 4 192 "$wall" "ibrun -n 192 ./ant_map_solve $flags"
  submit_job "$dir" 4 192 "$wall" "$name" "$dir/body.sh"
}
