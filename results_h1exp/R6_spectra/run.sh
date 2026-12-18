#!/bin/bash
# R6 / R7 / R8 -- the spectral study (F7, T4) in the H1EXP configuration, on tag C
# (dev/SPECTRAL-PLAN.md v3, 2026-09-25, section 6 item 11).  A copy of results/R6_spectra/run.sh
# (frozen) adapted: gamma via --reg-alpha on the command line (the ini is not rewritten), the
# MAP from results_h1exp (BETA, required), no K in the directory name (extensions resume in
# place), --spectral-inc-rtol for the kappa runs, --pencil-zsolve 4, success by `[SPEC] done`,
# the h1exp in-job checks (lga_env_check, lga_check_config) on each SEGMENT's own log, and no
# SLQ mode (biased counts; the driver aborts it).
#
# One job = one (Hessian, preconditioner, gamma, mode).  Run on the LOGIN node (Nick submits):
#   PAIR=gn_lg55  GAMMA=<g> BETA=<map> bash run.sh                     T4 kappa run (R6b / R6a column)
#   PAIR=gn_reg   GAMMA=<g> BETA=<map> bash run.sh                     T4 REG entry (stops by the rule)
#   PAIR=gn_lg55  GAMMA=<g> BETA=<map> INC_RTOL=tight K=400 bash run.sh    R6a (type-2 curve, tight)
#   PAIR=full_reg GAMMA=<g> BETA=<map> INC_RTOL=tight K=400 bash run.sh   R7
#       (D7, revised 2026-10-28: every type-2 run, REG too, has a fixed K = 400 and F7 draws its converged Ritz values;
#        no extension.  It was the 300 / 500 largest deviations, extendable, and K 8000 in chained segments for REG.
#        waveD.sh's part `spectra` submits these.)
#   BETA=<map> bash table.sh          T4: every (pair, gamma) at ONE MAP (2026-10-05)
#   PAIR=gn_lg55  GAMMA=<g> BETA=<map> MODE=pcg K=300 bash run.sh      R8 (random b; always tight)
#   PAIR=gn_lg55  GAMMA=<g> BETA=<iterate> MODE=pcg K=300 RHS=gradient bash run.sh   R8 physical curve
#                 (BETA = the anchor run's first full-Hessian iterate, loaded as the point; not the MAP)
#   DRY=1 ...     write manifest.md / body.sh / job.slurm, no sbatch
#
#   PAIR=<gn|full>_<reg|lgN>   H = GN or full (--full-hessian); Htilde = the
#          regularization (REG; the driver inverts it by the exact CHOLMOD factor, SPECTRAL-PLAN
#          3.2) or the pencil at exactly N probes (--pencil-k N --strategy 0, ladder off),
#          ALWAYS built from the GN Hessian (--pencil-build-gn 1; the flag block's adaptive sketch,
#          ceiling 48000: ~23,000 columns at gamma 1e-2 -- the "sketch 8000" of earlier versions of this
#          header was the old configuration's), CHOLMOD Z-solves
#          (--pencil-zsolve 4, required by the driver for spectral runs, 3.3)
#   GAMMA  the H1 weight (required; passed as --reg-alpha, checked against [CONFIG])
#   BETA   the field the Hessian is evaluated at (required).  Since 2026-10-05 (Nick) it is the ANCHOR MAP
#          for EVERY run, whatever GAMMA is: $LGA_RES/B1_sweep/g1e-2/beta/beta.petsc (common/map.env's
#          MAP_BETA).  T4 varies the regularization weight at that one field; it no longer takes each
#          gamma's own sweep MAP, and the adopted gamma's MAP is the sweep's run, not the median repeat.
#   MODE   lanczos (default) | pcg.  slq is refused.
#   K      the cap: Lanczos steps (the driver stops earlier by the rule, 3.4) or PCG iterations
#          (default 200); CKPT 100; SEED 20260921
#   INC_RTOL  lanczos only: the incremental-solve tolerance of the Lanczos applies,
#          --spectral-inc-rtol (default 1e-4: the T4 kappa runs, section 4).  INC_RTOL=tight
#          omits the flag (the ini's 1e-11) and passes --spectral-stop-rule 0 (run to K, not
#          to the kappa rule): R6a and R7.  pcg never gets it (R8 is tight;
#          the driver refuses it there).  The tight check (3.4) always runs at the ini's 1e-11.
#   NODES  default 24 (albmap_40, every pair; 2026-10-26)
#   MEMLOG=1    sample the head node's used memory every 30 s into <dir>/mem_node0.txt
#   SEGMENTS=n  submit n chained 48 h jobs; segments 2..n restart from the checkpoint
#          (--spectral-restart) and exit at once if an earlier segment already finished
#   RESTART=1   resume / EXTEND a single job from the directory's checkpoint (raise K)
#   FORCE=1     overwrite a directory that already has a run (fresh start)
#   SKIP_SUBMITTED=1  skip such a directory instead (resume a partly submitted wave)
# The pair's directory: g<GAMMA>/<PAIR>_<MODE>[_<RHS>|_tight]/ (_tight: INC_RTOL=tight) with run.log.<jobid> (one per segment,
# what the checks and tools/spectra.py read), run.log (all segments appended), T.txt, state.txt,
# the basis chunks (*.petsc, not committed), env_check.txt, config_check.txt, manifest.md
# (earlier segments' manifests kept as manifest.<UTC time>.md).
# Post-processing: tools/spectra.py kappa <dir> (T4), ritz <dir> (F7 type 2), pcg <log> (type 1).
set -e
PAIR="${PAIR:?set PAIR=<gn|full>_<reg|lgN> (N = 10, 25, 55, 100 in the paper)}"; MODE="${MODE:-lanczos}"
GAMMA="${GAMMA:?set GAMMA=<the H1 weight>}"
BETA="${BETA:?set BETA=<the converged MAP at gamma $GAMMA> -- from R2 (adopted gamma) or the H1EXP sweep (see the header)}"
K="${K:-200}"; CKPT="${CKPT:-100}"; SEED="${SEED:-20260921}"; INC_RTOL="${INC_RTOL:-1e-4}"
# nodes (2026-10-26, tag K on albmap_40): 24 for every pair, the production node count (the albmap_75 defaults were 4 / 8)
DEFNODES=24
NODES="${NODES:-$DEFNODES}"; RANKS=$((48 * NODES)); WALL="${WALL:-48:00:00}"; RHS="${RHS:-random}"
TRUE_EVERY="${TRUE_EVERY:-25}"; SEGMENTS="${SEGMENTS:-1}"; RESTART="${RESTART:-0}"
HERE="$(cd "$(dirname "$0")" && pwd)"; source "$HERE/../common/env.sh"; source "$HERE/../common/flags.sh"
source "$HERE/../common/manifest.sh"; source "$HERE/../common/submit.sh"
lga_require_flags '\[CONFIG\] beta-type' delta_eff spectral-restart spectral-inc-rtol spectral-stop-rule "SPEC-CERT" \
  "SPEC-LANCZOS" "SPEC-PCG" pencil-build-gn pencil-zsolve
