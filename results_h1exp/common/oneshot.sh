# oneshot.sh -- oneshot_job <dir> <jobname> <nodes> <walltime> <gamma> <pencil-prec 0|1> "<flags>" "<done regex>" "<report regex>"
# A single ant_map_solve run that is not a Newton solve (a build, a dump, a timing, an impulse
# run): the body runs lga_env_check before ibrun, then the [CONFIG] check on the log (gamma, the
# pencil, delta_eff), then requires <done regex> in the log; <report regex> lines are echoed to
# the job's .out.  Writes body.sh, manifest.md, job.slurm and submits (DRY=1: all but sbatch).
# 48 ranks per node unless ONESHOT_RANKS is set.  Sourced after env.sh, flags.sh, manifest.sh, submit.sh.  MANIFEST_INPUTS /
# MANIFEST_NOTES / MANIFEST_GAMMA as for newton_job; ONESHOT_PRE: shell lines run before ibrun
# (e.g. export LGH_FIT_DUMP=...).  ONESHOT_ENV (2026-10-17): shell lines run right AFTER env.sh and
# BEFORE lga_env_check, for an override of the environment that the env check must then record
# (the newer-MKL arm of R11_rowfit/run.sh: LD_LIBRARY_PATH); ONESHOT_PRE runs after the check.
oneshot_job () {
  local dir="$1" name="$2" nodes="$3" wall="$4" gamma="$5" pp="$6" flags="$7" done_re="$8" rep_re="$9"
  local ranks=${ONESHOT_RANKS:-$((48 * nodes))}
  # MEMLOG=1 (2026-10-05): sample the head node's used memory every 30 s into <dir>/mem_node0.txt, as newton_job's NEWTON_MEMLOG
  local memlog=""; [ "${MEMLOG:-0}" = 1 ] && memlog="while :; do echo \"\$(date +%s) \$(free -m | awk '/^Mem:/{print \$3}')\"; sleep 30; done > \"$dir/mem_node0.txt\" &"
  if grep -q "^job [0-9]* submitted" "$dir/manifest.md" 2>/dev/null && [ "${FORCE:-0}" != 1 ]; then
    [ "${SKIP_SUBMITTED:-0}" = 1 ] && { echo "skip (already submitted): $dir"; LGA_LAST_JOB=""; return 0; }
    echo "oneshot_job: $dir already has a submitted job (manifest.md); FORCE=1 to overwrite, SKIP_SUBMITTED=1 to skip" >&2; return 1
  fi
  mkdir -p "$dir"
  MANIFEST_GAMMA="$gamma"
  cat > "$dir/body.sh" <<BODY
export LGA_YMIR_REPO="$YMIR_REPO" LGA_LGH_REPO="$LGH_REPO"
source "$LGA_RES/common/env.sh"
${ONESHOT_ENV:-}
export OMP_NUM_THREADS=1 MKL_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1
lga_env_check "$dir" || exit 1
cd "$BUILD_DIR/example/antarctica" && mkdir -p data
${ONESHOT_PRE:-}
$memlog
# lga_launch (env.sh, 2026-10-28): start-up I/O errors retried, no [CONFIG] 20 min after the first attempt = the job cancels itself
lga_launch "$dir/run.log" $gamma $pp "$dir/config_check.txt" "" ibrun -n $ranks ./ant_map_solve $flags || true
grep -hE "$rep_re" "$dir/run.log" | cut -c1-220
lga_check_config "$dir/run.log" $gamma $pp > "$dir/config_check.txt" 2>&1; rc=\$?; cat "$dir/config_check.txt"
[ \$rc = 0 ] || { echo "CONFIG CHECK FAILED (rc \$rc)"; tail -30 "$dir/run.log"; exit 1; }
grep -qE "$done_re" "$dir/run.log" || { echo "no '$done_re' in run.log -- the run did not finish"; tail -30 "$dir/run.log"; exit 1; }
BODY
  write_manifest "$dir" "$nodes" "$ranks" "$wall" "ibrun -n $ranks ./ant_map_solve $flags"
  submit_job "$dir" "$nodes" "$ranks" "$wall" "$name" "$dir/body.sh"
}
