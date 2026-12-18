# manifest: albmap40

written 2026-10-05T21:44:09Z on login3.stampede3.tacc.utexas.edu by <user>

configuration: h1exp
law: exp
gamma: 1e-2

| repo | commit | tag |
|---|---|---|
| ymir-uqice | 7d48212c56f3 +untracked | paper-det-G |
| lgpsf | 72d1c3b3e5a3  | paper-det-G |
| lgpsf-hessian | ac89624f871d  | paper-det-G |
| ellipsoid_tree | b96414cfcf46  | paper-det-G |
| lgpsf-antarctica | b7409bd6c110 +untracked | - |

binary: $WORK/ymir-uqice-G/arch-selfbuilt-petsc/example/antarctica/.libs/ant_map_solve
sha256 (submit time): 579fb08fcd2fe4114e967a7f212fdf3b1cd21a4ff33707a337e7e8144a325eed
in-job checks: env_check.txt (sha256 at job start, libcholmod, BLAS, SuiteSparse module), config_check.txt ([CONFIG], delta_eff)

nodes 24, ranks 1152, walltime 01:00:00

inputs:
- 20fb5200050307e2  $WORK/lgpsf-antarctica/results_h1exp/common/ini/antarctica_options_real_h1exp_albmap75_tacc.ini
- 9f02853e25055577  $WORK/lgpsf-antarctica/results_h1exp/common/ini/petsc.neumann_opt_local_tightface_cg
- 45316cc4edbbca37  $WORK/ymir-uqice-G/example/antarctica/meshes/ymir_albmap_40_noshelves.p8c

notes:
- wave B, basal coordinates of albmap40 (setup only)

command:

```
ibrun -n 1152 ./ant_map_solve -o $WORK/lgpsf-antarctica/results_h1exp/common/ini/antarctica_options_real_h1exp_albmap75_tacc.ini --reg-alpha 1e-2 --PETSc:file $WORK/lgpsf-antarctica/results_h1exp/common/ini/petsc.neumann_opt_local_tightface_cg --connfile $WORK/ymir-uqice-G/example/antarctica/meshes/ymir_albmap_40_noshelves.p8c --lbfgs 0 --full-hessian 0 --optim-maxiter 1 --cg-maxiter 1 --strategy 0 --sfn 0 --pencil-prec 0 --pencil-engine 0 --write-beta-x $WORK/lgpsf-antarctica/results_h1exp/B3_coords/albmap40/x.petsc --write-beta-y $WORK/lgpsf-antarctica/results_h1exp/B3_coords/albmap40/y.petsc
```
job 3567874 submitted 2026-10-05T21:44:10Z (24 nodes, 1152 ranks, 01:00:00)
