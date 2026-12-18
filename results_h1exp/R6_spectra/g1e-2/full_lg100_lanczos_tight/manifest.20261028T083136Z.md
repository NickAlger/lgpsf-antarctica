# manifest: full_lg100_lanczos_tight

written 2026-10-26T20:22:39Z on login3.stampede3.tacc.utexas.edu by <user>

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
- pair full_lg100 (full_hessian 1, lg100), mode lanczos, cap K 400, gamma 1e-2, seed 20260921, ckpt 100, rhs random, ini inc-rtol (tight, 1e-11), --spectral-stop-rule 0 (runs to K), segments 1
- MAP: $WORK/lgpsf-antarctica/results_h1exp/B1_sweep/g1e-2/beta/beta.petsc

command:

```
ibrun -n 1152 ./ant_map_solve -o $WORK/lgpsf-antarctica/results_h1exp/common/ini/antarctica_options_real_h1exp_albmap75_tacc.ini --reg-alpha 1e-2 --PETSc:file $WORK/lgpsf-antarctica/results_h1exp/common/ini/petsc.neumann_opt_local_tightface_cg_memview --connfile $WORK/ymir-uqice-tagL/example/antarctica/meshes/ymir_albmap_40_noshelves.p8c --lbfgs 0 --full-hessian 0 --load-beta $WORK/lgpsf-antarctica/results_h1exp/B1_sweep/g1e-2/beta/beta.petsc --optim-maxiter 1 --cg-maxiter 300 --strategy 0 --sfn 0 --full-hessian 1 --pencil-prec 1 --pencil-k 100 --pencil-build-gn 1 --pencil-engine 1 --pencil-cache 8000 --pencil-zsolve 4 --pencil-threads 1 --pencil-build-gn 1 --pencil-ell-max-km 50 --pencil-wedge-ellmax 10 --pencil-tau-window 4 --pencil-tau-assemble 4 --pencil-coarsen-above 250 --pencil-coarsen-eps 0.3 --pencil-k-step 15 --pencil-ladder-table 1 --pencil-apriori-mean 1 --pencil-frame-floor 0.3 --pencil-frame-ceiling 0 --pencil-balance 0.1 --apriori-method surrogate --apriori-kernel hessian --apriori-coef 2 --apriori-calib 1 --apriori-ratio 1 --apriori-fallback isotropic --zsolve-cheb-rtol 1e-2 --zsolve-hierarchy auto --zsolve-hypre-strong 0.1 --pencil-qc-fail 1 --pencil-chol-shared 2 --glr-adapt 1 --glr-rho 0.7 --glr-ell-max 48000 --glr-ell0 4000 --glr-growth 2.0 --glr-fixed-ladder 1 --glr-matvec-block 1 --glr-matvec-tile 256 --glr-balance 0 --pencil-zsolve 4 --spectral lanczos --spectral-dir $WORK/lgpsf-antarctica/results_h1exp/R6_spectra/g1e-2/full_lg100_lanczos_tight --spectral-steps 400 --spectral-seed 20260921 --spectral-ckpt 100 --spectral-rhs random --spectral-true-res-every 25 --spectral-stop-rule 0
```
job 3644070 submitted 2026-10-26T20:22:40Z (24 nodes, 1152 ranks, 12:00:00)
