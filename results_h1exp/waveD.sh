#!/bin/bash
# waveD.sh -- the runs that need the MAP (dev/archive/WAVES-PLAN.md), in PARTS that can be submitted separately since
# 2026-10-05 (the anchor is the sweep's 1e-2 run, common/map.env, so nothing here waits for the repeats):
#   bash waveD.sh                          every part that is not on hold
#   PARTS="table sweep dump" bash waveD.sh                 some parts          DRY=1 looks first
#   PARTS="table sweep dump" GAMMAS=1e-2 MEMLOG=1 bash waveD.sh    THE PILOT (Nick, 2026-10-05): the table's
#       1e-2 column and the albmap_75 build sweep are the first FIXED-count 100-probe builds; memory is
#       recorded by default (MEMLOG, below)
# Parts (a part's prerequisites are checked before ANYTHING is submitted; a directory that already has a
# submitted job is skipped, so a part can be rerun to fill in what is missing):
#   dump     I3: field dump at the MAP and at F5's milestone iterates of the anchor run (4 nodes, short)
#   sweep    R4c: the albmap_40 build sweep at 10 / 25 / 55 / 100 probes, both held-out sets (24 nodes; tag K, 2026-10-26)
#   discs    R4: the four disc rungs (needs R4_area/inputs/beta_r*.petsc: tools/restrict_beta.py)
#   table    T4 at one MAP, GN Hessian: 4 gammas x 5 preconditioners = 20 jobs (R6_spectra/table.sh; GAMMAS= a
#            subset; HESSIANS="gn full" adds the full-Hessian block, dropped 2026-10-05)
#   spectra  F7 type 2: 8 LGPSF pairs + REG on both Hessians (10 jobs), tight, Lanczos cap SPEC_K (400, D7), cut at
#            300 values (D7); 24 nodes
#   pcg      F7 type 1, GN Hessian only since 2026-10-05: 5 PCG pairs + 2 with the physical right-hand side
#            (the bank iterate LGA_FN_ITER); HESSIANS_PCG="gn full" for both Hessians
#   impulse  I7 on albmap_75 (needs I7_impulse/points.txt, chosen from the I3 dump); IMPULSE_MESHES="albmap75 albmap40"
#            adds the finest mesh at the interpolated MAP (24 nodes; R9_mesh/inputs; Nick 2026-10-06), without R9's Newton runs
#   mesh     R9 on albmap_150 / 50 / 40 (3 / 16 / 24 nodes) and I7 on them (needs R9_mesh/inputs/beta_<mesh>.petsc: B3's
#            coordinates, the MAP interpolated on the laptop)
#   scaling  R10 strong scaling: ON HOLD (Nick, 2026-10-05), never in the default set.  With the tag G
#            sketch (~22,000 at 1e-2) the 1- and 2-node points do not fit in memory (~460 / ~250 GB per
#            node) and 4 nodes is thin.  PARTS=scaling submits it as it is.
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
source "$HERE/common/map.env"
LGA_RES="$HERE"; lga_map
G="$LGA_ADOPTED_GAMMA"
ALL="dump sweep discs table spectra pcg impulse mesh"
PARTS="${PARTS:-$ALL}"
for q in $PARTS; do case " $ALL scaling " in *" $q "*) ;; *) echo "unknown part '$q' (parts: $ALL scaling)" >&2; exit 1;; esac; done
want () { case " $PARTS " in *" $1 "*) return 0;; esac; return 1; }
export SKIP_SUBMITTED="${SKIP_SUBMITTED:-1}"
# memory is measured in every wave D job unless MEMLOG=0: -memory_view in the log (PETSc's aggregate peak) and
# the head node's used memory every 30 s (mem_node0.txt)
export MEMLOG="${MEMLOG:-1}"
miss=0; need () { [ -f "$1" ] || { echo "MISSING: $1  ($2)" >&2; miss=1; }; }
if want discs; then for r in r300 r500 r1000 r2000; do need "$HERE/R4_area/inputs/beta_$r.petsc" "restrict_beta.py"; done; fi
if want mesh; then for m in albmap150 albmap50 albmap40; do need "$HERE/R9_mesh/inputs/beta_$m.petsc" "the MAP interpolated with B3's coordinates"; done; fi
if want impulse || want mesh; then need "$HERE/I7_impulse/points.txt" "the impulse points, chosen from the I3 dump"; fi
if want pcg; then
  if [ -n "$LGA_FN_ITER" ]; then need "$MAP_BANK.it$(printf %02d $((10#$LGA_FN_ITER)))" "R8's physical right-hand side"
  else echo "MISSING: LGA_FN_ITER in map.env" >&2; miss=1; fi
