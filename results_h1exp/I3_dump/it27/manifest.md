# manifest: it27

written 2026-10-26T20:20:46Z on login3.stampede3.tacc.utexas.edu by <user>

configuration: h1exp
law: exp
gamma: 1e-2

| repo | commit | tag |
|---|---|---|
| ymir-uqice | 7deedebce964 +untracked | paper-det-L |
| lgpsf | fef583eaf094  | paper-det-L |
| lgpsf-hessian | 7b81e9133981  | paper-det-L |
| ellipsoid_tree | b96414cfcf46  | paper-det-L |
| lgpsf-antarctica | a33ba8de4cbc +untracked | - |

binary: $WORK/ymir-uqice-tagL/arch-selfbuilt-petsc/example/antarctica/.libs/ant_map_solve
sha256 (submit time): 9b22befd0ac9b243165259584adee86dad4b4abf810275ec86c498c5171635e3
in-job checks: env_check.txt (sha256 at job start, libcholmod, BLAS, SuiteSparse module), config_check.txt ([CONFIG], delta_eff)

nodes 12, ranks 576, walltime 00:30:00

inputs:
- 7f42b8fe4a9c89ea  $WORK/lgpsf-antarctica/results_h1exp/common/ini/antarctica_options_real_h1exp_albmap75_tacc.ini
- 9f02853e25055577  $WORK/lgpsf-antarctica/results_h1exp/common/ini/petsc.neumann_opt_local_tightface_cg
- aa6b7a46ea8af0fe  $WORK/lgpsf-antarctica/results_h1exp/B1_sweep/g1e-2/beta/beta.petsc.it27

notes:
- wave D, I3 field dump at $WORK/lgpsf-antarctica/results_h1exp/B1_sweep/g1e-2/beta/beta.petsc.it27 (tag it27), gamma 1e-2

command:

```
ibrun -n 576 ./ant_map_solve -o $WORK/lgpsf-antarctica/results_h1exp/common/ini/antarctica_options_real_h1exp_albmap75_tacc.ini --reg-alpha 1e-2 --PETSc:file $WORK/lgpsf-antarctica/results_h1exp/common/ini/petsc.neumann_opt_local_tightface_cg --connfile $WORK/ymir-uqice-tagL/example/antarctica/meshes/ymir_albmap_40_noshelves.p8c --lbfgs 0 --full-hessian 0 --load-beta $WORK/lgpsf-antarctica/results_h1exp/B1_sweep/g1e-2/beta/beta.petsc.it27 --optim-maxiter 1 --cg-maxiter 1 --strategy 0 --sfn 0 --full-hessian 0 --pencil-prec 0 --pencil-engine 0 --spectral dump --spectral-dir $WORK/lgpsf-antarctica/results_h1exp/I3_dump/it27
```
job 3644037 submitted 2026-10-26T20:20:47Z (12 nodes, 576 ranks, 00:30:00)
