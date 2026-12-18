export LGA_YMIR_REPO="$WORK/ymir-uqice-tagL" LGA_LGH_REPO="$WORK/lgpsf-hessian-tagK"
source "$WORK/lgpsf-antarctica/results_h1exp/common/env.sh"

export OMP_NUM_THREADS=1 MKL_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1
lga_env_check "$WORK/lgpsf-antarctica/results_h1exp/I3_dump/it00" || exit 1
cd "$WORK/ymir-uqice-tagL/arch-selfbuilt-petsc/example/antarctica" && mkdir -p data

while :; do echo "$(date +%s) $(free -m | awk '/^Mem:/{print $3}')"; sleep 30; done > "$WORK/lgpsf-antarctica/results_h1exp/I3_dump/it00/mem_node0.txt" &
ibrun -n 576 ./ant_map_solve -o $WORK/lgpsf-antarctica/results_h1exp/common/ini/antarctica_options_real_h1exp_albmap75_tacc.ini --reg-alpha 1e-2 --PETSc:file $WORK/lgpsf-antarctica/results_h1exp/common/ini/petsc.neumann_opt_local_tightface_cg --connfile $WORK/ymir-uqice-tagL/example/antarctica/meshes/ymir_albmap_40_noshelves.p8c --lbfgs 0 --full-hessian 0 --load-beta $WORK/lgpsf-antarctica/results_h1exp/B1_sweep/g1e-2/beta/beta.petsc.it00 --optim-maxiter 1 --cg-maxiter 1 --strategy 0 --sfn 0 --full-hessian 0 --pencil-prec 0 --pencil-engine 0 --spectral dump --spectral-dir $WORK/lgpsf-antarctica/results_h1exp/I3_dump/it00 > "$WORK/lgpsf-antarctica/results_h1exp/I3_dump/it00/run.log" 2>&1 || true
grep -hE "SPEC-DUMP|misfit component" "$WORK/lgpsf-antarctica/results_h1exp/I3_dump/it00/run.log" | cut -c1-220
lga_check_config "$WORK/lgpsf-antarctica/results_h1exp/I3_dump/it00/run.log" 1e-2 0 > "$WORK/lgpsf-antarctica/results_h1exp/I3_dump/it00/config_check.txt" 2>&1; rc=$?; cat "$WORK/lgpsf-antarctica/results_h1exp/I3_dump/it00/config_check.txt"
[ $rc = 0 ] || { echo "CONFIG CHECK FAILED (rc $rc)"; tail -30 "$WORK/lgpsf-antarctica/results_h1exp/I3_dump/it00/run.log"; exit 1; }
grep -qE "SPEC-DUMP\] done" "$WORK/lgpsf-antarctica/results_h1exp/I3_dump/it00/run.log" || { echo "no 'SPEC-DUMP\] done' in run.log -- the run did not finish"; tail -30 "$WORK/lgpsf-antarctica/results_h1exp/I3_dump/it00/run.log"; exit 1; }
