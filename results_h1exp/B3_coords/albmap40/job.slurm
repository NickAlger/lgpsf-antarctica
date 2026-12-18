#!/bin/bash
#SBATCH -J B3-albmap40
#SBATCH -p skx
#SBATCH -N 24
#SBATCH -n 1152
#SBATCH -t 01:00:00
#SBATCH -A <allocation>
#SBATCH -o /dev/null
#SBATCH -e /dev/null

_o="$WORK/lgpsf-antarctica/results_h1exp/B3_coords/albmap40/slurm_${SLURM_JOB_ID}.out"; _e="$WORK/lgpsf-antarctica/results_h1exp/B3_coords/albmap40/slurm_${SLURM_JOB_ID}.err"
_n=0; until ( : >> "$_o" ) 2>/dev/null; do _n=$((_n+1)); [ $_n -ge 60 ] && exit 97; sleep 10; done
exec >> "$_o" 2>> "$_e"
[ $_n -gt 0 ] && echo "note: the log directory was not writable for $((_n*10)) s at job start (self-opened logs)"

export LGA_YMIR_REPO="$WORK/ymir-uqice-G" LGA_LGH_REPO="$WORK/lgpsf-hessian-F"
source "$WORK/lgpsf-antarctica/results_h1exp/common/env.sh"
export OMP_NUM_THREADS=1 MKL_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1
lga_env_check "$WORK/lgpsf-antarctica/results_h1exp/B3_coords/albmap40" || exit 1
cd "$WORK/ymir-uqice-G/arch-selfbuilt-petsc/example/antarctica" && mkdir -p data


ibrun -n 1152 ./ant_map_solve -o $WORK/lgpsf-antarctica/results_h1exp/common/ini/antarctica_options_real_h1exp_albmap75_tacc.ini --reg-alpha 1e-2 --PETSc:file $WORK/lgpsf-antarctica/results_h1exp/common/ini/petsc.neumann_opt_local_tightface_cg --connfile $WORK/ymir-uqice-G/example/antarctica/meshes/ymir_albmap_40_noshelves.p8c --lbfgs 0 --full-hessian 0 --optim-maxiter 1 --cg-maxiter 1 --strategy 0 --sfn 0 --pencil-prec 0 --pencil-engine 0 --write-beta-x $WORK/lgpsf-antarctica/results_h1exp/B3_coords/albmap40/x.petsc --write-beta-y $WORK/lgpsf-antarctica/results_h1exp/B3_coords/albmap40/y.petsc > "$WORK/lgpsf-antarctica/results_h1exp/B3_coords/albmap40/run.log" 2>&1 || true
grep -hE "Gradient norm" "$WORK/lgpsf-antarctica/results_h1exp/B3_coords/albmap40/run.log" | cut -c1-220
lga_check_config "$WORK/lgpsf-antarctica/results_h1exp/B3_coords/albmap40/run.log" 1e-2 0 > "$WORK/lgpsf-antarctica/results_h1exp/B3_coords/albmap40/config_check.txt" 2>&1; rc=$?; cat "$WORK/lgpsf-antarctica/results_h1exp/B3_coords/albmap40/config_check.txt"
[ $rc = 0 ] || { echo "CONFIG CHECK FAILED (rc $rc)"; tail -30 "$WORK/lgpsf-antarctica/results_h1exp/B3_coords/albmap40/run.log"; exit 1; }
grep -qE "Done optimizing" "$WORK/lgpsf-antarctica/results_h1exp/B3_coords/albmap40/run.log" || { echo "no 'Done optimizing' in run.log -- the run did not finish"; tail -30 "$WORK/lgpsf-antarctica/results_h1exp/B3_coords/albmap40/run.log"; exit 1; }
