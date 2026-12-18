# manifest: fr_b_sweep_V4

written 2026-10-30T10:23:24Z on login4.stampede3.tacc.utexas.edu by <user>

configuration: h1exp
law: exp
gamma: 1e-2

| repo | commit | tag |
|---|---|---|
| ymir-uqice | 3310047d513c +untracked | paper-det-M |
| lgpsf | ab835f51a5cd  | paper-det-M |
| lgpsf-hessian | 20fa369d1fe5  | paper-det-M |
| ellipsoid_tree | b96414cfcf46  | paper-det-M |
| lgpsf-antarctica | a5fa11e4ceff +untracked | - |

binary: $WORK/ymir-uqice-tagM/arch-selfbuilt-petsc/example/antarctica/.libs/ant_map_solve
sha256 (submit time): 00cf09290b1c4f9d5eeff33ef405f5f810de9a31cd435a80653b7616267aeffc
in-job checks: env_check.txt (sha256 at job start, libcholmod, BLAS, SuiteSparse module), config_check.txt ([CONFIG], delta_eff)

nodes 24, ranks 1152, walltime 04:00:00

inputs:
- 7a9497e0dbb17a32  $WORK/lgpsf-antarctica/results_h1exp/common/ini/antarctica_options_real_h1exp_albmap75_tacc.ini
- 9f02853e25055577  $WORK/lgpsf-antarctica/results_h1exp/common/ini/petsc.neumann_opt_local_tightface_cg
- 45316cc4edbbca37  $WORK/ymir-uqice-tagM/example/antarctica/meshes/ymir_albmap_40_noshelves.p8c
- 0b79a7fcd2274669  $WORK/lgpsf-antarctica/results_h1exp/B1_sweep/g1e-2/beta/beta.petsc

notes:
- row-fit A/B arm V4, sweep K=10,25,55,100 vs 50 held-out, fit dump + a-priori dump, fixed sketch 200; gamma 1e-2, 24 nodes, skx, probe seed 20260805
- MAP: $WORK/lgpsf-antarctica/results_h1exp/B1_sweep/g1e-2/beta/beta.petsc

command:

```
ibrun -n 1152 ./ant_map_solve -o $WORK/lgpsf-antarctica/results_h1exp/common/ini/antarctica_options_real_h1exp_albmap75_tacc.ini --reg-alpha 1e-2 --PETSc:file $WORK/lgpsf-antarctica/results_h1exp/common/ini/petsc.neumann_opt_local_tightface_cg --connfile $WORK/ymir-uqice-tagM/example/antarctica/meshes/ymir_albmap_40_noshelves.p8c --lbfgs 0 --full-hessian 0 --load-beta $WORK/lgpsf-antarctica/results_h1exp/B1_sweep/g1e-2/beta/beta.petsc --strategy 0 --sfn 0 --full-hessian 0 --pencil-seed 20260805 --optim-maxiter 1 --cg-maxiter 1 --pencil-prec 1 --pencil-dist 1 --pencil-engine 1 --pencil-cache 8000 --pencil-zsolve 4 --pencil-threads 1 --pencil-build-gn 1 --pencil-ell-max-km 50 --pencil-wedge-ellmax 10 --pencil-tau-window 4 --pencil-tau-assemble 4 --pencil-coarsen-above 250 --pencil-coarsen-eps 0.3 --pencil-k-step 15 --pencil-ladder-table 1 --pencil-apriori-mean 1 --pencil-frame-floor 0.3 --pencil-frame-ceiling 0 --pencil-balance 0.1 --apriori-method surrogate --apriori-kernel hessian --apriori-coef 2 --apriori-calib 1 --apriori-ratio 1 --apriori-fallback isotropic --zsolve-cheb-rtol 1e-2 --zsolve-hierarchy auto --zsolve-hypre-strong 0.1 --pencil-qc-fail 1 --pencil-chol-shared 2 --pencil-own-col-repair 1e4 --glr-adapt 1 --glr-rho 0.7 --glr-ell-max 48000 --glr-ell0 4000 --glr-growth 2.0 --glr-fixed-ladder 1 --glr-matvec-block 1 --glr-matvec-tile 256 --glr-balance 0 --pencil-ladder-table 1 --pencil-apriori-mean 1 --pencil-k-step 15 --pencil-coarsen-above 250 --pencil-coarsen-eps 0.3 --pencil-tau-window 4 --pencil-tau-assemble 4 --pencil-frame-floor 0.3 --pencil-frame-ceiling 0 --pencil-cache 200 --glr-adapt 0 --pencil-fit-sweep 10,25,55,100 --pencil-fit-sweep-qc 50 --pencil-fit-sweep-qc-base 1000 --apriori-dump $WORK/lgpsf-antarctica/results_h1exp/R11_rowfit/fr_b_sweep_V4/apriori/ap
```
job 3661174 submitted 2026-10-30T10:23:25Z (24 nodes, 1152 ranks, 04:00:00)
