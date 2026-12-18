#!/bin/bash
# submit.sh -- submit the pdsyevd orthogonality scan.  NODES=24 (the application's 1 x 1152 regime; default) or NODES=4
# (192 ranks: the two-stage boundary moves to n >= 9,007, so the same scan tests whether a small cluster reproduces it).
#   export ACCOUNT=<allocation>; bash tools/pdsyevd_orth/submit.sh          (NODES=, WALL=, BIN= override; DRY=1 to look)
# The job's run directory: tools/pdsyevd_orth/runs/<date>_N<nodes>/ (job.slurm's RUNS list is read from the script itself;
# edit it there, or RUNS_FILE=<file> for another list).
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
NODES="${NODES:-24}"; WALL="${WALL:-02:30:00}"; BIN="${BIN:-$HERE/pdsyevd_orth}"
[ -x "$BIN" ] || { echo "no binary at $BIN: run build.sh first" >&2; exit 1; }
: "${ACCOUNT:?export ACCOUNT=<allocation>}"
RUNDIR="$HERE/runs/$(date -u +%Y-%m-%d)_N$NODES"; mkdir -p "$RUNDIR"
cp "$HERE/job.slurm" "$RUNDIR/job.slurm"
# the run list: RUNS_FILE=<file>, else tools/pdsyevd_orth/runs_N<nodes>.txt if it exists (runs_N4.txt: the small-cluster
# scan, sizes around that rank count's two-stage boundary), else job.slurm's own list (the 24-node scan)
RUNS_FILE="${RUNS_FILE:-$HERE/runs_N$NODES.txt}"; [ -f "$RUNS_FILE" ] || RUNS_FILE=""
if [ -n "${RUNS_FILE:-}" ]; then   # replace the RUNS block
  awk -v f="$RUNS_FILE" '/^done <<.RUNS.$/ {print; while ((getline l < f) > 0) print l; skip=1; next} /^RUNS$/ {skip=0} !skip' "$HERE/job.slurm" > "$RUNDIR/job.slurm"
fi
echo "submit: $NODES nodes, $((48*NODES)) ranks, wall $WALL, binary $BIN, run dir $RUNDIR, runs: ${RUNS_FILE:-the list in job.slurm}"
CMD=(sbatch -A "$ACCOUNT" -N "$NODES" -n "$((48*NODES))" -t "$WALL" -o "$RUNDIR/slurm_%j.out" -e "$RUNDIR/slurm_%j.err" \
     --export=ALL,RUNDIR="$RUNDIR",BIN="$BIN" "$RUNDIR/job.slurm")
echo "${CMD[*]}"
[ "${DRY:-0}" = 1 ] || "${CMD[@]}"
