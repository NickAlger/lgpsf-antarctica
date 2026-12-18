#!/bin/bash
#SBATCH -J R3-g1e-2-s1
#SBATCH -p skx
#SBATCH -N 24
#SBATCH -n 1152
#SBATCH -t 48:00:00
#SBATCH -A <allocation>
#SBATCH -o /dev/null
#SBATCH -e /dev/null

_o="$WORK/lgpsf-antarctica/results_h1exp/R3_reg_baseline/g1e-2/seg1/slurm_${SLURM_JOB_ID}.out"; _e="$WORK/lgpsf-antarctica/results_h1exp/R3_reg_baseline/g1e-2/seg1/slurm_${SLURM_JOB_ID}.err"
_n=0; until ( : >> "$_o" ) 2>/dev/null; do _n=$((_n+1)); [ $_n -ge 60 ] && exit 97; sleep 10; done
exec >> "$_o" 2>> "$_e"
[ $_n -gt 0 ] && echo "note: the log directory was not writable for $((_n*10)) s at job start (self-opened logs)"

export LGA_YMIR_REPO="$WORK/ymir-uqice-tagL" LGA_LGH_REPO="$WORK/lgpsf-hessian-tagK"
source "$WORK/lgpsf-antarctica/results_h1exp/common/env.sh"
export OMP_NUM_THREADS=1 MKL_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1
lga_env_check "$WORK/lgpsf-antarctica/results_h1exp/R3_reg_baseline/g1e-2/seg1" || exit 1
gv=$(head -1 "$WORK/lgpsf-antarctica/results_h1exp/G0_gate/verdict.txt" 2>/dev/null | awk '{print $1}')
gsha=$(grep -m1 -o 'binary sha256 [0-9a-f]*' "$WORK/lgpsf-antarctica/results_h1exp/G0_gate/verdict.txt" 2>/dev/null | awk '{print $3}'); msha=$(sha256sum "$WORK/ymir-uqice-tagL/arch-selfbuilt-petsc/example/antarctica/.libs/ant_map_solve" | cut -c1-64)
case "$gv" in
  PASS) if [ -z "$gsha" ] || [ "$gsha" != "$msha" ]; then
          { echo "GATE PASS IS NOT THIS BINARY'S (gate ${gsha:-no sha256 recorded: a verdict from before 2026-10-11}, this job $msha) -- not running ($(date -u +%Y-%m-%dT%H:%M:%SZ))"; cat "$WORK/lgpsf-antarctica/results_h1exp/G0_gate/verdict.txt"; } | tee "$WORK/lgpsf-antarctica/results_h1exp/R3_reg_baseline/g1e-2/seg1/gate_status.txt"; exit 3
        fi
        echo "gate PASS ($(head -1 "$WORK/lgpsf-antarctica/results_h1exp/G0_gate/verdict.txt"); binary $gsha)" | tee "$WORK/lgpsf-antarctica/results_h1exp/R3_reg_baseline/g1e-2/seg1/gate_status.txt";;
  FAIL) { echo "GATE FAILED -- not running ($(date -u +%Y-%m-%dT%H:%M:%SZ)):"; cat "$WORK/lgpsf-antarctica/results_h1exp/G0_gate/verdict.txt"; } | tee "$WORK/lgpsf-antarctica/results_h1exp/R3_reg_baseline/g1e-2/seg1/gate_status.txt"; exit 3;;
  *)    echo "gate PENDING (${gv:-no verdict file}) -- running anyway (WAVES-PLAN self-gating)" | tee "$WORK/lgpsf-antarctica/results_h1exp/R3_reg_baseline/g1e-2/seg1/gate_status.txt";;
esac
cd "$WORK/ymir-uqice-tagL/arch-selfbuilt-petsc/example/antarctica" && mkdir -p data
echo "libmetis resolves to:"; ldd ./.libs/ant_map_solve | grep -E "libmetis|libparmetis" || true

