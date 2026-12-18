#!/bin/bash
#SBATCH -J I7-albmap40_m3
#SBATCH -p skx
#SBATCH -N 24
#SBATCH -n 1152
#SBATCH -t 00:45:00
#SBATCH -A <allocation>
#SBATCH -o /dev/null
#SBATCH -e /dev/null

_o="$WORK/lgpsf-antarctica/results_h1exp/I7_impulse/albmap40_m3/slurm_${SLURM_JOB_ID}.out"; _e="$WORK/lgpsf-antarctica/results_h1exp/I7_impulse/albmap40_m3/slurm_${SLURM_JOB_ID}.err"
_n=0; until ( : >> "$_o" ) 2>/dev/null; do _n=$((_n+1)); [ $_n -ge 60 ] && exit 97; sleep 10; done
exec >> "$_o" 2>> "$_e"
[ $_n -gt 0 ] && echo "note: the log directory was not writable for $((_n*10)) s at job start (self-opened logs)"

export LGA_YMIR_REPO="$WORK/ymir-uqice-tagM" LGA_LGH_REPO="$WORK/lgpsf-hessian-tagM"
source "$WORK/lgpsf-antarctica/results_h1exp/common/env.sh"

export OMP_NUM_THREADS=1 MKL_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1
lga_env_check "$WORK/lgpsf-antarctica/results_h1exp/I7_impulse/albmap40_m3" || exit 1
cd "$WORK/ymir-uqice-tagM/arch-selfbuilt-petsc/example/antarctica" && mkdir -p data


# lga_launch (env.sh, 2026-10-28): start-up I/O errors retried, no [CONFIG] 20 min after the first attempt = the job cancels itself
lga_launch "$WORK/lgpsf-antarctica/results_h1exp/I7_impulse/albmap40_m3/run.log" 1e-2 0 "$WORK/lgpsf-antarctica/results_h1exp/I7_impulse/albmap40_m3/config_check.txt" "" ibrun -n 1152 ./ant_map_solve -o $WORK/lgpsf-antarctica/results_h1exp/common/ini/antarctica_options_real_h1exp_albmap75_tacc.ini --reg-alpha 1e-2 --PETSc:file $WORK/lgpsf-antarctica/results_h1exp/common/ini/petsc.neumann_opt_local_tightface_cg --connfile $WORK/ymir-uqice-tagM/example/antarctica/meshes/ymir_albmap_40_noshelves.p8c --lbfgs 0 --full-hessian 0 --load-beta $WORK/lgpsf-antarctica/results_h1exp/B1_sweep/g1e-2/beta/beta.petsc --optim-maxiter 1 --cg-maxiter 1 --strategy 0 --sfn 0 --full-hessian 0 --pencil-prec 0 --pencil-engine 0 --spectral impulse --spectral-dir $WORK/lgpsf-antarctica/results_h1exp/I7_impulse/albmap40_m3 --spectral-points '-1609.759899,-272.926325;-1621.636945,-258.330382;2522.879343,-194.191168;-453.883498,1019.928596;1669.193580,734.182623;455.293163,-1270.996037;584.057420,369.692554' --write-beta-x $WORK/lgpsf-antarctica/results_h1exp/I7_impulse/albmap40_m3/x.petsc --write-beta-y $WORK/lgpsf-antarctica/results_h1exp/I7_impulse/albmap40_m3/y.petsc || true
grep -hE "SPEC-IMPULSE|DUMP-BASAL-MESH" "$WORK/lgpsf-antarctica/results_h1exp/I7_impulse/albmap40_m3/run.log" | cut -c1-220
lga_check_config "$WORK/lgpsf-antarctica/results_h1exp/I7_impulse/albmap40_m3/run.log" 1e-2 0 > "$WORK/lgpsf-antarctica/results_h1exp/I7_impulse/albmap40_m3/config_check.txt" 2>&1; rc=$?; cat "$WORK/lgpsf-antarctica/results_h1exp/I7_impulse/albmap40_m3/config_check.txt"
[ $rc = 0 ] || { echo "CONFIG CHECK FAILED (rc $rc)"; tail -30 "$WORK/lgpsf-antarctica/results_h1exp/I7_impulse/albmap40_m3/run.log"; exit 1; }
grep -qE "SPEC-IMPULSE\] done" "$WORK/lgpsf-antarctica/results_h1exp/I7_impulse/albmap40_m3/run.log" || { echo "no 'SPEC-IMPULSE\] done' in run.log -- the run did not finish"; tail -30 "$WORK/lgpsf-antarctica/results_h1exp/I7_impulse/albmap40_m3/run.log"; exit 1; }