awk -v g="$GAMMA" 'BEGIN{exit !(g+0 > 0)}' || { echo "GAMMA '$GAMMA' is not a positive number" >&2; exit 1; }
[ -f "$BETA" ] || { echo "no MAP at $BETA" >&2; exit 1; }
H="${PAIR%%_*}"; PC="${PAIR#*_}"
case "$H" in gn) FH=0;; full) FH=1;; *) echo "PAIR must start with gn_ or full_" >&2; exit 1;; esac
case "$PC" in
  reg) PP=0; PCFLAGS="--pencil-prec 0 --pencil-engine 0";;
  lg[1-9]*) [[ "${PC#lg}" =~ ^[0-9]+$ ]] || { echo "PAIR's preconditioner must be reg|lgN" >&2; exit 1; }
     PP=1; PCFLAGS="--pencil-prec 1 --pencil-k ${PC#lg} --pencil-build-gn 1 $FLAGS_PENCIL --pencil-zsolve 4";;
  *) echo "PAIR's preconditioner must be reg|lgN (N the probe count: 10, 25, 55, 100 in the paper)" >&2; exit 1;;
esac
case "$MODE" in
  lanczos|pcg) ;;
  slq) echo "MODE=slq is removed: the SLQ counts are biased (dev/SPECTRAL-PLAN.md sections 2, 10)" >&2; exit 1;;
  *) echo "MODE must be lanczos|pcg" >&2; exit 1;;
