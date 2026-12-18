#!/bin/bash
# R11 -- ONE validation run of the row-fit redesign at the albmap_40 MAP (Nick, 2026-10-09: "fix the robustness problem in
# as simple and justifiable a way as possible, without tanking performance"; no A/B on Stampede3).  skx-dev, 16 nodes, 2 h.
# The MAP is the albmap_40 Newton run's own bank (R9_mesh/albmap40_newton, gamma 1e-2); the binary the post-2026-10-09 heads
# (environment/56-58; its new options OFF are tag G's row fit).
#   ARM=V4 (the default) = flags.sh FLAGS_ROWFIT_V4, THE TABLE (Nick's design, 2026-10-09 evening; ROWFIT-REDESIGN change 8):
#          the a-priori guess at the surrogate mean and circles h / sigma / 3 sigma at the node; every admissible guess climbs its
#          own cold LG ladder and contributes a fixed-frame entry at every level; best cross-validation entry over the table ships;
#          no separate baseline, no certificate, no full-window re-score; floor 0.3 quadrature spacings at each guess's centre;
#          probe rungs 10 / 25 / 40 / .., coarsening 250 / 0.3, window 4, cut 4.  [PENCIL-TABLE] reports the columns' shares.
#   ARM=V3 = FLAGS_ROWFIT_V3: changes 1-3 + 5 (per-guess cold ladders, the a-priori guess at the surrogate mean, the same rungs,
#          coarsening, window and cut) + change 7, the robustness fix (smallest semi-axis >= 0.1 local spacings; the fitted
#          ellipsoid inside the window's ball, its centre's displacement included; a row with no admissible candidate ships its
#          a-priori baseline, nothing is clamped).  Superseded by V4; for the record.
#   MODE=sweep (the default): fits at K = 10 / 25 / 40 from ONE hashed pool, each scored against the same NQC held-out probes
#          (50; hashed 1000..), the fit dump (LGH_FIT_DUMP v6, --big to sync) and the a-priori dump; the sketch fixed at 200
#          (LGA_GLR_CHECK=0).  READ-OUT, against the MAP run's OWN production ladder at the same MAP (R9_mesh/albmap40_newton
#          run.log, the [LGH-LADDER] rungs of its last builds: qcE 0.21-0.25 at 35-45 probes, ~0.33 at 10, 5 held out):
#          (a) robustness -- no rung's qcE blows up, the dump's frames inside their bounds, [PENCIL-REJECT]'s count small;
#          (b) comparable quality -- qcE at 25 / 40 within a few percent of the production ladder's at the same counts;
#          (c) comparable cost -- the fit wall per rung ([PENCIL-FIT]) against ~600 s per rung on 24 nodes (here 16), nnz
#          ~25% lower (the 4-sigma cut).  If (a)-(c) hold, ADOPT.  The dump's rows against the 531 true impulses
#          (I7_impulse/albmap40_map, when it lands) is the finer check, on the laptop.
#   MODE=pcg: one build at K probes (40) with the production adaptive GLR (ceiling 24000) then PCG on a random right-hand
#          side, STEPS iterations (60): the CG count, if wanted later.  Other arms (G, V2, V2FB, V3) exist for the record only.
#   MODE=ladder (2026-10-11, optional smoke): the PRODUCTION probe ladder + table + adaptive GLR (ceiling 24000) + one Newton step
#          from the R9 run's iterate IT (10), CG capped at 20; 16 skx-dev nodes, ~1 h, ~25 SU:  MEMLOG=1 MODE=ladder bash R11_rowfit/run.sh
#   Sizing (the albmap_40 MAP run, 24 nodes): one rung's row fit ~600 s, a probe apply 5.3 s, the GLR of one build
#   1,200-1,700 s, a CG iteration 44 s.  At 16 nodes: sweep ~ 5 (setup) + 12 (90 applies) + 3 x 15 (fits) + 5 min.
#   PARTITION=skx-dev NODES=16 MEMLOG=1 bash R11_rowfit/run.sh        (ARM=, MODE=, K=, NQC=, STEPS=, SEED=, BETA=, OUT=, WALL=, DRY=1)
#   MODE=probe (2026-10-14, the 1e-3 run's DIVERGED_INDEFINITE_PC diagnostic; dev/H1EXP-HANDOFF.md): one PRODUCTION build at the
#          ceiling (ELLMAX 48000) from a sweep run's iterate, then lgh_glr_check_basis on it ([GLR-BASIS]: the kept basis's
#          orthonormality over BCHECK columns (-1 = all), the applied preconditioner along the stiffest kept directions and on
#          random vectors, its symmetry) and ITS (3) production Newton iterations with every preconditioner apply's r'Br
#          printed ([PC-WATCH]).  Needs the diagnostic binary (environment/68-69, the -K worktrees):
#            export LGA_YMIR_REPO=$WORK/ymir-uqice-K LGA_LGH_REPO=$WORK/lgpsf-hessian-K
#            MODE=probe GAMMA=1e-3 IT=78 WALL=03:00:00 bash R11_rowfit/run.sh   (24 nodes, skx; BETA= another bank, OUT=, DRY=1)
#            FULL=1 adds the full-Hessian phase from iteration 1 (a second build at the ceiling; ITS 4; ~3 h); PSEED=<20260805 + IT>
#            replays the run's probe set of that iteration in the first build.
#          The bank: B1_sweep/g<GAMMA>/beta/beta.petsc.it<IT> (the run's per-iteration banks).  16 skx-dev nodes only if the
#          run's node-0 peak x 1.5 fits in 192 GB (mem_node0.txt).
#          DEFL=0|1 (2026-10-15, the fix's A/B; needs the -L binary, environment/70-71): --glr-extend-deflate DEFL (1 = an
#          extension's power pass deflated against the old basis, the new default; 0 = tags G-J) and --glr-check-extend 1
#          (the old x new block of Q^T Q after every rung, "ext" on the [PENCIL-GLRD-ADAPT] lines); [CONFIG] must show
#          glr-extend-deflate=DEFL; the run directory gets _defl<DEFL>.  The A/B driver is R11_rowfit/defl_ab.sh.
#          EIG=0|1|2 (2026-10-18, the eigensolver arm; needs the -N binary for 2, environment/74-76): --glr-eigsolver EIG (2 = ELPA
#          on the near-square grid); the run directory gets _eig<EIG>.  The driver is R11_rowfit/elpa_ab.sh.
#          CAP=0.02 (2026-10-18): the solves at rtol 0.02 (--cg-rtol-init and both stage caps) -- without it a cold restart's
#          solves run at 0.5 (2 CG iterations) whatever --forcing-g0 says, and the flag cannot show; the directory gets _cap0.02.
#          MKLVER=25.1|26.0 (2026-10-17): the same binary under another oneMKL at run time (LD_LIBRARY_PATH after env.sh,
#          self-gated by ldd; MKLLIB=<dir> if the libraries are not at /opt/intel/oneapi/mkl/20<MKLVER>/lib); the run directory
#          gets _mkl<MKLVER>.  The driver is R11_rowfit/mkl_ab.sh (maintainer's notes, not public).
#   SINCE TAG H (2026-10-11): the table is adopted and IS the production block; ARM=V4 (the default) on the tag H binary is the
#   gate's build-only smoke (CAMPAIGN-PLAN wave 0.3): OUT=albmap40map_H bash R11_rowfit/run.sh -> albmap40map_H_sweep_V4/, to
#   reproduce R11's albmap40map_sweep_V4 (qcE 0.448 / 0.286 / 0.210, nnz 345 M, 965,021 fitted / 225,331 fixed rows).
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"; source "$HERE/../common/env.sh"; source "$HERE/../common/flags.sh"
source "$HERE/../common/manifest.sh"; source "$HERE/../common/submit.sh"; source "$HERE/../common/oneshot.sh"; source "$HERE/../common/map.env"
INI=$(lga_ini antarctica_options_real_h1exp_albmap75.ini); POPTS="$(lga_popts "$LGA_RES/common/ini/petsc.neumann_opt_local_tightface_cg")"
# the binary must know the redesign's options (ymir drops every flag after an unknown one) and print their [CONFIG] fields
lga_require_flags pencil-apriori-mean pencil-ladder-per-guess pencil-k-step pencil-tau-assemble pencil-reject-inadmissible "PENCIL-PRIOR" "PENCIL-REJECT" "pencil-k-step=" \
  pencil-ladder-table pencil-ladder-patience "PENCIL-TABLE" "pencil-ladder-table=" pencil-fit-sweep "SPEC-PCG" apriori-dump
