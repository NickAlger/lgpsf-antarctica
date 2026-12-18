# submit.sh -- submit_job <run_dir> <nodes> <ranks> <walltime> <jobname> <script body file>
# Writes <run_dir>/job.slurm (header + the body), submits it FROM the run dir so the .out/.err
# land there, and appends the job id to the manifest.  The body is a bash fragment that
# sources common/env.sh itself (so it can be read on its own).
# THE H1EXP COPY: prints what it submits; DRY=1 writes everything (manifest, body, job.slurm)
# but does not sbatch.  LGA_SELF_LOG (default 1 since 2026-10-02, Nick; 0 restores Slurm-opened logs):
# the job opens its own slurm_<jobid>.out/.err instead of Slurm (see below); tested on skx-dev with
# environment/archive/52_selflog_test_LOGIN_NODE.sh (job 3557034).
submit_job () {
  local dir="$1" nodes="$2" ranks="$3" wall="$4" name="$5" body="$6" job="$1/job.slurm"
  {
    echo "#!/bin/bash"
    echo "#SBATCH -J $name"; echo "#SBATCH -p ${PARTITION:-skx}"; echo "#SBATCH -N $nodes"; echo "#SBATCH -n $ranks"
    echo "#SBATCH -t $wall"; echo "#SBATCH -A ${ACCOUNT:-${SBATCH_ACCOUNT:?export SBATCH_ACCOUNT=<allocation> (or ACCOUNT=) before submitting}}"
    # TACC POLICY (docs.tacc.utexas.edu/hpc/stampede3, notice of 2026-06-12, read 2026-10-09): "Do not request or
    # exclude specific compute nodes when submitting jobs without prior approval from TACC staff."  Do NOT set
    # LGA_EXCLUDE without that approval.
    # LGA_EXCLUDE="c485-041,c486-081": keep named nodes out of the job.  On 2026-10-04 two nodes with a broken
    # $WORK mount killed three jobs in a row at launch: a job that dies at once frees its nodes at once, and
    # the next job in the queue is handed the same ones.
    if [ -n "${LGA_EXCLUDE:-}" ]; then echo "#SBATCH --exclude=$LGA_EXCLUDE"; fi
    if [ "${LGA_SELF_LOG:-1}" = 1 ]; then
      # Self-opened logs (2026-10-02; the DEFAULT).  Slurm's own stdout/stderr go to /dev/null and the script opens
      # <run_dir>/slurm_<jobid>.out/.err itself, waiting through a stall.  Why: on 2026-10-01 three of
      # eleven jobs starting together (3553028, 3553029, 3553037) died after 3 min with ExitCode 0:53 and
      # NO output files: the batch step's I/O setup failed on a stalled $WORK, before the script ran.
      # With this, a stalled log directory DELAYS the job (up to 10 min, then exit 97) instead.
      echo "#SBATCH -o /dev/null"; echo "#SBATCH -e /dev/null"
      echo
      echo "_o=\"$dir/slurm_\${SLURM_JOB_ID}.out\"; _e=\"$dir/slurm_\${SLURM_JOB_ID}.err\""
      echo '_n=0; until ( : >> "$_o" ) 2>/dev/null; do _n=$((_n+1)); [ $_n -ge 60 ] && exit 97; sleep 10; done'
      echo 'exec >> "$_o" 2>> "$_e"'
      echo '[ $_n -gt 0 ] && echo "note: the log directory was not writable for $((_n*10)) s at job start (self-opened logs)"'
    else
      echo "#SBATCH -o $dir/slurm_%j.out"; echo "#SBATCH -e $dir/slurm_%j.err"
    fi
    echo; cat "$body"
  } > "$job"
  # TACC's sbatch prints its banner to stdout even with --parsable: keep the trailing number
  # SBATCH_DEP (optional, e.g. afterany:3512081): the job waits for another; "afterany"
  # because every good ant_map_solve job exits nonzero at teardown, so afterok never fires
  local dep=(); [ -n "${SBATCH_DEP:-}" ] && dep=(--dependency="$SBATCH_DEP")
  echo "job $name: $nodes nodes, $ranks ranks, $wall, partition ${PARTITION:-skx}${SBATCH_DEP:+, after $SBATCH_DEP}: $job"
  if [ "${DRY:-0}" = 1 ]; then
    echo "DRY: not submitted (job.slurm, body.sh and manifest.md written in $dir)"
    echo "DRY run, not submitted $(date -u +%Y-%m-%dT%H:%M:%SZ)" >> "$dir/manifest.md"; LGA_LAST_JOB=""; return 0
  fi
  local out id; out=$(cd "$dir" && sbatch --parsable "${dep[@]}" "$job") || { echo "sbatch failed" >&2; return 1; }
  id=$(printf '%s\n' "$out" | grep -o '^[0-9]\+' | tail -1)
  LGA_LAST_JOB="$id"
  echo "job $id submitted $(date -u +%Y-%m-%dT%H:%M:%SZ) ($nodes nodes, $ranks ranks, $wall)" >> "$dir/manifest.md"
  echo "submitted job $id from $dir"
}
