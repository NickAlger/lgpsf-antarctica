#!/bin/bash
S=${SCRATCH_DIR:?set SCRATCH_DIR}/restart_test
cd $HOME/repos/ymir-uqice/arch-opt/example/antarctica
export LD_LIBRARY_PATH="$HOME/repos/petsc/arch-linux-c-opt/lib:$HOME/repos/ymir-uqice/arch-opt/src/.libs:$HOME/repos/ymir-uqice/arch-opt/mangll/src/.libs:$HOME/repos/ymir-uqice/arch-opt/p4est/src/.libs:$HOME/repos/ymir-uqice/arch-opt/sc/src/.libs:$HOME/repos/petsc/arch-linux-c-debug/lib"
A=$HOME/repos/ymir-uqice/example/antarctica
COMMON="-o $A/antarctica_options_a001_tight_2457.ini --PETSc:file $A/petsc.neumann_opt_local_tightface_cg --forcing quadratic --forcing-power 0.5 --strategy 1 --strategy-qc2 0.3 --strategy-qc3 0.2 --strategy-drift 1e9 --strategy-step 0.03 --strategy-cap2 0.5 --strategy-cap3 0.5 --strategy-cg-kmin 8 --strategy-stage2-iter 0 --strategy-stage3-iter -1 --strategy-stage3-relg 1e-1 --cg-maxiter 300 --lbfgs 0 --full-hessian 0 --pencil-prec 0 --pencil-engine 0 --strategy-cg-budget 0 --sfn 0 --optim-rtol 1e-6"
MPX=$HOME/repos/petsc/arch-linux-c-debug/bin/mpiexec
$MPX -n 1 .libs/ant_map_solve $COMMON --optim-maxiter 6 --save-beta $S/beta.petsc --save-beta-iters 1 > $S/unbroken.log 2>&1
echo "UNBROKEN EXIT $?" >> $S/unbroken.log
G0=$(grep -m1 "Forcing gradient norm reference" $S/unbroken.log | awk '{print $NF}')
ST3=""; grep -q "stage-3 transition" $S/unbroken.log && ST3="--strategy-stage3-iter 0"
$MPX -n 1 .libs/ant_map_solve $COMMON --optim-maxiter 3 --load-beta $S/beta.petsc.it03 --forcing-g0 $G0 $ST3 --save-beta $S/beta_restart.petsc --save-beta-iters 1 > $S/restart.log 2>&1
echo "RESTART EXIT $? (G0=$G0 ST3='$ST3')" >> $S/restart.log
