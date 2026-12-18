# newton_run.sh -- newton_job <run_dir> <jobname> <walltime> <gamma> "<extra flags>"
# One continental Newton run with the h1exp shared flag block plus the flags that define it.
# THE H1EXP COPY of results/common/newton_run.sh; differences:
#   - <gamma> (the H1 weight) is an argument: passed as --reg-alpha right after the ini, and
#     the job checks that the [CONFIG] line resolved it;
#   - the job runs lga_env_check before ibrun, and lga_check_config (env.sh) on the log: a
#     watcher cancels the job as soon as [CONFIG] or delta_eff mismatch, and the final check
#     fails the job like the "Done optimizing" check;
#   - NEWTON_NODES / NEWTON_RANKS (default 24 / 1152 since tag H, 2026-10-11: albmap_40; 8 / 384 from 2026-09-29, 4 / 192 before), NEWTON_POPTS (the PETSc options file,
#     default ..._cg_logview), NEWTON_MEMLOG=1 (sample the head node's used memory every 30 s
#     into <run_dir>/mem_node0.txt).
# NEWTON_GATE (optional, WAVES-PLAN wave A): a gate verdict file (G0_gate/verdict.txt) read at
# the START of the job: first word FAIL -> the job exits at once (code 3, ~no node-hours);
# PASS -> runs, only if the verdict names THIS job's binary (its sha256, recorded since 2026-10-11; a PASS without one is a
# stale pre-tag-H verdict) -- otherwise exits 3;
# RUNNING or no file -> runs and records "gate pending" (gate_status.txt).
# NEWTON_CONN (optional; 2026-10-11): a mesh connectivity file passed as --connfile right after the ini (the paper's
# production mesh is albmap_40 since tag H: $ANT/meshes/ymir_albmap_40_noshelves.p8c; the ini's own mesh is albmap_75)
# and recorded among the manifest's inputs.  NEWTON_INI (optional) replaces the h1exp ini.  NEWTON_PRELUDE (optional): shell lines run
# in the job before the main ibrun; they may set EXTRA_RUNTIME, appended to the command
# line.  The extra flags must contain --pencil-prec 0|1.  Writes the bank to <run_dir>/beta/,
# the log to <run_dir>/run.log, the manifest, the job script, and submits (DRY=1: all but
# the sbatch, submit.sh).  Sourced AFTER common/env.sh, flags.sh, manifest.sh, submit.sh.
newton_job () {
  local dir="$1" name="$2" wall="$3" gamma="$4" extra="$5"
  local nodes="${NEWTON_NODES:-24}" ranks="${NEWTON_RANKS:-1152}" pp   # 24 / 1152 since tag H (albmap_40; 8 / 384 for albmap_75 through tag G)
  local ini="${NEWTON_INI:-$(lga_ini antarctica_options_real_h1exp_albmap75.ini)}"
  local popts="${NEWTON_POPTS:-$LGA_RES/common/ini/petsc.neumann_opt_local_tightface_cg_logview}"
  awk -v g="$gamma" 'BEGIN{exit !(g+0 > 0)}' || { echo "newton_job: gamma '$gamma' is not a positive number" >&2; return 1; }
  pp=$(printf '%s\n' "$extra" | grep -o -- "--pencil-prec [01]" | tail -1 | cut -d' ' -f2)
  [ -n "$pp" ] || { echo "newton_job: the extra flags must set --pencil-prec 0|1" >&2; return 1; }
  if grep -q "^job [0-9]* submitted" "$dir/manifest.md" 2>/dev/null && [ "${FORCE:-0}" != 1 ]; then
    [ "${SKIP_SUBMITTED:-0}" = 1 ] && { echo "skip (already submitted): $dir"; LGA_LAST_JOB=""; return 0; }
    echo "newton_job: $dir already has a submitted job (manifest.md); FORCE=1 to overwrite, SKIP_SUBMITTED=1 to skip" >&2; return 1
  fi
  mkdir -p "$dir/beta"
  # --save-beta FIRST: if a stale binary ever drops the tail of the command line, the
  # iterates are the one thing that must survive (script 42's rule)
  local conn=""
  if [ -n "${NEWTON_CONN:-}" ]; then [ -f "$NEWTON_CONN" ] || { echo "newton_job: no mesh at NEWTON_CONN=$NEWTON_CONN" >&2; return 1; }; conn="--connfile $NEWTON_CONN"; fi
  local flags="--save-beta $dir/beta/beta.petsc --save-beta-iters 1 -o $ini --reg-alpha $gamma --PETSc:file $popts $conn $FLAGS_COMMON $extra"
  MANIFEST_INPUTS=("$ini" "$popts" ${NEWTON_CONN:+"$NEWTON_CONN"} "${MANIFEST_EXTRA_INPUTS[@]}")
  MANIFEST_GAMMA="$gamma"
  local memlog=""
  [ "${NEWTON_MEMLOG:-0}" = 1 ] && memlog="while :; do echo \"\$(date +%s) \$(free -m | awk '/^Mem:/{print \$3}')\"; sleep 30; done > \"$dir/mem_node0.txt\" &"
  cat > "$dir/body.sh" <<BODY
export LGA_YMIR_REPO="$YMIR_REPO" LGA_LGH_REPO="$LGH_REPO"
source "$LGA_RES/common/env.sh"
export OMP_NUM_THREADS=1 MKL_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1
lga_env_check "$dir" || exit 1
$( [ -n "${NEWTON_GATE:-}" ] && cat <<GATE
gv=\$(head -1 "$NEWTON_GATE" 2>/dev/null | awk '{print \$1}')
gsha=\$(grep -m1 -o 'binary sha256 [0-9a-f]*' "$NEWTON_GATE" 2>/dev/null | awk '{print \$3}'); msha=\$(sha256sum "$BIN" | cut -c1-64)
case "\$gv" in
  PASS) if [ -z "\$gsha" ] || [ "\$gsha" != "\$msha" ]; then
          { echo "GATE PASS IS NOT THIS BINARY'S (gate \${gsha:-no sha256 recorded: a verdict from before 2026-10-11}, this job \$msha) -- not running (\$(date -u +%Y-%m-%dT%H:%M:%SZ))"; cat "$NEWTON_GATE"; } | tee "$dir/gate_status.txt"; exit 3
        fi
        echo "gate PASS (\$(head -1 "$NEWTON_GATE"); binary \$gsha)" | tee "$dir/gate_status.txt";;
  FAIL) { echo "GATE FAILED -- not running (\$(date -u +%Y-%m-%dT%H:%M:%SZ)):"; cat "$NEWTON_GATE"; } | tee "$dir/gate_status.txt"; exit 3;;
  *)    echo "gate PENDING (\${gv:-no verdict file}) -- running anyway (WAVES-PLAN self-gating)" | tee "$dir/gate_status.txt";;