# (no lga_map: this run's MAP is the R9 bank below, not map.env's anchor, which does not exist until the tag H sweep's 1e-2 run lands)
G="${GAMMA:-$LGA_ADOPTED_GAMMA}"; ARM="${ARM:-V4}"; MODE="${MODE:-sweep}"
NODES_USER="${NODES:-}"; PART_USER="${PARTITION:-}"       # what the caller passed (MODE=probe has its own defaults)
N="${NODES:-16}"; export PARTITION="${PARTITION:-skx-dev}"
if [ "$MODE" = probe ]; then N="${NODES_USER:-24}"; export PARTITION="${PART_USER:-skx}"; fi   # the ceiling needs 24 nodes; skx-dev is 16 nodes / 2 h
BETA_USER="${BETA:-}"   # what the caller passed (MODE=probe has its own default below)
BETA="${BETA:-$HERE/../R9_mesh/albmap40_newton/beta/beta.petsc}"
[ -f "$BETA" ] || { echo "no albmap_40 MAP bank at $BETA" >&2; exit 1; }
CONN="$ANT/meshes/ymir_albmap_40_noshelves.p8c"
# since tag H FLAGS_PENCIL carries the table, so the record-only arms (G, V2, V2FB, V3) first restate tag G's row-fit values
# and then their own (review D14: without this they would silently run the table); their [CONFIG] lists assert ladder-table=0
TAGG="--pencil-ladder-table 0 --pencil-ladder-per-guess 0 --pencil-apriori-mean 0 --pencil-k-step 0 --pencil-coarsen-above 3000 --pencil-coarsen-eps 0.1 --pencil-tau-window 3.5 --pencil-tau-assemble 0 --pencil-frame-floor 0 --pencil-frame-ceiling 0 --pencil-reject-inadmissible 0"
case "$ARM" in
  G)  AF="$TAGG"; CFG="$CONFIG_ROWFIT_G pencil-ladder-table=0"; TW=3.5;;
  V2) AF="$TAGG $FLAGS_ROWFIT_V2"; CFG="$CONFIG_ROWFIT_V2 pencil-ladder-table=0"; TW=4;;
  V2FB) AF="$TAGG $FLAGS_ROWFIT_V2FB"; CFG="$CONFIG_ROWFIT_V2FB pencil-ladder-table=0"; TW=4;;   # V2 + the frame bounds (the ninth-mesh smoke's finding, 2026-10-09)
  V3) AF="$TAGG $FLAGS_ROWFIT_V3"; CFG="$CONFIG_ROWFIT_V3 pencil-ladder-table=0"; TW=4;;         # V2 + floor 0.1 + displacement-aware containment + REJECT (change 7); superseded
  V4) AF="$FLAGS_ROWFIT_V4"; CFG="$CONFIG_ROWFIT_V4"; TW=4;;         # THE TABLE (change 8) = the production block since tag H
  *) echo "ARM must be G|V2|V2FB|V3|V4" >&2; exit 1;;