while :; do echo "$(date +%s) $(free -m | awk '/^Mem:/{print $3}')"; sleep 30; done > "$WORK/lgpsf-antarctica/results_h1exp/R3_reg_baseline/g1e-2/seg1/mem_node0.txt" &
ibrun -n 1152 ./ant_map_solve --save-beta $WORK/lgpsf-antarctica/results_h1exp/R3_reg_baseline/g1e-2/seg1/beta/beta.petsc --save-beta-iters 1 -o $WORK/lgpsf-antarctica/results_h1exp/common/ini/antarctica_options_real_h1exp_albmap75_tacc.ini --reg-alpha 1e-2 --PETSc:file $WORK/lgpsf-antarctica/results_h1exp/common/ini/petsc.neumann_opt_local_tightface_cg_logview_memview --connfile $WORK/ymir-uqice-tagL/example/antarctica/meshes/ymir_albmap_40_noshelves.p8c --lbfgs 0 --full-hessian 0 --strategy 1 --strategy-qc2 0.25 --strategy-qc3 0.25 --strategy-drift 1e9 --strategy-step 0.03 --strategy-cap2 0.5 --strategy-cap3 0.5 --forcing quadratic --forcing-power 0.5 --strategy-stage2-iter 0 --strategy-stage3-iter -1 --cg-maxiter 300 --optim-maxiter 250 --outer-cg 1 --outer-cg-norm 1 --rebuild-rule 1 --armijo-max-it 30 --pencil-engine 1 --pencil-cache 8000 --pencil-zsolve 4 --pencil-threads 1 --pencil-build-gn 1 --pencil-ell-max-km 50 --pencil-wedge-ellmax 10 --pencil-tau-window 4 --pencil-tau-assemble 4 --pencil-coarsen-above 250 --pencil-coarsen-eps 0.3 --pencil-k-step 15 --pencil-ladder-table 1 --pencil-apriori-mean 1 --pencil-frame-floor 0.3 --pencil-frame-ceiling 0 --pencil-balance 0.1 --apriori-method surrogate --apriori-kernel hessian --apriori-coef 2 --apriori-calib 1 --apriori-ratio 1 --apriori-fallback isotropic --zsolve-cheb-rtol 1e-2 --zsolve-hierarchy auto --zsolve-hypre-strong 0.1 --pencil-qc-fail 1 --pencil-chol-shared 2 --glr-adapt 1 --glr-rho 0.7 --glr-ell-max 48000 --glr-ell0 4000 --glr-growth 2.0 --glr-fixed-ladder 1 --glr-matvec-block 1 --glr-matvec-tile 256 --glr-balance 0 --pencil-prec 0 --pencil-engine 0 --strategy-cg-budget 0 --sfn 0 --strategy-stage3-relg 1e-1 --optim-rtol 1e-5 --optim-maxiter 250 $EXTRA_RUNTIME > "$WORK/lgpsf-antarctica/results_h1exp/R3_reg_baseline/g1e-2/seg1/run.log" 2>&1 &
pid=$!
# watcher: cancel the job at the first [CONFIG] / delta_eff mismatch instead of running on
while kill -0 $pid 2>/dev/null; do
  lga_check_config "$WORK/lgpsf-antarctica/results_h1exp/R3_reg_baseline/g1e-2/seg1/run.log" 1e-2 0 > "$WORK/lgpsf-antarctica/results_h1exp/R3_reg_baseline/g1e-2/seg1/config_check.txt" 2>&1; rc=$?
  [ $rc = 0 ] && break
  if [ $rc = 1 ]; then cat "$WORK/lgpsf-antarctica/results_h1exp/R3_reg_baseline/g1e-2/seg1/config_check.txt"; echo "CONFIG MISMATCH -- cancelling job $SLURM_JOB_ID"; scancel "$SLURM_JOB_ID"; exit 1; fi
  sleep 30
done
wait $pid; prc=$?
echo "--- the run's exit code: $prc (tag K: 0 converged or the Newton cap, 3 the line search found no acceptable step; earlier binaries exited 1 at teardown)"
echo "--- last lines of the run:"; grep -h "Optimization cost functional\|Gradient norm:\|optimization done\|\[STRAT\] iter\|\[PHASE\] iter\|\[STAGE\]\|\[NEWTON\] status" "$WORK/lgpsf-antarctica/results_h1exp/R3_reg_baseline/g1e-2/seg1/run.log" | tail -12
# the configuration check again on the whole log (a run can end before the watcher sees it)
lga_check_config "$WORK/lgpsf-antarctica/results_h1exp/R3_reg_baseline/g1e-2/seg1/run.log" 1e-2 0 > "$WORK/lgpsf-antarctica/results_h1exp/R3_reg_baseline/g1e-2/seg1/config_check.txt" 2>&1; rc=$?; cat "$WORK/lgpsf-antarctica/results_h1exp/R3_reg_baseline/g1e-2/seg1/config_check.txt"
[ $rc = 0 ] || { echo "CONFIG CHECK FAILED (rc $rc: 1 mismatch, 2 line missing)"; tail -40 "$WORK/lgpsf-antarctica/results_h1exp/R3_reg_baseline/g1e-2/seg1/run.log"; exit 1; }
# the success signal: "Done optimizing" (every finished run prints it) and, since tag K, no failed line search
grep -q "Done optimizing" "$WORK/lgpsf-antarctica/results_h1exp/R3_reg_baseline/g1e-2/seg1/run.log" || { echo "NO 'Done optimizing' in run.log -- the run did not finish (walltime, crash, or bad input)"; tail -40 "$WORK/lgpsf-antarctica/results_h1exp/R3_reg_baseline/g1e-2/seg1/run.log"; exit 1; }
if grep -q "\[NEWTON\] status: FAILED" "$WORK/lgpsf-antarctica/results_h1exp/R3_reg_baseline/g1e-2/seg1/run.log"; then
  grep -h "\[NEWTON\] status\|no acceptable step" "$WORK/lgpsf-antarctica/results_h1exp/R3_reg_baseline/g1e-2/seg1/run.log"
  echo "LINE SEARCH FAILED -- the run stopped at its last accepted iterate (in the beta bank), not at a converged MAP"; exit 3
fi
