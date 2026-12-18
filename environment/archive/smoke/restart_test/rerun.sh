#!/bin/bash
S=${SCRATCH_DIR:?set SCRATCH_DIR}
cd $HOME/repos/ymir-uqice/arch-opt && make -j1 example/antarctica/ant_map_solve LGPSF_BRIDGE_CPPFLAGS="-DANTARCTICA_WITH_LGPSF -DANTARCTICA_WITH_SCALAPACK -I$HOME/repos/lgpsf/include -I$HOME/repos/ellipsoid_tree/include -I$HOME/repos/lgpsf-hessian/include" LIBS="-lscalapack -lHYPRE -lgsl -lgslcblas -lm -lopenblas -lopenblas -lz -lm" > $S/ymir_build4.log 2>&1; echo "BUILD4 EXIT $?" >> $S/ymir_build4.log
cd $HOME/repos/ymir-uqice/arch-opt/example/antarctica
export LD_LIBRARY_PATH="$HOME/repos/petsc/arch-linux-c-opt/lib:$HOME/repos/ymir-uqice/arch-opt/src/.libs:$HOME/repos/ymir-uqice/arch-opt/mangll/src/.libs:$HOME/repos/ymir-uqice/arch-opt/p4est/src/.libs:$HOME/repos/ymir-uqice/arch-opt/sc/src/.libs:$HOME/repos/petsc/arch-linux-c-debug/lib"
A=$HOME/repos/ymir-uqice/example/antarctica; T=$S/restart_test
COMMON="-o $A/antarctica_options_a001_tight_2457.ini --PETSc:file $A/petsc.neumann_opt_local_tightface_cg --forcing quadratic --forcing-power 0.5 --strategy 1 --strategy-qc2 0.3 --strategy-qc3 0.2 --strategy-drift 1e9 --strategy-step 0.03 --strategy-cap2 0.5 --strategy-cap3 0.5 --strategy-cg-kmin 8 --strategy-stage2-iter 0 --strategy-stage3-iter -1 --strategy-stage3-relg 1e-1 --cg-maxiter 300 --lbfgs 0 --full-hessian 0 --pencil-prec 0 --pencil-engine 0 --strategy-cg-budget 0 --sfn 0 --optim-rtol 1e-5"
G0=$(grep -m1 "Forcing gradient norm reference" $T/unbroken.log | awk '{print $NF}')
$HOME/repos/petsc/arch-linux-c-debug/bin/mpiexec -n 1 .libs/ant_map_solve $COMMON --optim-maxiter 3 --load-beta $T/beta.petsc.it03 --forcing-g0 $G0 --iter-offset 3 --save-beta $T/beta_restart2.petsc --save-beta-iters 1 > $T/restart2.log 2>&1
echo "RESTART2 EXIT $? (G0=$G0, iter-offset 3)" >> $T/restart2.log
