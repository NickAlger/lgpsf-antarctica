# manifest: g3.16e-2

written 2026-10-24T05:29:18Z on login3.stampede3.tacc.utexas.edu by <user>

configuration: h1exp
law: exp
gamma: 3.16e-2

| repo | commit | tag |
|---|---|---|
| ymir-uqice | ea17c7186cfb +untracked | paper-det-K |
| lgpsf | fef583eaf094  | paper-det-K |
| lgpsf-hessian | 7b81e9133981  | paper-det-K |
| ellipsoid_tree | b96414cfcf46  | paper-det-K |
| lgpsf-antarctica | 9b6d9e95f2e5 +untracked | - |

binary: $WORK/ymir-uqice-tagK/arch-selfbuilt-petsc/example/antarctica/.libs/ant_map_solve
sha256 (submit time): c16801a64a8360725d229f68ba565b33186b3cb577955b36249b0832e1800449
in-job checks: env_check.txt (sha256 at job start, libcholmod, BLAS, SuiteSparse module), config_check.txt ([CONFIG], delta_eff)

nodes 24, ranks 1152, walltime 24:00:00

inputs:
- d9ee0d97afe16aaa  $WORK/lgpsf-antarctica/results_h1exp/common/ini/antarctica_options_real_h1exp_albmap75_tacc.ini
- bc0d550d8a5feb1c  $WORK/lgpsf-antarctica/results_h1exp/common/ini/petsc.neumann_opt_local_tightface_cg_logview_memview
- 45316cc4edbbca37  $WORK/ymir-uqice-tagK/example/antarctica/meshes/ymir_albmap_40_noshelves.p8c

notes:
- wave A sweep (B1), albmap40, 24 nodes, LGPSF-GN-FN with the table (tag K), gamma 3.16e-2, cold start, probe seed 20260805, wall 24:00:00 (D12)

command:

```
ibrun -n 1152 ./ant_map_solve --save-beta $WORK/lgpsf-antarctica/results_h1exp/B1_sweep/g3.16e-2/beta/beta.petsc --save-beta-iters 1 -o $WORK/lgpsf-antarctica/results_h1exp/common/ini/antarctica_options_real_h1exp_albmap75_tacc.ini --reg-alpha 3.16e-2 --PETSc:file $WORK/lgpsf-antarctica/results_h1exp/common/ini/petsc.neumann_opt_local_tightface_cg_logview_memview --connfile $WORK/ymir-uqice-tagK/example/antarctica/meshes/ymir_albmap_40_noshelves.p8c --lbfgs 0 --full-hessian 0 --strategy 1 --strategy-qc2 0.25 --strategy-qc3 0.25 --strategy-drift 1e9 --strategy-step 0.03 --strategy-cap2 0.5 --strategy-cap3 0.5 --forcing quadratic --forcing-power 0.5 --strategy-stage2-iter 0 --strategy-stage3-iter -1 --cg-maxiter 300 --optim-maxiter 250 --outer-cg 1 --outer-cg-norm 1 --rebuild-rule 1 --armijo-max-it 30 --pencil-engine 1 --pencil-cache 8000 --pencil-zsolve 4 --pencil-threads 1 --pencil-build-gn 1 --pencil-ell-max-km 50 --pencil-wedge-ellmax 10 --pencil-tau-window 4 --pencil-tau-assemble 4 --pencil-coarsen-above 250 --pencil-coarsen-eps 0.3 --pencil-k-step 15 --pencil-ladder-table 1 --pencil-apriori-mean 1 --pencil-frame-floor 0.3 --pencil-frame-ceiling 0 --pencil-balance 0.1 --apriori-method surrogate --apriori-kernel hessian --apriori-coef 2 --apriori-calib 1 --apriori-ratio 1 --apriori-fallback isotropic --zsolve-cheb-rtol 1e-2 --zsolve-hierarchy auto --zsolve-hypre-strong 0.1 --pencil-qc-fail 1 --pencil-chol-shared 2 --glr-adapt 1 --glr-rho 0.7 --glr-ell-max 48000 --glr-ell0 4000 --glr-growth 2.0 --glr-fixed-ladder 1 --glr-matvec-block 1 --glr-matvec-tile 256 --glr-balance 0 --pencil-prec 1 --sfn 0 --strategy-stage3-relg 1e-1 --optim-rtol 1e-5 --pencil-seed 20260805
```
job 3635008 submitted 2026-10-24T05:29:19Z (24 nodes, 1152 ranks, 24:00:00)
