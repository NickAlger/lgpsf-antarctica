export LGA_YMIR_REPO="$WORK/ymir-uqice-tagM" LGA_LGH_REPO="$WORK/lgpsf-hessian-tagM"
source "$WORK/lgpsf-antarctica/results_h1exp/common/env.sh"

export OMP_NUM_THREADS=1 MKL_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1
lga_env_check "$WORK/lgpsf-antarctica/results_h1exp/R12_cost_eval/R2_newton_fn_g1e-2_rep3/it26_tight" || exit 1
cd "$WORK/ymir-uqice-tagM/arch-selfbuilt-petsc/example/antarctica" && mkdir -p data


# lga_launch (env.sh, 2026-10-28): start-up I/O errors retried, no [CONFIG] 20 min after the first attempt = the job cancels itself
lga_launch "$WORK/lgpsf-antarctica/results_h1exp/R12_cost_eval/R2_newton_fn_g1e-2_rep3/it26_tight/run.log" 1e-2 0 "$WORK/lgpsf-antarctica/results_h1exp/R12_cost_eval/R2_newton_fn_g1e-2_rep3/it26_tight/config_check.txt" "" ibrun -n 1152 ./ant_map_solve -o $WORK/lgpsf-antarctica/results_h1exp/common/ini/antarctica_options_real_h1exp_albmap75_tacc.ini --reg-alpha 1e-2 --PETSc:file $WORK/lgpsf-antarctica/results_h1exp/common/ini/petsc.neumann_opt_local_tightface_cg --connfile $WORK/ymir-uqice-tagM/example/antarctica/meshes/ymir_albmap_40_noshelves.p8c --lbfgs 0 --full-hessian 0 --load-beta $WORK/lgpsf-antarctica/results_h1exp/R2_newton_fn/g1e-2/rep3/beta/beta.petsc.it26 --optim-maxiter 1 --cg-maxiter 1 --strategy 0 --sfn 0 --full-hessian 0 --pencil-prec 0 --pencil-engine 0 --newton-rtol-min 1e-12 --state-rtol-min 1e-12 --state-rtol-max 1e-12 || true
grep -hE "COST-FULL|Gradient norm" "$WORK/lgpsf-antarctica/results_h1exp/R12_cost_eval/R2_newton_fn_g1e-2_rep3/it26_tight/run.log" | cut -c1-220
lga_check_config "$WORK/lgpsf-antarctica/results_h1exp/R12_cost_eval/R2_newton_fn_g1e-2_rep3/it26_tight/run.log" 1e-2 0 > "$WORK/lgpsf-antarctica/results_h1exp/R12_cost_eval/R2_newton_fn_g1e-2_rep3/it26_tight/config_check.txt" 2>&1; rc=$?; cat "$WORK/lgpsf-antarctica/results_h1exp/R12_cost_eval/R2_newton_fn_g1e-2_rep3/it26_tight/config_check.txt"
[ $rc = 0 ] || { echo "CONFIG CHECK FAILED (rc $rc)"; tail -30 "$WORK/lgpsf-antarctica/results_h1exp/R12_cost_eval/R2_newton_fn_g1e-2_rep3/it26_tight/run.log"; exit 1; }
grep -qE "COST-FULL" "$WORK/lgpsf-antarctica/results_h1exp/R12_cost_eval/R2_newton_fn_g1e-2_rep3/it26_tight/run.log" || { echo "no 'COST-FULL' in run.log -- the run did not finish"; tail -30 "$WORK/lgpsf-antarctica/results_h1exp/R12_cost_eval/R2_newton_fn_g1e-2_rep3/it26_tight/run.log"; exit 1; }