esac
TOLFLAG=""; TOLNOTE="ini inc-rtol (tight, 1e-11)"
if [ "$MODE" = lanczos ] && [ "$INC_RTOL" != tight ]; then
  awk -v r="$INC_RTOL" 'BEGIN{exit !(r+0 > 0)}' || { echo "INC_RTOL '$INC_RTOL' is neither a positive number nor 'tight'" >&2; exit 1; }
  TOLFLAG="--spectral-inc-rtol $INC_RTOL"; TOLNOTE="--spectral-inc-rtol $INC_RTOL"
fi
# the tight Lanczos runs are the type-2 curves: they run to K, not to the kappa stopping rule
[ "$MODE" = lanczos ] && [ "$INC_RTOL" = tight ] && { TOLFLAG="--spectral-stop-rule 0"; TOLNOTE="$TOLNOTE, --spectral-stop-rule 0 (runs to K)"; }
INI=$(lga_ini antarctica_options_real_h1exp_albmap75.ini)
# the production mesh albmap_40 (2026-10-26): the ini names albmap_75, so every run must pass --connfile
CONN="$ANT/meshes/ymir_albmap_40_noshelves.p8c"; [ -f "$CONN" ] || { echo "no mesh $CONN" >&2; exit 1; }
TAG="${PAIR}_${MODE}"; [ "$MODE" = pcg ] && TAG="${TAG}_${RHS}"
# the tight type-2 runs (R6a / R7) live beside the loose kappa run of the same pair (2026-09-26:
# every T4 column comes from the loose runs, so both exist at the adopted gamma)
[ "$MODE" = lanczos ] && [ "$INC_RTOL" = tight ] && TAG="${TAG}_tight"
D="$HERE/g$GAMMA/$TAG"
FRESH=1; [ "$RESTART" = 1 ] && FRESH=0
if [ "$FRESH" = 1 ] && { [ -f "$D/state.txt" ] || grep -q "^job [0-9]* submitted" "$D/manifest.md" 2>/dev/null; } && [ "${FORCE:-0}" != 1 ]; then
  [ "${SKIP_SUBMITTED:-0}" = 1 ] && { echo "skip (already has a run): $D"; exit 0; }
  echo "$D already has a run (state.txt or a submitted job): RESTART=1 to extend it, FORCE=1 to start over, SKIP_SUBMITTED=1 to skip" >&2; exit 1
fi
mkdir -p "$D"
[ -f "$D/manifest.md" ] && mv "$D/manifest.md" "$D/manifest.$(date -u +%Y%m%dT%H%M%SZ).md"
POPTS="$(lga_popts "$LGA_RES/common/ini/petsc.neumann_opt_local_tightface_cg")"
SPEC="--spectral $MODE --spectral-dir $D --spectral-steps $K --spectral-seed $SEED --spectral-ckpt $CKPT --spectral-rhs $RHS --spectral-true-res-every $TRUE_EVERY $TOLFLAG"
FLAGS="-o $INI --reg-alpha $GAMMA --PETSc:file $POPTS --connfile $CONN $FLAGS_PROBLEM --load-beta $BETA --optim-maxiter 1 --cg-maxiter 300 --strategy 0 --sfn 0 --full-hessian $FH $PCFLAGS $SPEC"
RSFLAG=""; RSNOTE=""; [ "$FRESH" = 0 ] && { RSFLAG=" --spectral-restart $D"; RSNOTE=", RESTART (extension in place)"; }
MANIFEST_INPUTS=("$INI" "$POPTS" "$CONN" "$BETA"); MANIFEST_GAMMA="$GAMMA"
MANIFEST_NOTES=("pair $PAIR (full_hessian $FH, $PC), mode $MODE, cap K $K, gamma $GAMMA, seed $SEED, ckpt $CKPT, rhs $RHS, $TOLNOTE, segments $SEGMENTS$RSNOTE"
                "MAP: $BETA")
