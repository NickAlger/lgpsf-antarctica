# manifest: albmap40_m3

written 2026-11-03T07:54:08Z on login3.stampede3.tacc.utexas.edu by <user>

configuration: h1exp
law: exp
gamma: 1e-2

| repo | commit | tag |
|---|---|---|
| ymir-uqice | 3310047d513c +untracked | paper-det-M |
| lgpsf | ab835f51a5cd  | paper-det-M |
| lgpsf-hessian | 20fa369d1fe5  | paper-det-M |
| ellipsoid_tree | b96414cfcf46  | paper-det-M |
| lgpsf-antarctica | 43c2887ab938 +untracked | - |

binary: $WORK/ymir-uqice-tagM/arch-selfbuilt-petsc/example/antarctica/.libs/ant_map_solve
sha256 (submit time): 00cf09290b1c4f9d5eeff33ef405f5f810de9a31cd435a80653b7616267aeffc
in-job checks: env_check.txt (sha256 at job start, libcholmod, BLAS, SuiteSparse module), config_check.txt ([CONFIG], delta_eff)

nodes 24, ranks 1152, walltime 00:45:00

inputs:
- 7a9497e0dbb17a32  $WORK/lgpsf-antarctica/results_h1exp/common/ini/antarctica_options_real_h1exp_albmap75_tacc.ini
- 9f02853e25055577  $WORK/lgpsf-antarctica/results_h1exp/common/ini/petsc.neumann_opt_local_tightface_cg
- 45316cc4edbbca37  $WORK/ymir-uqice-tagM/example/antarctica/meshes/ymir_albmap_40_noshelves.p8c
- 0b79a7fcd2274669  $WORK/lgpsf-antarctica/results_h1exp/B1_sweep/g1e-2/beta/beta.petsc
- 6f89e29c337f9b05  $WORK/lgpsf-antarctica/results_h1exp/I7_impulse/points_m3.txt

notes:
- wave D, impulse responses on albmap40 at $WORK/lgpsf-antarctica/results_h1exp/B1_sweep/g1e-2/beta/beta.petsc, gamma 1e-2, GN; points points_m3.txt (7)

command:

```
ibrun -n 1152 ./ant_map_solve -o $WORK/lgpsf-antarctica/results_h1exp/common/ini/antarctica_options_real_h1exp_albmap75_tacc.ini --reg-alpha 1e-2 --PETSc:file $WORK/lgpsf-antarctica/results_h1exp/common/ini/petsc.neumann_opt_local_tightface_cg --connfile $WORK/ymir-uqice-tagM/example/antarctica/meshes/ymir_albmap_40_noshelves.p8c --lbfgs 0 --full-hessian 0 --load-beta $WORK/lgpsf-antarctica/results_h1exp/B1_sweep/g1e-2/beta/beta.petsc --optim-maxiter 1 --cg-maxiter 1 --strategy 0 --sfn 0 --full-hessian 0 --pencil-prec 0 --pencil-engine 0 --spectral impulse --spectral-dir $WORK/lgpsf-antarctica/results_h1exp/I7_impulse/albmap40_m3 --spectral-points '-1609.759899,-272.926325;-1621.636945,-258.330382;2522.879343,-194.191168;-453.883498,1019.928596;1669.193580,734.182623;455.293163,-1270.996037;584.057420,369.692554' --write-beta-x $WORK/lgpsf-antarctica/results_h1exp/I7_impulse/albmap40_m3/x.petsc --write-beta-y $WORK/lgpsf-antarctica/results_h1exp/I7_impulse/albmap40_m3/y.petsc
```
job 3676325 submitted 2026-11-03T07:54:11Z (24 nodes, 1152 ranks, 00:45:00)
