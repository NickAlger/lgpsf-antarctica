#!/bin/bash
# B1 -- THE L-CURVE SWEEP OF THE PAPER (dev/CAMPAIGN-PLAN-2026-10-10.md, wave A; tag H, 2026-10-11): LGPSF-GN-FN with the table
# (flags.sh FLAGS_PENCIL at tag H) on albmap_40, 24 nodes / 1152 ranks (albmap_75's load per rank; B2 measured 153 GB per
# node at 12 nodes), cold starts, the bank every iteration, probe seed 20260805, --optim-rtol 1e-5, the Newton cap 250 (D15:
# the wall binds, never the count), one job per gamma on the half-decade grid 1e0 .. 1e-3 (D3: seven gammas; 3.16e-4 and
# 1e-4 dropped), wall requests per gamma (D12) 12 / 12 / 12 / 24 / 24 / 48 / 48 h for 1e0 / 3.16e-1 / 1e-1 / 3.16e-2 / 1e-2 /
# 3.16e-3 / 1e-3.  A run that reaches its wall is reported as a capped point (D11).  The 1e-2 run is the MAP of record (D4,
# common/map.env).  The tag G sweep on albmap_75 (2026-10-04/05) is the record in the g*_tagG directories: run
# `bash ../retire_tagG.sh` first (on TACC and on the laptop); newton_job refuses a directory with a submitted job.
#   bash run.sh                       all seven gammas  -> g<gamma>/
#   GAMMAS="1e-2 1e-3" bash run.sh    a subset
#   DRY=1 bash run.sh                 manifests + job scripts, no sbatch
#   WALL=hh:mm:ss                     one wall for every gamma instead of the D12 table; MAXITER=<n> the Newton cap
#   NODES=24                          nodes (ranks = 48 x nodes); MESH=albmap40 (albmap75 for a comparison run on the old mesh)
# Submit together with R3 (REG, 12 nodes, 48 h) after the gate G0 passed and the pre-submission review (D14) is done.
#
# HISTORY.  Tag G (2026-10-03): the tag F jobs (3553026-3553038) carried the a-priori flow stretch, the angular cap and the
# old calibration (`retire_tagF.sh`, g*_tagF); the tag G sweep ran nine gammas on albmap_75 on 8 nodes with the Newton cap
# 60 (1e-3 and 3.16e-4 rerun from scratch with cap 120: g*_cap60; 1e-4 on hold; the 64000-ceiling attempts g*_ell64k).
# 3.16e-5 and 1e-5 were dropped on 2026-09-30 (laptop L-curve: CG breakdowns, no misfit gain).  A1 was the pre-fix 1e-2
# point before tag F.  No restart segments by default; a run that hits the wall is a capped point (D11), not resumed
# (B1_sweep/continue.sh's recipe exists if a continuation is ever wanted, outside the timing record).
set -e
GRID="1e0 3.16e-1 1e-1 3.16e-2 1e-2 3.16e-3 1e-3"
GAMMAS="${GAMMAS:-$GRID}"
HERE="$(cd "$(dirname "$0")" && pwd)"; source "$HERE/../common/env.sh"; source "$HERE/../common/flags.sh"
source "$HERE/../common/manifest.sh"; source "$HERE/../common/submit.sh"; source "$HERE/../common/newton_run.sh"
lga_require_flags '\[CONFIG\] beta-type' delta_eff basal-heat-flux-scale netcdf-fill-missing "FALLBACK solve, rate not judged" strategy-stage3-relg pencil-seed pencil-ladder-table PENCIL-TABLE
case "${MAXITER:-}" in ""|*[!0-9]*) [ -z "${MAXITER:-}" ] || { echo "MAXITER must be a whole number" >&2; exit 1; };; esac
case "$YMIR_REPO" in *-tagM) ;; *) echo "REFUSING: YMIR_REPO=$YMIR_REPO is not the tag M worktree (a stale LGA_YMIR_REPO / LGA_LGH_REPO / LGA_LGPSF_REPO export in this shell? unset them)" >&2; exit 1;; esac
export NEWTON_POPTS="$(MEMLOG=1 lga_popts "$LGA_RES/common/ini/petsc.neumann_opt_local_tightface_cg_logview")"   # -memory_view: PETSc's peak over ALL ranks in the log (mem_node0.txt samples the head node only)
MESH="${MESH:-albmap40}"; N="${NODES:-24}"
CONN="$ANT/meshes/ymir_${MESH/albmap/albmap_}_noshelves.p8c"; [ -f "$CONN" ] || { echo "no mesh $CONN" >&2; exit 1; }
wall_of () {   # D12: the wall request per gamma (the albmap_75 ratios to 1e-2: 0.46 / 0.38 / 0.39 / 0.55 / 1 / 2.9; 1e-3 at the cap)
  case "$1" in 1e0|3.16e-1|1e-1) echo 12:00:00;; 3.16e-2|1e-2) echo 24:00:00;; 3.16e-3|1e-3) echo 48:00:00;;
  *) echo 48:00:00;; esac
}
for G in $GAMMAS; do
  W="${WALL:-$(wall_of "$G")}"
  MANIFEST_NOTES=("wave A sweep (B1), $MESH, $N nodes, LGPSF-GN-FN with the table (tag K), gamma $G, cold start, probe seed 20260805, wall $W (D12)${MAXITER:+, Newton cap $MAXITER instead of the flag block value (250 since 2026-10-10)}")
  NEWTON_CONN="$CONN" NEWTON_NODES=$N NEWTON_RANKS=$((48 * N)) NEWTON_MEMLOG=1 NEWTON_GATE="$LGA_RES/G0_gate/verdict.txt" \
  newton_job "$HERE/g$G" "B1-g$G" "$W" "$G" "--pencil-prec 1 --sfn 0 --strategy-stage3-relg 1e-1 --optim-rtol 1e-5 --pencil-seed 20260805${MAXITER:+ --optim-maxiter $MAXITER}"
done
