#!/bin/bash
# 52_selflog_test_LOGIN_NODE.sh -- a 1-node, 5-minute skx-dev job submitted with LGA_SELF_LOG=1, to see that
# TACC's sbatch accepts "-o /dev/null" and that the job's self-opened slurm_<jobid>.out/.err appear with
# their content.  LOGIN NODE.  Background: results_h1exp/common/submit.sh (the 0:53 launch failures of
# 2026-10-01).  PASS = sacct shows COMPLETED 0:0 and both files hold their line.
#     bash $WORK/lgpsf-antarctica/environment/52_selflog_test_LOGIN_NODE.sh
#     ... when it has run:
#     D=$WORK/lgpsf-antarctica/results_h1exp/common/selflog_test; ls $D; cat $D/slurm_*.out $D/slurm_*.err
#     sacct -j <id> -o JobID%14,State,ExitCode,Elapsed
set -e
LGA="$WORK/lgpsf-antarctica"; D="$LGA/results_h1exp/common/selflog_test"; mkdir -p "$D"; rm -f "$D"/slurm_*
source "$LGA/results_h1exp/common/submit.sh"
cat > "$D/body.sh" <<'B'
echo "stdout line from $(hostname) at $(date -u +%FT%TZ), job $SLURM_JOB_ID, cwd $(pwd)"
echo "stderr line" >&2
B
echo "# manifest: self-opened-log test ($(date -u +%FT%TZ))" > "$D/manifest.md"
LGA_SELF_LOG=1 PARTITION=skx-dev submit_job "$D" 1 1 00:05:00 selflog "$D/body.sh"
