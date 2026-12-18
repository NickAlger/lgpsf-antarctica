export LGA_YMIR_REPO="$WORK/ymir-uqice-tagM" LGA_LGH_REPO="$WORK/lgpsf-hessian-tagM"
source "$WORK/lgpsf-antarctica/results_h1exp/common/env.sh"

export OMP_NUM_THREADS=1 MKL_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1
lga_env_check "$WORK/lgpsf-antarctica/results_h1exp/R9_mesh/albmap150_reg" || exit 1
cd "$WORK/ymir-uqice-tagM/arch-selfbuilt-petsc/example/antarctica" && mkdir -p data


# lga_launch (env.sh, 2026-10-28): start-up I/O errors retried, no [CONFIG] 20 min after the first attempt = the job cancels itself
lga_launch "$WORK/lgpsf-antarctica/results_h1exp/R9_mesh/albmap150_reg/run.log" 1e-2 0 "$WORK/lgpsf-antarctica/results_h1exp/R9_mesh/albmap150_reg/config_check.txt" "" ibrun -n 144 ./ant_map_solve -o $WORK/lgpsf-antarctica/results_h1exp/common/ini/antarctica_options_real_h1exp_albmap75_tacc.ini --reg-alpha 1e-2 --PETSc:file $WORK/lgpsf-antarctica/results_h1exp/common/ini/petsc.neumann_opt_local_tightface_cg --connfile $WORK/lgpsf-antarctica/results_h1exp/R9_mesh/inputs/meshes/albmap150_recipe.p8c --lbfgs 0 --full-hessian 0 --load-beta $WORK/lgpsf-antarctica/results_h1exp/R9_mesh/inputs/beta_albmap150.petsc --strategy 0 --sfn 0 --full-hessian 0 --write-beta-x $WORK/lgpsf-antarctica/results_h1exp/R9_mesh/albmap150_reg/x.petsc --write-beta-y $WORK/lgpsf-antarctica/results_h1exp/R9_mesh/albmap150_reg/y.petsc --optim-maxiter 1 --cg-maxiter 300 --pencil-prec 0 --pencil-engine 0 --spectral lanczos --spectral-dir $WORK/lgpsf-antarctica/results_h1exp/R9_mesh/albmap150_reg --spectral-steps 200 --spectral-seed 20260921 --spectral-ckpt 100 --spectral-inc-rtol 1e-4 || true
grep -hE "SPEC-STOP|SPEC-KAPPA|SPEC-SOLVES" "$WORK/lgpsf-antarctica/results_h1exp/R9_mesh/albmap150_reg/run.log" | cut -c1-220
lga_check_config "$WORK/lgpsf-antarctica/results_h1exp/R9_mesh/albmap150_reg/run.log" 1e-2 0 > "$WORK/lgpsf-antarctica/results_h1exp/R9_mesh/albmap150_reg/config_check.txt" 2>&1; rc=$?; cat "$WORK/lgpsf-antarctica/results_h1exp/R9_mesh/albmap150_reg/config_check.txt"
[ $rc = 0 ] || { echo "CONFIG CHECK FAILED (rc $rc)"; tail -30 "$WORK/lgpsf-antarctica/results_h1exp/R9_mesh/albmap150_reg/run.log"; exit 1; }
grep -qE "\[SPEC\] done" "$WORK/lgpsf-antarctica/results_h1exp/R9_mesh/albmap150_reg/run.log" || { echo "no '\[SPEC\] done' in run.log -- the run did not finish"; tail -30 "$WORK/lgpsf-antarctica/results_h1exp/R9_mesh/albmap150_reg/run.log"; exit 1; }