esac
GATE
)
cd "$BUILD_DIR/example/antarctica" && mkdir -p data
echo "libmetis resolves to:"; ldd ./.libs/ant_map_solve | grep -E "libmetis|libparmetis" || true
${NEWTON_PRELUDE:-}
$memlog
# lga_launch (env.sh, 2026-10-28): retries a launch that hits a start-up I/O error, gives up (the job cancels itself) when no
# [CONFIG] has appeared 20 min after the first attempt, then cancels the job at the first [CONFIG] / delta_eff mismatch
lga_launch "$dir/run.log" $gamma $pp "$dir/config_check.txt" "" ibrun -n $ranks ./ant_map_solve $flags \$EXTRA_RUNTIME; prc=\$?
echo "--- the run's exit code: \$prc (tag K: 0 converged or the Newton cap, 3 the line search found no acceptable step; earlier binaries exited 1 at teardown)"
echo "--- last lines of the run:"; grep -h "Optimization cost functional\|Gradient norm:\|optimization done\|\[STRAT\] iter\|\[PHASE\] iter\|\[STAGE\]\|\[NEWTON\] status" "$dir/run.log" | tail -12
# the configuration check again on the whole log (a run can end before the watcher sees it)
lga_check_config "$dir/run.log" $gamma $pp > "$dir/config_check.txt" 2>&1; rc=\$?; cat "$dir/config_check.txt"
[ \$rc = 0 ] || { echo "CONFIG CHECK FAILED (rc \$rc: 1 mismatch, 2 line missing)"; tail -40 "$dir/run.log"; exit 1; }
# the success signal: "Done optimizing" (every finished run prints it) and, since tag K, no failed line search
grep -q "Done optimizing" "$dir/run.log" || { echo "NO 'Done optimizing' in run.log -- the run did not finish (walltime, crash, or bad input)"; tail -40 "$dir/run.log"; exit 1; }
if grep -q "\[NEWTON\] status: FAILED" "$dir/run.log"; then
  grep -h "\[NEWTON\] status\|no acceptable step" "$dir/run.log"
  echo "LINE SEARCH FAILED -- the run stopped at its last accepted iterate (in the beta bank), not at a converged MAP"; exit 3
fi
BODY
  write_manifest "$dir" "$nodes" "$ranks" "$wall" "ibrun -n $ranks ./ant_map_solve $flags"
  submit_job "$dir" "$nodes" "$ranks" "$wall" "$name" "$dir/body.sh"
}
