# manifest: albmap150_reg

written 2026-10-31T01:04:59Z on login4.stampede3.tacc.utexas.edu by <user>

configuration: h1exp
law: exp
gamma: 1e-2

| repo | commit | tag |
|---|---|---|
| ymir-uqice | 3310047d513c +untracked | paper-det-M |
| lgpsf | ab835f51a5cd  | paper-det-M |
| lgpsf-hessian | 20fa369d1fe5  | paper-det-M |
| ellipsoid_tree | b96414cfcf46  | paper-det-M |
| lgpsf-antarctica | 5c6f8233042b +untracked | - |

binary: $WORK/ymir-uqice-tagM/arch-selfbuilt-petsc/example/antarctica/.libs/ant_map_solve
sha256 (submit time): 00cf09290b1c4f9d5eeff33ef405f5f810de9a31cd435a80653b7616267aeffc
in-job checks: env_check.txt (sha256 at job start, libcholmod, BLAS, SuiteSparse module), config_check.txt ([CONFIG], delta_eff)

nodes 3, ranks 144, walltime 12:00:00

inputs:
- 7a9497e0dbb17a32  $WORK/lgpsf-antarctica/results_h1exp/common/ini/antarctica_options_real_h1exp_albmap75_tacc.ini
- 9f02853e25055577  $WORK/lgpsf-antarctica/results_h1exp/common/ini/petsc.neumann_opt_local_tightface_cg
- 9a7e9f4e02647591  $WORK/lgpsf-antarctica/results_h1exp/R9_mesh/inputs/meshes/albmap150_recipe.p8c
- 6828df0cbf27c13e  $WORK/lgpsf-antarctica/results_h1exp/R9_mesh/inputs/beta_albmap150.petsc

notes:
- wave D, R9 albmap150 reg, gamma 1e-2, 3 nodes

command:

```
ibrun -n 144 ./ant_map_solve -o $WORK/lgpsf-antarctica/results_h1exp/common/ini/antarctica_options_real_h1exp_albmap75_tacc.ini --reg-alpha 1e-2 --PETSc:file $WORK/lgpsf-antarctica/results_h1exp/common/ini/petsc.neumann_opt_local_tightface_cg --connfile $WORK/lgpsf-antarctica/results_h1exp/R9_mesh/inputs/meshes/albmap150_recipe.p8c --lbfgs 0 --full-hessian 0 --load-beta $WORK/lgpsf-antarctica/results_h1exp/R9_mesh/inputs/beta_albmap150.petsc --strategy 0 --sfn 0 --full-hessian 0 --write-beta-x $WORK/lgpsf-antarctica/results_h1exp/R9_mesh/albmap150_reg/x.petsc --write-beta-y $WORK/lgpsf-antarctica/results_h1exp/R9_mesh/albmap150_reg/y.petsc --optim-maxiter 1 --cg-maxiter 300 --pencil-prec 0 --pencil-engine 0 --spectral lanczos --spectral-dir $WORK/lgpsf-antarctica/results_h1exp/R9_mesh/albmap150_reg --spectral-steps 200 --spectral-seed 20260921 --spectral-ckpt 100 --spectral-inc-rtol 1e-4
```
job 3664179 submitted 2026-10-31T01:05:00Z (3 nodes, 144 ranks, 12:00:00)
