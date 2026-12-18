#!/bin/bash
# R2 -- THE PROBE-SEED REPEATS (dev/CAMPAIGN-PLAN-2026-10-10.md wave B, D5; tag H, 2026-10-11): TWO more seeds at the adopted
# gamma on albmap_40, 24 nodes (REPS="3 4" by default: seeds 20260806 / 20260807); with the sweep's own 1e-2 run (seed
# 20260805) they are T1's three seeds.  The same-seed determinism repeat (rep 2) is GONE from the plan (D6: fit repeats at the
# MAP instead); reps 1, 2, 5, 6 stay selectable.  The tag G repeats on albmap_75 (2026-10-05/06) are the record in
# g1e-2_tagG (`bash ../retire_tagG.sh` first).  Seeds 20261805 / 20262805 (1000 apart; tag G's 20260806 / 07 were one apart and, with
# ymir's seed + iteration, shared probe sets across iterations).  WALL: 24 h by default (D12's request for the sweep's 1e-2 run; the only measured
# albmap_40 wall at this gamma is tag G's 15.2 h, the table's projection ~8 h) -- wave B is submitted after that run is read out, so
# set WALL from its measured wall x 1.5 then (review D14, 2026-10-11).
# ORIGINAL (wave C of dev/archive/WAVES-PLAN.md): LGPSF-GN-FN, the paper's method, at the ADOPTED gamma (possibly
# interpolated between sweep values, so no sweep run is reused).  R2 flags: the pencil from
# iteration 0, GN -> full Hessian at rel_g 1e-1, cold start, to rel_g < 1e-5, bank every
# iteration.  SIX repeats (Nick, 2026-09-20): reps 1, 3, 4, 5, 6 with five DIFFERENT probe seeds
# (the spread a user would see; their median is T1's and F1's representative run.  Since 2026-10-05 it
# is NOT wave D's MAP any more: that is the sweep's own 1e-2 run, common/map.env), reps 1, 2 with the
# SAME seed (run-to-run rounding alone).
#   bash run.sh <gamma>                    all six reps       -> g<gamma>/rep<N>/  (login node)
#   REPS="3 4" bash run.sh <gamma>         a subset
#   DRY=1 bash run.sh <gamma>              manifests + job scripts, no sbatch
# WALL (default 12 h since 2026-10-05: the sweep's 1e-2 run converged in 5.8 h on 8 nodes; was 36 h).
set -e
G="${1:?usage: bash run.sh <gamma>  (the adopted gamma, as spelled in the directory name)}"
HERE="$(cd "$(dirname "$0")" && pwd)"; source "$HERE/../common/env.sh"; source "$HERE/../common/flags.sh"
source "$HERE/../common/manifest.sh"; source "$HERE/../common/submit.sh"; source "$HERE/../common/newton_run.sh"
lga_require_flags '\[CONFIG\] beta-type' delta_eff basal-heat-flux-scale netcdf-fill-missing "FALLBACK solve, rate not judged" strategy-stage3-relg pencil-seed pencil-ladder-table
case "$YMIR_REPO" in *-tagM) ;; *) echo "REFUSING: YMIR_REPO=$YMIR_REPO is not the tag M worktree (a stale LGA_YMIR_REPO / LGA_LGH_REPO / LGA_LGPSF_REPO export in this shell? unset them)" >&2; exit 1;; esac
export NEWTON_POPTS="$(MEMLOG=1 lga_popts "$LGA_RES/common/ini/petsc.neumann_opt_local_tightface_cg_logview")"   # -memory_view: PETSc's peak over ALL ranks in the log (mem_node0.txt samples the head node only)
MESH="${MESH:-albmap40}"; N="${NODES:-24}"
CONN="$ANT/meshes/ymir_${MESH/albmap/albmap_}_noshelves.p8c"; [ -f "$CONN" ] || { echo "no mesh $CONN" >&2; exit 1; }
export NEWTON_CONN="$CONN" NEWTON_NODES=$N NEWTON_RANKS=$((48 * N)) NEWTON_MEMLOG=1
for REP in ${REPS:-3 4}; do
  # seeds 1000 apart since tag H (review D14, 2026-10-11): ymir seeds build i with pencil_seed + i, so seeds one apart (tag G: 20260806..09)
  # reuse one another's probe sets one iteration later; 1000 apart they never coincide within the Newton cap 250
  case "$REP" in 1|2) SEED=20260805;; 3) SEED=20261805;; 4) SEED=20262805;; 5) SEED=20263805;; 6) SEED=20264805;; *) echo "REP must be 1..6" >&2; exit 1;; esac
  MANIFEST_NOTES=("wave B (tag K), R2 rep $REP, $MESH, $N nodes, gamma $G, probe seed $SEED (reps 1,2 share 20260805 = the sweep's; reps 3-6 are 20261805, 20262805, 20263805, 20264805 since tag H)")
  newton_job "$HERE/g$G/rep$REP" "R2-g$G-rep$REP" "${WALL:-24:00:00}" "$G" "--pencil-prec 1 --sfn 0 --strategy-stage3-relg 1e-1 --optim-rtol 1e-5 --pencil-seed $SEED"
done
