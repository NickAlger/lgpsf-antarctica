#!/bin/bash
# job.slurm -- the pdsyevd orthogonality scan (submit through submit.sh, which sets -N / -n / -A and the run directory).
# RUNS: one line per run, "n nb seed ENV..." -- the default list below reproduces the application's regime on 24 nodes
# (1 x 1152, nb 64) at the three sizes that bracket the two-stage boundary (n >= 650 sqrt(P) = 22,062), then the variants
# at the first defective size.  Each run is one ibrun; the SUMMARY lines are collected at the end.
#SBATCH -J pdsyevd-orth
#SBATCH -p skx
#SBATCH -t 02:30:00
#SBATCH --ntasks-per-node=48
module load gcc/13.2.0 impi/21.9 mkl >/dev/null 2>&1 || { echo "module load failed"; exit 1; }
export OMP_NUM_THREADS=1 MKL_NUM_THREADS=1
cd "${RUNDIR:?}"
BIN="${BIN:?}"; [ -x "$BIN" ] || { echo "no binary $BIN"; exit 1; }
echo "host $(hostname) nodes $SLURM_JOB_NUM_NODES tasks $SLURM_NTASKS binary $BIN $(date -u +%FT%TZ)"
ldd "$BIN" | grep -E 'mkl_scalapack|mkl_core|libmpi'
i=0
while read -r line; do
  [ -z "$line" ] && continue; case "$line" in \#*) continue;; esac
  set -- $line; n=$1; nb=$2; seed=$3; shift 3
  i=$((i+1)); tag=$(printf "run%02d_n%d_nb%d" $i $n $nb); [ $# -gt 0 ] && tag="${tag}_$(echo "$@" | tr ' =' '_-')"
  echo "=== $tag: env '$*' $(date -u +%T)"
  env "$@" ibrun "$BIN" $n $nb $seed > "$tag.log" 2>&1; rc=$?
  grep -h '^LIB\|^RUN\|^ORTH |\|^EIG\|^RESID\|^SUMMARY' "$tag.log" | cut -c1-400
  echo "=== $tag: rc $rc $(date -u +%T)"
done <<'RUNS'
16000 64 1
32000 64 1
48000 64 1
32000 64 1 DENSE=0.3
32000 64 1 GRADED=1
32000 64 1 GRID2D=1
32000 64 1 SOLVER=v
32000 64 1 LWPAD=0
32000 64 2
RUNS
echo "=== SUMMARY of all runs:"; grep -h '^SUMMARY' run*.log
echo "done $(date -u +%FT%TZ)"
