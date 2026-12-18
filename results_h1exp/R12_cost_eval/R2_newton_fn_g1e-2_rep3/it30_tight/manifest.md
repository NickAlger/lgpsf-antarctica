# manifest: it30_tight

written 2026-11-01T16:43:29Z on login4.stampede3.tacc.utexas.edu by <user>

configuration: h1exp
law: exp
gamma: 1e-2

| repo | commit | tag |
|---|---|---|
| ymir-uqice | 3310047d513c +untracked | paper-det-M |
| lgpsf | ab835f51a5cd  | paper-det-M |
| lgpsf-hessian | 20fa369d1fe5  | paper-det-M |
| ellipsoid_tree | b96414cfcf46  | paper-det-M |
| lgpsf-antarctica | 54ea753fb8fb +untracked | - |

binary: $WORK/ymir-uqice-tagM/arch-selfbuilt-petsc/example/antarctica/.libs/ant_map_solve
sha256 (submit time): 00cf09290b1c4f9d5eeff33ef405f5f810de9a31cd435a80653b7616267aeffc
in-job checks: env_check.txt (sha256 at job start, libcholmod, BLAS, SuiteSparse module), config_check.txt ([CONFIG], delta_eff)

nodes 24, ranks 1152, walltime 00:30:00

inputs:
- 7a9497e0dbb17a32  $WORK/lgpsf-antarctica/results_h1exp/common/ini/antarctica_options_real_h1exp_albmap75_tacc.ini
- 9f02853e25055577  $WORK/lgpsf-antarctica/results_h1exp/common/ini/petsc.neumann_opt_local_tightface_cg
- 8088e621ce085a0d  $WORK/lgpsf-antarctica/results_h1exp/R2_newton_fn/g1e-2/rep3/beta/beta.petsc.it30

notes:
- R12: J at full precision at R2_newton_fn/g1e-2/rep3 iterate 30, tolerance tight, gamma 1e-2

command:

```
ibrun -n 1152 ./ant_map_solve -o $WORK/lgpsf-antarctica/results_h1exp/common/ini/antarctica_options_real_h1exp_albmap75_tacc.ini --reg-alpha 1e-2 --PETSc:file $WORK/lgpsf-antarctica/results_h1exp/common/ini/petsc.neumann_opt_local_tightface_cg --connfile $WORK/ymir-uqice-tagM/example/antarctica/meshes/ymir_albmap_40_noshelves.p8c --lbfgs 0 --full-hessian 0 --load-beta $WORK/lgpsf-antarctica/results_h1exp/R2_newton_fn/g1e-2/rep3/beta/beta.petsc.it30 --optim-maxiter 1 --cg-maxiter 1 --strategy 0 --sfn 0 --full-hessian 0 --pencil-prec 0 --pencil-engine 0 --newton-rtol-min 1e-12 --state-rtol-min 1e-12 --state-rtol-max 1e-12
```
job 3668303 submitted 2026-11-01T16:43:30Z (24 nodes, 1152 ranks, 00:30:00)