esac
D="$HERE/${OUT:-albmap40map}_${MODE}_$ARM"; mkdir -p "$D"
PSEED="${PSEED:-20260805}"   # D6 (wave B, the fit repeats FR): PSEED=<n> for the other seed; BETA=$MAP_BETA (the tag H sweep's 1e-2 bank) for the MAP of record
BASEF="-o $INI --reg-alpha $G --PETSc:file $POPTS --connfile $CONN $FLAGS_PROBLEM --load-beta $BETA --strategy 0 --sfn 0 --full-hessian 0 --pencil-seed $PSEED"
# since tag H (2026-10-11) V4 IS flags.sh's production block, so env.sh's own [CONFIG] check covers it; an older arm (G, V2, V2FB,
# V3) differs from the block and is checked through LGA_CONFIG_EXTRA instead (LGA_ROWFIT_CHECK=0 turns the block's check off)
PRE="export LGA_TAU_WINDOW=$TW LGA_CONFIG_EXTRA='$CFG'"; [ "$ARM" = V4 ] || PRE="$PRE; export LGA_ROWFIT_CHECK=0"
case "$MODE" in
  sweep)
    K="${K:-10,25,40}"; NQC="${NQC:-50}"
    F="$BASEF --optim-maxiter 1 --cg-maxiter 1 --pencil-prec 1 --pencil-dist 1 $FLAGS_PENCIL $AF --pencil-cache 200 --glr-adapt 0 --pencil-fit-sweep $K --pencil-fit-sweep-qc $NQC --pencil-fit-sweep-qc-base 1000 --apriori-dump $D/apriori/ap"
    DONE="\[PENCIL\] iter 0: rc=0"; REP="PENCIL-SWEEP\]|PENCIL-FIT\]|PENCIL-PRIOR\]|PENCIL-REJECT\]|PENCIL-TABLE\]|LGH-FIT-DEBUG\]|PENCIL\] iter|LGH-LADDER"
    PRE="$PRE; export LGA_GLR_CHECK=0 LGH_QC_DEBUG=1; mkdir -p $D/fitdump $D/apriori; export LGH_FIT_DUMP=$D/fitdump/fit"   # LGH_QC_DEBUG: [LGH-FIT-DEBUG] prints the failed-row count and the first failure's message (R11 had 51 failed rows, cause unprinted)
    NOTE="row-fit A/B arm $ARM, sweep K=$K vs $NQC held-out, fit dump + a-priori dump, fixed sketch 200";;
  pcg)
    K="${K:-40}"; STEPS="${STEPS:-60}"; SEED="${SEED:-20260921}"
    SPEC="--spectral pcg --spectral-dir $D --spectral-steps $STEPS --spectral-seed $SEED --spectral-rhs random --spectral-true-res-every 10"
    F="$BASEF --optim-maxiter 1 --cg-maxiter 300 --pencil-prec 1 --pencil-dist 1 --pencil-k $K --pencil-build-gn 1 $FLAGS_PENCIL $AF --glr-ell-max 24000 $SPEC"
    DONE="\[SPEC-PCG\] done"; REP="SPEC-PCG\]|PENCIL-FIT\]|PENCIL-PRIOR\]|PENCIL\] iter|PENCIL-GLRD\]|PENCIL-GLRD-ADAPT\]|LGH-LADDER"
    NOTE="row-fit A/B arm $ARM, one build at K=$K + PCG random rhs, $STEPS iterations, GLR ceiling 24000";;
  ladder)
    # (review D14, 2026-10-11) the PRODUCTION ladder at albmap_40 scale, which neither sweep nor pcg exercises: FLAGS_COMMON's
    # strategy (stage 2 at iteration 0, k0 10, step 15, target 0.25) with the table and the adaptive GLR (ceiling 24000 here:
    # 16 skx-dev nodes; the production 48000 needs 24), ONE Newton step from the R9 run's iterate IT (the MAP itself is converged
    # and would stop before any build), the CG capped at 20 iterations (the ladder and the GLR are the object, not the solve).
    # Read: [LGH-LADDER] rungs (10, 25, 40, ... stopping at qcE <= 0.25), [PENCIL-TABLE], [PENCIL-GLRD-ADAPT], mem_node0.txt.
    IT="${IT:-10}"; LB="$BETA.it$(printf %02d "$IT")"; [ -f "$LB" ] || { echo "no iterate $LB" >&2; exit 1; }
    F="-o $INI --reg-alpha $G --PETSc:file $POPTS --connfile $CONN $FLAGS_COMMON --load-beta $LB --pencil-prec 1 --pencil-dist 1 --sfn 0 --strategy-stage3-relg 1e-1 --pencil-seed $PSEED --optim-maxiter 1 --cg-maxiter 20 --glr-ell-max ${ELLMAX:-24000}"
    DONE="Done optimizing"; REP="LGH-LADDER|LGH-FIT-DEBUG\]|PENCIL-TABLE\]|PENCIL-FIT\]|PENCIL\] iter|PENCIL-GLRD-ADAPT\]|PENCIL-GLRD\]|STRAT\] iter|Gradient norm"
    PRE="$PRE; export LGA_GLR_CHECK=1 LGH_QC_DEBUG=1"
    NOTE="the production ladder (strategy 1, k0 10, step 15, qcE target 0.25) with the table + adaptive GLR (ceiling ${ELLMAX:-24000}) + one Newton step from iterate $IT, CG capped at 20";;
  probe)
    # the 1e-3 INDEFINITE_PC diagnostic (2026-10-14): the diagnostic binary (environment/68-69) must be the one env.sh resolved
    lga_require_flags "GLR-BASIS" "PC-WATCH" pencil-basis-check pencil-pc-watch
    IT="${IT:?MODE=probe needs IT=<the iterate number of the bank, e.g. 67>}"
    BETA="${BETA_USER:-$HERE/../B1_sweep/g$G/beta/beta.petsc}"   # the sweep run's banks (not the R9 default above)
    LB="$BETA.it$(printf %02d "$IT")"; [ -f "$LB" ] || { echo "no iterate $LB" >&2; exit 1; }
    # FULL=1: the full-Hessian phase from the probe's iteration 1 (--strategy-stage3-iter 1; the switch rebuilds, so TWO builds at
    # the ceiling, each with its basis check, then ITS - 1 full-Hessian solves) -- the sweep run's state when it flags; FULL=0
    # (default): the cold restart's Gauss-Newton solves, one build.  PSEED=<run seed + IT> (20260805 + 78 = 20260883) replays the
    # run's probe set of that iteration in the first build (gopts.seed = base ^ (pencil_seed + iter), iter = 0 here).
    FULL="${FULL:-0}"; FF=""; if [ "$FULL" = 1 ]; then FF="--strategy-stage3-iter 1"; ITS="${ITS:-4}"; fi
    ITS="${ITS:-3}"; BCHECK="${BCHECK:--1}"; ELLMAX="${ELLMAX:-48000}"
    F="-o $INI --reg-alpha $G --PETSc:file $POPTS --connfile $CONN $FLAGS_COMMON --load-beta $LB --pencil-prec 1 --pencil-dist 1 --sfn 0 --strategy-stage3-relg 1e-1 $FF --pencil-seed $PSEED --iter-offset $IT --optim-maxiter $ITS --glr-ell-max $ELLMAX --pencil-basis-check $BCHECK --pencil-pc-watch 1"
    DONE="Done optimizing"; REP="GLR-BASIS\]|GLR-DIAG\]|PC-WATCH\]|KSP\] opt solve|STRAT\]|PENCIL-GLRD\]|PENCIL-GLRD-ADAPT\]|PENCIL\] iter|Gradient norm|cost functional|New cg rtol|Forcing gradient norm reference"
    DSFX=""; DNOTE=""; CFGX="$CFG"   # CFGX: the [CONFIG] fields the arms add (asserted at job start through LGA_CONFIG_EXTRA)
    # THE FORCING (2026-10-16): the run normalized its CG forcing by ITS cold-start |g0|; a cold restart from a bank normalizes by
    # the bank's own |g| (rel = 1 -> the stage cap, rtol 0.5: the K / L probes' 2-iteration solves, which could not show the
    # flag).  --forcing-g0 = the run's own "Forcing gradient norm reference" restores the run's tolerances (~2e-2 at iterate
    # 77).  FORCING_G0=<value> overrides; FORCING_G0=0 drops it (the earlier probes' behaviour).
    FG0="${FORCING_G0:-$(grep -m1 "Forcing gradient norm reference" "$HERE/../B1_sweep/g$G/run.log" 2>/dev/null | awk '{print $NF}')}"
    [ -n "$FG0" ] || { echo "no 'Forcing gradient norm reference' in B1_sweep/g$G/run.log: set FORCING_G0=<|g0|> (or 0 to omit)" >&2; exit 1; }
    if [ "$FG0" != 0 ]; then F="$F --forcing-g0 $FG0"; DNOTE="$DNOTE, the run's forcing (g0 $FG0)"; fi
    # THE NEWTON TOLERANCE (2026-10-19, after J1): with --forcing-g0 the loop's convergence test `gradnorm < orignorm * rel_tol`
    # uses the run's |g0| as orignorm, and the probe had the ini's optim-rtol 1e-3 (the run: 1e-5), so a restart near the run's
    # convergence (rel_g ~1e-3 at iterate 77) "converged" after ONE Newton iteration whatever ITS asked (J1: one solve under
    # --optim-maxiter 3).  The run's tolerance keeps the ITS iterations running.  OPTIM_RTOL= overrides.
    F="$F --optim-rtol ${OPTIM_RTOL:-1e-5}"
    if [ -n "${NB:-}" ]; then   # the ScaLAPACK block size of the GLR's T / V (2026-10-16: nb 32 = no rank without a block at 48k on 1152)
      F="$F --glrd-block $NB"; DSFX="$DSFX""_nb$NB"; DNOTE="$DNOTE, ScaLAPACK nb $NB"
    fi
    if [ "${DIAG:-0}" = 1 ]; then   # the -M binary's [GLR-DIAG] (2026-10-16): which factor of U = Q V carries the defect
      lga_require_flags glr-diag-orth GLR-DIAG "lam at the worst columns"
      F="$F --glr-diag-orth 1"; DNOTE="$DNOTE, [GLR-DIAG] (every BCGS2 block, the jitter, V after every pdsyevd)"
    fi
    if [ -n "${CAP:-}" ]; then   # THE SOLVE'S TOLERANCE (2026-10-18, after job 3608512): a cold restart's iteration 0 runs at
      # --cg-rtol-init and the strategy is not consulted (ant_optimize.c: `if (i) ant_strategy_iter (...)`), later iterations at
      # the stage caps times the forcing ratio -- --forcing-g0 restores the ratio's reference but does NOT tighten iteration 0,
      # so every probe so far solved at rtol 0.5 (2 CG iterations) and could not show the flag.  CAP=0.02 makes iteration 0
      # and the caps 0.02, the run's tolerance at iterations 73-77; the run directory gets _cap<CAP>.
      F="$F --cg-rtol-init $CAP --strategy-cap2 $CAP --strategy-cap3 $CAP"; DSFX="$DSFX""_cap$CAP"
      DNOTE="$DNOTE, the solves at rtol $CAP (cg-rtol-init and both stage caps)"
    fi
    if [ -n "${MKLVER:-}" ]; then   # the newer-oneMKL arm (2026-10-17; (maintainer's notes, not public)): the SAME binary run with
      # another oneMKL's ScaLAPACK / BLACS / BLAS (the sonames are stable, the binary has no MKL RPATH).  MKLVER=25.1 or 26.0
      # (Stampede3's modules mkl/25.1, mkl/26.0; their libraries at /opt/intel/oneapi/mkl/20<MKLVER>/lib, MKLLIB=<dir> overrides).
      # The override is applied AFTER env.sh's module chain (which loads mkl/24.0) and BEFORE lga_env_check, so env_check.txt
      # records the libraries the run resolves; the job stops before ibrun unless EVERY libmkl_* line of ldd resolves from the
      # override directory (a mixed MKL -- some layers from 2024.0, some from the newer -- would be worse than either).
      MKLLIB="${MKLLIB:-/opt/intel/oneapi/mkl/20$MKLVER/lib}"
      ENVX="_mkl=\"$MKLLIB\"; _mkl_from=path"
      ENVX="$ENVX; if module swap mkl mkl/$MKLVER >/dev/null 2>&1 && [ -n \"\${TACC_MKL_LIB:-}\" ] && [ -d \"\$TACC_MKL_LIB\" ]; then _mkl=\"\$TACC_MKL_LIB\"; _mkl_from=\"module mkl/$MKLVER\"; fi"
      ENVX="$ENVX; [ -d \"\$_mkl\" ] || { echo \"MKL OVERRIDE FAILED: no directory \$_mkl (MKLVER=$MKLVER); set MKLLIB=<dir>\"; exit 1; }"
      ENVX="$ENVX; export LD_LIBRARY_PATH=\"\$_mkl:\$LD_LIBRARY_PATH\"; export LGA_MKL_OVERRIDE=\"\$_mkl (\$_mkl_from)\""
      ENVX="$ENVX; echo \"MKL override: \$LGA_MKL_OVERRIDE\""
      ENVX="$ENVX; _bad=\$(ldd \"\$BIN\" | grep 'libmkl_' | grep -v \"=> \$_mkl/\"); [ -z \"\$_bad\" ] || { echo \"MKL OVERRIDE FAILED: these MKL libraries do not resolve from \$_mkl:\"; echo \"\$_bad\"; exit 1; }"
      ENVX="$ENVX; echo \"MKL override OK: every libmkl_* resolves from \$_mkl\"; ldd \"\$BIN\" | grep libmkl_scalapack"
      ONESHOT_ENV="$ENVX"; export ONESHOT_ENV
      DSFX="$DSFX""_mkl$MKLVER"; DNOTE="$DNOTE, oneMKL $MKLVER's ScaLAPACK/BLACS/BLAS at run time ($MKLLIB, or the module's TACC_MKL_LIB), self-gated by ldd"
    fi
    if [ -n "${DEFL:-}" ]; then   # the extension fix's A/B (2026-10-15): the -L binary, both knobs, the arm asserted in [CONFIG]
      case "$DEFL" in 0|1) ;; *) echo "DEFL must be 0 or 1" >&2; exit 1;; esac
      lga_require_flags glr-extend-deflate glr-check-extend "Q_old^T Q_new"
      F="$F --glr-extend-deflate $DEFL --glr-check-extend 1"
      CFGX="$CFGX glr-extend-deflate=$DEFL"; PRE="$PRE; export LGA_CONFIG_EXTRA='$CFGX'"
      DSFX="$DSFX""_defl$DEFL"; DNOTE="$DNOTE, extension deflation $DEFL (1 = the fix), the old x new block of Q^T Q after every rung"
    fi
    if [ -n "${EIG:-}" ]; then   # THE EIGENSOLVER ARM (2026-10-18): --glr-eigsolver EIG for the GLR's T = sym(Q^T F Q): 0 = pdsyevd
      # (the vendor's; production), 1 = pdsyev (the classic ScaLAPACK path, an A/B control), 2 = ELPA (the -N binary, environment/
      # 74-76; lgpsf-hessian eigsolver 2 on the near-square grid, --glrd-grid2d -1).  The arm is asserted in [CONFIG] at job
      # start; the run directory gets _eig<EIG>.  The ELPA arm needs a power-of-two nb (64, production's).
      case "$EIG" in 0|1|2) ;; *) echo "EIG must be 0, 1 or 2" >&2; exit 1;; esac
      lga_require_flags glr-eigsolver "glr-eigsolver="
      [ "$EIG" = 2 ] && lga_require_flags elpa_eigenvectors
      F="$F --glr-eigsolver $EIG"
      CFGX="$CFGX glr-eigsolver=$EIG"; PRE="$PRE; export LGA_CONFIG_EXTRA='$CFGX'"
      DSFX="$DSFX""_eig$EIG"; DNOTE="$DNOTE, eigensolver $EIG (0 pdsyevd, 1 pdsyev, 2 ELPA on the near-square grid)"
    fi
    D="$HERE/${OUT:-g${G}_it$IT}_probe_$ARM$DSFX"; mkdir -p "$D"
    NOTE="the 1e-3 INDEFINITE_PC diagnostic: production build(s) at the ceiling $ELLMAX from iterate $IT of the gamma $G sweep run (FULL=$FULL: 1 = the full-Hessian phase from iteration 1, a second build), lgh_glr_check_basis over $BCHECK columns (-1 = all), $ITS Newton iterations with [PC-WATCH]$DNOTE";;
  *) echo "MODE must be sweep|pcg|ladder|probe" >&2; exit 1;;
esac
MANIFEST_INPUTS=("$INI" "$POPTS" "$CONN" "$BETA"); MANIFEST_NOTES=("$NOTE; gamma $G, $N nodes, $PARTITION, probe seed $PSEED" "MAP: $BETA")
ONESHOT_PRE="$PRE" oneshot_job "$D" "R11-$MODE-$ARM" $N "${WALL:-02:00:00}" "$G" 1 "$F" "$DONE" "$REP"
