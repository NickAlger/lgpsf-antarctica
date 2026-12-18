#!/bin/bash
#SBATCH -J R9-albmap150-sweep
#SBATCH -p skx
#SBATCH -N 3
#SBATCH -n 144
#SBATCH -t 08:00:00
#SBATCH -A <allocation>
#SBATCH -o /dev/null
#SBATCH -e /dev/null

_o="$WORK/lgpsf-antarctica/results_h1exp/R9_mesh/albmap150_sweep/slurm_${SLURM_JOB_ID}.out"; _e="$WORK/lgpsf-antarctica/results_h1exp/R9_mesh/albmap150_sweep/slurm_${SLURM_JOB_ID}.err"
_n=0; until ( : >> "$_o" ) 2>/dev/null; do _n=$((_n+1)); [ $_n -ge 60 ] && exit 97; sleep 10; done
exec >> "$_o" 2>> "$_e"
[ $_n -gt 0 ] && echo "note: the log directory was not writable for $((_n*10)) s at job start (self-opened logs)"

export LGA_YMIR_REPO="$WORK/ymir-uqice-tagM" LGA_LGH_REPO="$WORK/lgpsf-hessian-tagM"
source "$WORK/lgpsf-antarctica/results_h1exp/common/env.sh"

export OMP_NUM_THREADS=1 MKL_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1
lga_env_check "$WORK/lgpsf-antarctica/results_h1exp/R9_mesh/albmap150_sweep" || exit 1
cd "$WORK/ymir-uqice-tagM/arch-selfbuilt-petsc/example/antarctica" && mkdir -p data
mkdir -p $WORK/lgpsf-antarctica/results_h1exp/R9_mesh/albmap150_sweep/fitdump $WORK/lgpsf-antarctica/results_h1exp/R9_mesh/albmap150_sweep/apriori; export LGH_FIT_DUMP=$WORK/lgpsf-antarctica/results_h1exp/R9_mesh/albmap150_sweep/fitdump/fit

# lga_launch (env.sh, 2026-10-28): start-up I/O errors retried, no [CONFIG] 20 min after the first attempt = the job cancels itself
lga_launch "$WORK/lgpsf-antarctica/results_h1exp/R9_mesh/albmap150_sweep/run.log" 1e-2 1 "$WORK/lgpsf-antarctica/results_h1exp/R9_mesh/albmap150_sweep/config_check.txt" "" ibrun -n 144 ./ant_map_solve -o $WORK/lgpsf-antarctica/results_h1exp/common/ini/antarctica_options_real_h1exp_albmap75_tacc.ini --reg-alpha 1e-2 --PETSc:file $WORK/lgpsf-antarctica/results_h1exp/common/ini/petsc.neumann_opt_local_tightface_cg --connfile $WORK/lgpsf-antarctica/results_h1exp/R9_mesh/inputs/meshes/albmap150_recipe.p8c --lbfgs 0 --full-hessian 0 --load-beta $WORK/lgpsf-antarctica/results_h1exp/R9_mesh/inputs/beta_albmap150.petsc --strategy 0 --sfn 0 --full-hessian 0 --write-beta-x $WORK/lgpsf-antarctica/results_h1exp/R9_mesh/albmap150_sweep/x.petsc --write-beta-y $WORK/lgpsf-antarctica/results_h1exp/R9_mesh/albmap150_sweep/y.petsc --optim-maxiter 1 --cg-maxiter 1 --pencil-prec 1 --pencil-dist 1 --pencil-engine 1 --pencil-cache 8000 --pencil-zsolve 4 --pencil-threads 1 --pencil-build-gn 1 --pencil-ell-max-km 50 --pencil-wedge-ellmax 10 --pencil-tau-window 4 --pencil-tau-assemble 4 --pencil-coarsen-above 250 --pencil-coarsen-eps 0.3 --pencil-k-step 15 --pencil-ladder-table 1 --pencil-apriori-mean 1 --pencil-frame-floor 0.3 --pencil-frame-ceiling 0 --pencil-balance 0.1 --apriori-method surrogate --apriori-kernel hessian --apriori-coef 2 --apriori-calib 1 --apriori-ratio 1 --apriori-fallback isotropic --zsolve-cheb-rtol 1e-2 --zsolve-hierarchy auto --zsolve-hypre-strong 0.1 --pencil-qc-fail 1 --pencil-chol-shared 2 --pencil-own-col-repair 1e4 --glr-adapt 1 --glr-rho 0.7 --glr-ell-max 48000 --glr-ell0 4000 --glr-growth 2.0 --glr-fixed-ladder 1 --glr-matvec-block 1 --glr-matvec-tile 256 --glr-balance 0 --pencil-fit-sweep 10,25,55,100 --pencil-fit-sweep-qc 100 --pencil-fit-sweep-qc-base 1000 --apriori-dump $WORK/lgpsf-antarctica/results_h1exp/R9_mesh/albmap150_sweep/apriori/ap || true
grep -hE "PENCIL-SWEEP\]|PENCIL-GLRD\]|PENCIL\] iter" "$WORK/lgpsf-antarctica/results_h1exp/R9_mesh/albmap150_sweep/run.log" | cut -c1-220
lga_check_config "$WORK/lgpsf-antarctica/results_h1exp/R9_mesh/albmap150_sweep/run.log" 1e-2 1 > "$WORK/lgpsf-antarctica/results_h1exp/R9_mesh/albmap150_sweep/config_check.txt" 2>&1; rc=$?; cat "$WORK/lgpsf-antarctica/results_h1exp/R9_mesh/albmap150_sweep/config_check.txt"
[ $rc = 0 ] || { echo "CONFIG CHECK FAILED (rc $rc)"; tail -30 "$WORK/lgpsf-antarctica/results_h1exp/R9_mesh/albmap150_sweep/run.log"; exit 1; }
grep -qE "\[PENCIL\] iter 0: rc=0" "$WORK/lgpsf-antarctica/results_h1exp/R9_mesh/albmap150_sweep/run.log" || { echo "no '\[PENCIL\] iter 0: rc=0' in run.log -- the run did not finish"; tail -30 "$WORK/lgpsf-antarctica/results_h1exp/R9_mesh/albmap150_sweep/run.log"; exit 1; }
