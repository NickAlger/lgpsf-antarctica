# submit.sh -- submit_job <run_dir> <nodes> <ranks> <walltime> <jobname> <script body file>
# Writes <run_dir>/job.slurm (header + the body), submits it FROM the run dir so the .out/.err
# land there, and appends the job id to the manifest.  The body is a bash fragment that
# sources common/env.sh itself (so it can be read on its own).
submit_job () {
  local dir="$1" nodes="$2" ranks="$3" wall="$4" name="$5" body="$6" job="$1/job.slurm"
  {
    echo "#!/bin/bash"
    echo "#SBATCH -J $name"; echo "#SBATCH -p ${PARTITION:-skx}"; echo "#SBATCH -N $nodes"; echo "#SBATCH -n $ranks"
    echo "#SBATCH -t $wall"; echo "#SBATCH -A ${ACCOUNT:-${SBATCH_ACCOUNT:?export SBATCH_ACCOUNT=<allocation> (or ACCOUNT=) before submitting}}"
    echo "#SBATCH -o $dir/slurm_%j.out"; echo "#SBATCH -e $dir/slurm_%j.err"
    echo; cat "$body"
  } > "$job"
  # TACC's sbatch prints its banner to stdout even with --parsable: keep the trailing number
  # SBATCH_DEP (optional, e.g. afterany:3512081): the job waits for another; "afterany"
  # because every good ant_map_solve job exits nonzero at teardown, so afterok never fires
  local dep=(); [ -n "${SBATCH_DEP:-}" ] && dep=(--dependency="$SBATCH_DEP")
  local out id; out=$(cd "$dir" && sbatch --parsable "${dep[@]}" "$job") || { echo "sbatch failed" >&2; return 1; }
  id=$(printf '%s\n' "$out" | grep -o '^[0-9]\+' | tail -1)
  LGA_LAST_JOB="$id"
  echo "job $id submitted $(date -u +%Y-%m-%dT%H:%M:%SZ) ($nodes nodes, $ranks ranks, $wall)" >> "$dir/manifest.md"
  echo "submitted job $id from $dir"
}
