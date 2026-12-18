#!/bin/bash
# DIAG1 -- the blown-up first ladder rung and the pdsyevd segfault of wave B (tag G, 2026-10-04).
#
# What happened.  Two of 42 tag G builds reported `[LGH-LADDER] rung 1: k=10 qcE` of 2.3e8 (B1 1e-1) and
# 3.9e8 (B1 1e-2), both in the build at Newton iteration 11; the ladder moved on and the later rungs were
# normal.  None in 160 earlier builds.  The 1e-2 run (3561129) then died with SIGSEGV on rank 379 inside
# MKL pdsyevd (pdsyrdb -> pdsbrdb -> DCOPY) at the first GLR step of that same build, sketch width
# ell0 = ceil(17025 / 0.7) = 24322.  No link between the two is established.
#
# What this does.  ONE production build (the ladder, then the GLR) at the banked iterate of that
# iteration, with the fit dumped at every rung, then stop (--optim-maxiter 1 --cg-maxiter 1).
#
# THE SEED (corrected 2026-10-04 evening).  ymir seeds each build with --pencil-seed + the Newton
# iteration (ant_prec_pencil.c: fopts.seed and the GLR sketch's gopts.seed), so the in-run builds at
# iteration 11 used 20260805 + 11 = 20260816, and BOTH blown-up rungs come from that one probe set (no
# other build of the wave was at iteration 11).  A loaded run builds at iteration 0, so the in-run probes
# and sketch need --pencil-seed 20260816.  Cases:
#   g1e-2_it11_s16  beta = B1_sweep/g1e-2_segv/beta/beta.petsc.it11, gamma 1e-2, seed 20260816,
#                   --glr-ell0 24322: the build that blew up at rung 1 and then segfaulted, repeated
#   g1e-1_it11_s16  beta = B1_sweep/g1e-1/beta/beta.petsc.it11, gamma 1e-1, seed 20260816, --glr-ell0 6148
#   g1e-2_it11, g1e-1_it11   the FIRST submission (3564556 / 3564557), base seed 20260805: other probes at
#                   the same iterate.  g1e-2_it11 ran: rungs 0.454 / 0.325 / 0.268 / 0.246, no blow-up, and
#                   pdsyevd at 24322 completed (kept 16812).  Its dump shows the mechanism all the same:
#                   ~1.5-2% of the rows at k = 10 ship a fitted Gaussian collapsed onto the row's own node
#                   whose kernel diagonal cancels the spike (entries up to 5e15, net of order 1): the net
#                   diagonal is rounding noise.  Also in the tag A and September dumps, so not new in tag G.
#                   g1e-1_it11 failed at launch (module load failed 5 times) and never ran.
# RESULT of the _s16 cases (3564671 / 3564672, 2026-10-04): the blown-up rung reproduces in both (3.889e8,
# 2.320e8; in-run 3.888e8, 2.319e8); ONE row carries it, the same in both: gid 107230, isotropic a-priori
# ellipsoid, a "searched" fit with a non-finite covariance whose spike cancels its kernel diagonal; at k = 15
# it ships the baseline.  pdsyevd at 24322 completed on the reproduced matrix: the segfault was a transient.
# Questions answered:
#   1. does rung 1 blow up again with the in-run probes?  (the job's .out: the LGH-LADDER lines;
#      LGH_QC_DEBUG adds the five held-out probes' ratios)
#   2. which rows are wild, and what was fitted there?  fitdump/fit_c1_k10.* (+ the .qc.rank* sidecar:
#      each row's share of the QC numerator); read on the laptop with readout.py
#   3. does pdsyevd crash again at 24322 with the same matrix?  (g1e-2_it11_s16: the PENCIL-GLRD-ADAPT
#      lines, or a second "Caught signal SEGV")
# Cost: 8 nodes; the 1e-2 case ~21 min (measured: build 1051 s of which the GLR 630 s), the 1e-1 case ~10 min.
# The dump is ~150 MB per rung (384 ranks x 3 files per rung), under <run>/fitdump.
#   DRY=1 bash run.sh;  bash run.sh;  CASES="g1e-1_it11_s16" bash run.sh for one;  PARTITION=skx bash run.sh
# Back on the laptop:
#   results_h1exp/common/sync.sh DIAG1_rung1_blowup --big
#   python results_h1exp/DIAG1_rung1_blowup/readout.py results_h1exp/DIAG1_rung1_blowup/g1e-2_it11_s16
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"; source "$HERE/../common/env.sh"; source "$HERE/../common/flags.sh"
source "$HERE/../common/manifest.sh"; source "$HERE/../common/submit.sh"; source "$HERE/../common/oneshot.sh"
lga_require_flags glr-ell0 load-beta "LGH-LADDER" "PENCIL-GLRD-ADAPT"
INI=$(lga_ini antarctica_options_real_h1exp_albmap75.ini)
POPTS="$LGA_RES/common/ini/petsc.neumann_opt_local_tightface_cg_logview"   # B1's (newton_job's default)
REP="LGH-LADDER|LGH-QC\]|LGH-FIT-DEBUG|LGH-FIT-DUMP|LGH-QC-DUMP|PENCIL-GLRD-ADAPT\]|PENCIL-GLRD\] iter|PENCIL\] iter|Caught signal SEGV|pdsyevd|Done optimizing"
for C in ${CASES:-g1e-2_it11_s16 g1e-1_it11_s16}; do
  SEED=20260805
  case "$C" in
    g1e-2_it11*) G=1e-2; ELL0=24322; BETA="$LGA_RES/B1_sweep/g1e-2_segv/beta/beta.petsc.it11";;
    g1e-1_it11*) G=1e-1; ELL0=6148;  BETA="$LGA_RES/B1_sweep/g1e-1/beta/beta.petsc.it11";;
    *) echo "case $C? (g1e-2_it11[_s16] | g1e-1_it11[_s16])" >&2; exit 1;;
  esac
  case "$C" in *_s16) SEED=20260816;; esac      # the in-run seed of a build at Newton iteration 11
  [ -f "$BETA" ] || { echo "$C: no banked iterate at $BETA" >&2; exit 1; }
  D="$HERE/$C"; mkdir -p "$D"
  MANIFEST_INPUTS=("$INI" "$POPTS" "$BETA")
  MANIFEST_NOTES=("DIAG1: one production build (B1's flags, ladder + GLR) at the banked iterate of Newton iteration 11, gamma $G, --pencil-seed $SEED, --glr-ell0 $ELL0, LGH_FIT_DUMP at every rung, LGH_QC_DEBUG")
  # B1's flags (B1_sweep/run.sh + newton_job), plus the load, the stop after one build, and the sketch width
  PARTITION="${PARTITION:-skx-dev}" ONESHOT_PRE="mkdir -p $D/fitdump; export LGH_FIT_DUMP=$D/fitdump/fit LGH_QC_DEBUG=1" \
  oneshot_job "$D" "DIAG1-$C" 8 01:00:00 "$G" 1 "-o $INI --reg-alpha $G --PETSc:file $POPTS --load-beta $BETA $FLAGS_COMMON --pencil-prec 1 --sfn 0 --strategy-stage3-relg 1e-1 --optim-rtol 1e-5 --pencil-seed $SEED --optim-maxiter 1 --cg-maxiter 1 --glr-ell0 $ELL0" "LGH-LADDER\] rung 1:" "$REP"
done
