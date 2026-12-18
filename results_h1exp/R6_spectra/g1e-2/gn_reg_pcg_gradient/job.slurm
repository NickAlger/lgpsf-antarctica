#!/bin/bash
#SBATCH -J R6-g1e-2-gn_reg_pcg_gradient
#SBATCH -p skx
#SBATCH -N 24
#SBATCH -n 1152
#SBATCH -t 12:00:00
#SBATCH -A <allocation>
#SBATCH -o /dev/null
#SBATCH -e /dev/null

_o="$WORK/lgpsf-antarctica/results_h1exp/R6_spectra/g1e-2/gn_reg_pcg_gradient/slurm_${SLURM_JOB_ID}.out"; _e="$WORK/lgpsf-antarctica/results_h1exp/R6_spectra/g1e-2/gn_reg_pcg_gradient/slurm_${SLURM_JOB_ID}.err"
_n=0; until ( : >> "$_o" ) 2>/dev/null; do _n=$((_n+1)); [ $_n -ge 60 ] && exit 97; sleep 10; done
exec >> "$_o" 2>> "$_e"
[ $_n -gt 0 ] && echo "note: the log directory was not writable for $((_n*10)) s at job start (self-opened logs)"

export LGA_YMIR_REPO="$WORK/ymir-uqice-tagL" LGA_LGH_REPO="$WORK/lgpsf-hessian-tagK"
source "$WORK/lgpsf-antarctica/results_h1exp/common/env.sh"
export OMP_NUM_THREADS=1 MKL_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1
RS=""
if [ "1" = 0 ]; then
  [ -f "$WORK/lgpsf-antarctica/results_h1exp/R6_spectra/g1e-2/gn_reg_pcg_gradient/state.txt" ] || { echo "restart requested but $WORK/lgpsf-antarctica/results_h1exp/R6_spectra/g1e-2/gn_reg_pcg_gradient/state.txt does not exist"; exit 1; }
  if [ "0" = 1 ]; then
    n=$(grep -c "\[SPEC\] done" "$WORK/lgpsf-antarctica/results_h1exp/R6_spectra/g1e-2/gn_reg_pcg_gradient/run.log" 2>/dev/null || true)
    [ "${n:-0}" -gt 0 ] && { echo "an earlier segment finished (\[SPEC\] done): nothing to do"; exit 0; }
  fi
  k=$(awk '$1=="k"{print $2}' "$WORK/lgpsf-antarctica/results_h1exp/R6_spectra/g1e-2/gn_reg_pcg_gradient/state.txt")
  [ -n "$k" ] && [ "$k" -ge 300 ] && { echo "state.txt at k=$k >= K=300: nothing to do (raise K to extend)"; exit 0; }
  RS="--spectral-restart $WORK/lgpsf-antarctica/results_h1exp/R6_spectra/g1e-2/gn_reg_pcg_gradient"
fi
lga_env_check "$WORK/lgpsf-antarctica/results_h1exp/R6_spectra/g1e-2/gn_reg_pcg_gradient" || exit 1

cd "$WORK/ymir-uqice-tagL/arch-selfbuilt-petsc/example/antarctica" && mkdir -p data
LOG="$WORK/lgpsf-antarctica/results_h1exp/R6_spectra/g1e-2/gn_reg_pcg_gradient/run.log.$SLURM_JOB_ID"
# lga_launch (env.sh, 2026-10-28): retries a launch that hits a start-up I/O error, gives up (the job cancels itself) when no
# [CONFIG] has appeared 20 min after the first attempt, then the configuration watcher on THIS segment's log
lga_launch "$LOG" 1e-2 0 "$WORK/lgpsf-antarctica/results_h1exp/R6_spectra/g1e-2/gn_reg_pcg_gradient/config_check.txt" "$WORK/lgpsf-antarctica/results_h1exp/R6_spectra/g1e-2/gn_reg_pcg_gradient/run.log" ibrun -n 1152 ./ant_map_solve -o $WORK/lgpsf-antarctica/results_h1exp/common/ini/antarctica_options_real_h1exp_albmap75_tacc.ini --reg-alpha 1e-2 --PETSc:file $WORK/lgpsf-antarctica/results_h1exp/common/ini/petsc.neumann_opt_local_tightface_cg --connfile $WORK/ymir-uqice-tagL/example/antarctica/meshes/ymir_albmap_40_noshelves.p8c --lbfgs 0 --full-hessian 0 --load-beta $WORK/lgpsf-antarctica/results_h1exp/B1_sweep/g1e-2/beta/beta.petsc.it21 --optim-maxiter 1 --cg-maxiter 300 --strategy 0 --sfn 0 --full-hessian 0 --pencil-prec 0 --pencil-engine 0 --spectral pcg --spectral-dir $WORK/lgpsf-antarctica/results_h1exp/R6_spectra/g1e-2/gn_reg_pcg_gradient --spectral-steps 300 --spectral-seed 20260921 --spectral-ckpt 100 --spectral-rhs gradient --spectral-true-res-every 25  $RS || true
cat "$LOG" >> "$WORK/lgpsf-antarctica/results_h1exp/R6_spectra/g1e-2/gn_reg_pcg_gradient/run.log"
grep -h "SPEC-\|\[SPEC\]\|\[PHASE\]\|\[PENCIL\] iter\|\[PENCIL-GLRD\]" "$LOG" | tail -12
# the configuration check again on this segment's whole log
lga_check_config "$LOG" 1e-2 0 > "$WORK/lgpsf-antarctica/results_h1exp/R6_spectra/g1e-2/gn_reg_pcg_gradient/config_check.txt" 2>&1; rc=$?; cat "$WORK/lgpsf-antarctica/results_h1exp/R6_spectra/g1e-2/gn_reg_pcg_gradient/config_check.txt"
[ $rc = 0 ] || { echo "CONFIG CHECK FAILED (rc $rc: 1 mismatch, 2 line missing)"; tail -40 "$LOG"; exit 1; }
grep -q "\[SPEC\] done" "$LOG" || { echo "no '[SPEC] done' in $LOG: the driver did not finish (walltime? the next segment / RESTART=1 resumes from the checkpoint)"; tail -40 "$LOG"; exit 1; }