# `[SPEC] done` lines already in run.log at submit time: a chained segment exits at once if a
# later one appears (an earlier segment finished, by the stopping rule or at K)
NDONE0=$(grep -c "\[SPEC\] done" "$D/run.log" 2>/dev/null || true); NDONE0=${NDONE0:-0}
body () {   # $1 = 1 fresh start, 0 restart; $2 = 1 chained segment (skip if already done)
  local fresh="$1" chained="$2"
  # MEMLOG=1 (2026-10-05): sample the head node's used memory every 30 s into <dir>/mem_node0.txt
  local memlog=""; [ "${MEMLOG:-0}" = 1 ] && memlog="while :; do echo \"\$(date +%s) \$(free -m | awk '/^Mem:/{print \$3}')\"; sleep 30; done > \"$D/mem_node0.txt\" &"
  cat > "$D/body.sh" <<BODY
export LGA_YMIR_REPO="$YMIR_REPO" LGA_LGH_REPO="$LGH_REPO"
source "$LGA_RES/common/env.sh"
export OMP_NUM_THREADS=1 MKL_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1
RS=""
if [ "$fresh" = 0 ]; then
  [ -f "$D/state.txt" ] || { echo "restart requested but $D/state.txt does not exist"; exit 1; }
  if [ "$chained" = 1 ]; then
    n=\$(grep -c "\\[SPEC\\] done" "$D/run.log" 2>/dev/null || true)
    [ "\${n:-0}" -gt $NDONE0 ] && { echo "an earlier segment finished (\\[SPEC\\] done): nothing to do"; exit 0; }
  fi
  k=\$(awk '\$1=="k"{print \$2}' "$D/state.txt")
  [ -n "\$k" ] && [ "\$k" -ge $K ] && { echo "state.txt at k=\$k >= K=$K: nothing to do (raise K to extend)"; exit 0; }
  RS="--spectral-restart $D"
fi
lga_env_check "$D" || exit 1
$memlog
cd "$BUILD_DIR/example/antarctica" && mkdir -p data
LOG="$D/run.log.\$SLURM_JOB_ID"
# lga_launch (env.sh, 2026-10-28): retries a launch that hits a start-up I/O error, gives up (the job cancels itself) when no
# [CONFIG] has appeared 20 min after the first attempt, then the configuration watcher on THIS segment's log
lga_launch "\$LOG" $GAMMA $PP "$D/config_check.txt" "$D/run.log" ibrun -n $RANKS ./ant_map_solve $FLAGS \$RS || true
cat "\$LOG" >> "$D/run.log"
grep -h "SPEC-\|\[SPEC\]\|\[PHASE\]\|\[PENCIL\] iter\|\[PENCIL-GLRD\]" "\$LOG" | tail -12
# the configuration check again on this segment's whole log
lga_check_config "\$LOG" $GAMMA $PP > "$D/config_check.txt" 2>&1; rc=\$?; cat "$D/config_check.txt"
[ \$rc = 0 ] || { echo "CONFIG CHECK FAILED (rc \$rc: 1 mismatch, 2 line missing)"; tail -40 "\$LOG"; exit 1; }
grep -q "\\[SPEC\\] done" "\$LOG" || { echo "no '[SPEC] done' in \$LOG: the driver did not finish (walltime? the next segment / RESTART=1 resumes from the checkpoint)"; tail -40 "\$LOG"; exit 1; }
BODY
}
if [ "$SEGMENTS" -gt 1 ]; then
  body "$FRESH" 0
  write_manifest "$D" $NODES $RANKS "$WALL" "ibrun -n $RANKS ./ant_map_solve $FLAGS$RSFLAG   (segment 1 of $SEGMENTS)"
  unset SBATCH_DEP; submit_job "$D" $NODES $RANKS "$WALL" "R6-g$GAMMA-$TAG-s1" "$D/body.sh"; prev="$LGA_LAST_JOB"
  for s in $(seq 2 $SEGMENTS); do
    body 0 1
    if [ -n "$prev" ]; then export SBATCH_DEP="afterany:$prev"; else unset SBATCH_DEP; fi   # DRY: no job id
    submit_job "$D" $NODES $RANKS "$WALL" "R6-g$GAMMA-$TAG-s$s" "$D/body.sh"; prev="$LGA_LAST_JOB"
  done
  unset SBATCH_DEP
else
  body "$FRESH" 0
  write_manifest "$D" $NODES $RANKS "$WALL" "ibrun -n $RANKS ./ant_map_solve $FLAGS$RSFLAG"
  submit_job "$D" $NODES $RANKS "$WALL" "R6-g$GAMMA-$TAG" "$D/body.sh"
fi
