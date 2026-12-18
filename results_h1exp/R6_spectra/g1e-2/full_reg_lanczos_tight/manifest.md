# manifest: full_reg_lanczos_tight

written 2026-10-26T20:22:46Z on login3.stampede3.tacc.utexas.edu by <user>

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

nodes 24, ranks 1152, walltime 12:00:00

inputs:
- 7f42b8fe4a9c89ea  $WORK/lgpsf-antarctica/results_h1exp/common/ini/antarctica_options_real_h1exp_albmap75_tacc.ini
- 718630736721fd6d  $WORK/lgpsf-antarctica/results_h1exp/common/ini/petsc.neumann_opt_local_tightface_cg_memview
- 45316cc4edbbca37  $WORK/ymir-uqice-tagL/example/antarctica/meshes/ymir_albmap_40_noshelves.p8c
- 0b79a7fcd2274669  $WORK/lgpsf-antarctica/results_h1exp/B1_sweep/g1e-2/beta/beta.petsc

notes:
- pair full_reg (full_hessian 1, reg), mode lanczos, cap K 400, gamma 1e-2, seed 20260921, ckpt 100, rhs random, ini inc-rtol (tight, 1e-11), --spectral-stop-rule 0 (runs to K), segments 1
- MAP: $WORK/lgpsf-antarctica/results_h1exp/B1_sweep/g1e-2/beta/beta.petsc

command:

```
ibrun -n 1152 ./ant_map_solve -o $WORK/lgpsf-antarctica/results_h1exp/common/ini/antarctica_options_real_h1exp_albmap75_tacc.ini --reg-alpha 1e-2 --PETSc:file $WORK/lgpsf-antarctica/results_h1exp/common/ini/petsc.neumann_opt_local_tightface_cg_memview --connfile $WORK/ymir-uqice-tagL/example/antarctica/meshes/ymir_albmap_40_noshelves.p8c --lbfgs 0 --full-hessian 0 --load-beta $WORK/lgpsf-antarctica/results_h1exp/B1_sweep/g1e-2/beta/beta.petsc --optim-maxiter 1 --cg-maxiter 300 --strategy 0 --sfn 0 --full-hessian 1 --pencil-prec 0 --pencil-engine 0 --spectral lanczos --spectral-dir $WORK/lgpsf-antarctica/results_h1exp/R6_spectra/g1e-2/full_reg_lanczos_tight --spectral-steps 400 --spectral-seed 20260921 --spectral-ckpt 100 --spectral-rhs random --spectral-true-res-every 25 --spectral-stop-rule 0
```
job 3644072 submitted 2026-10-26T20:22:47Z (24 nodes, 1152 ranks, 12:00:00)