fi
if want dump; then [ -n "$LGA_F5_ITERS" ] || { echo "MISSING: LGA_F5_ITERS in map.env" >&2; miss=1; }; fi
[ "$miss" = 0 ] || { echo "NOT submitted: fix the items above first" >&2; exit 1; }
if want dump; then bash "$HERE/I3_dump/run.sh"; fi
if want sweep; then RUNGS="albmap40 albmap40q1100" bash "$HERE/R4_area/run.sh"; fi
if want discs; then RUNGS="r300 r500 r1000 r2000" bash "$HERE/R4_area/run.sh"; fi
# T4 at one MAP for every gamma (R6_spectra/table.sh)
if want table; then BETA="$MAP_BETA" bash "$HERE/R6_spectra/table.sh"; fi
if want spectra; then
  # D7, revised 2026-10-28 (Nick): every spectrum of F7, REG and LGPSF, runs a FIXED SPEC_K = 400 Lanczos steps, and F7
  # draws every converged Ritz value (bound < |mu - 1| / 10; ~320 per run); no extension.  (Was: the 300 largest
  # deviations, extended in place with RESTART=1 until the 300th converged; before that 500.)  REG was K 8000 on 16 nodes in two segments (a ~6,000-eigenvalue object in the
  # old configuration; ~15,000 above 2 here).
  SPEC_K="${SPEC_K:-400}"   # D7 (revised 2026-10-28): 400 steps, fixed
  for h in gn full; do for p in lg10 lg25 lg55 lg100; do PAIR="${h}_$p" GAMMA="$G" BETA="$MAP_BETA" MODE=lanczos INC_RTOL=tight K=$SPEC_K RHS=random SEGMENTS=1 RESTART=0 WALL="${SPEC_WALL:-12:00:00}" bash "$HERE/R6_spectra/run.sh"; done; done
  # REG on BOTH Hessians since 2026-10-05 (Nick): the GN one gives the GN PCG panel its spectrum (PCG and the
  # condition numbers are GN only), the full one stays as the account of the full-Newton operator
  for h in gn full; do PAIR="${h}_reg" GAMMA="$G" BETA="$MAP_BETA" MODE=lanczos INC_RTOL=tight K=$SPEC_K RHS=random SEGMENTS=1 RESTART=0 WALL="${SPEC_WALL:-12:00:00}" bash "$HERE/R6_spectra/run.sh"; done
fi
if want pcg; then
  FN_BETA="$MAP_BANK.it$(printf %02d $((10#$LGA_FN_ITER)))"
  # 12 h requested (300 iterations at ~50 s plus a build is 5-8 h); without WALL these jobs asked for 48 h
  # GN HESSIAN ONLY (Nick, 2026-10-05): plain CG stops at the first negative curvature, which the full Hessian
  # has along the path (the anchor run's CG met it at iterations 21-26); HESSIANS_PCG="gn full" restores both
  for h in ${HESSIANS_PCG:-gn}; do for p in reg lg10 lg25 lg55 lg100; do PAIR="${h}_$p" GAMMA="$G" BETA="$MAP_BETA" MODE=pcg K=300 RHS=random SEGMENTS=1 RESTART=0 WALL="${PCG_WALL:-12:00:00}" bash "$HERE/R6_spectra/run.sh"; done; done
  for h in ${HESSIANS_PCG:-gn}; do for p in reg lg55; do PAIR="${h}_$p" GAMMA="$G" BETA="$FN_BETA" MODE=pcg K=300 RHS=gradient SEGMENTS=1 RESTART=0 WALL="${PCG_WALL:-12:00:00}" bash "$HERE/R6_spectra/run.sh"; done; done
fi
if want impulse; then for m in ${IMPULSE_MESHES:-albmap75}; do MESH=$m bash "$HERE/I7_impulse/run.sh"; done; fi
if want mesh; then
  bash "$HERE/R9_mesh/run.sh"
  for m in albmap150 albmap50 albmap40; do MESH=$m bash "$HERE/I7_impulse/run.sh"; done      # SKIP_SUBMITTED skips a mesh already run by the impulse part
fi
if want scaling; then bash "$HERE/R10_strong_scaling/run.sh"; fi
[ "${DRY:-0}" = 1 ] && { echo "(DRY) nothing submitted"; exit 0; }
echo "submitted: $PARTS"
