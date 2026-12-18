# flags.sh -- THE shared flag block of the paper's Newton runs.  Every run.sh sources this
# and adds only the flags that define the run (which preconditioner, which alpha, the
# output paths; --sfn 0 everywhere since 2026-09-20, when the saddle-free arm left the
# paper).  This file IS the statement "the outer loop is identical for every method": it
# is the 2026-09-15 A/B's flag block (jobs 3499169/70) minus what defined an arm, minus
# the model-error instrument.
#
# problem: continental albmap_75, real data (Rignot), arctan law with the isaac2015 bounds
FLAGS_PROBLEM="--beta-type 3 --low-bound 3.15e-1 --up-bound 3.15e+14 --scale-bound 1.0 --lbfgs 0 --full-hessian 0"
# outer loop: quadratic forcing eta = min(0.5, rel_g^0.5); Armijo; inner cap 300; strategy
# with the pencil from iteration 0 (stage 2 at 0), the GN -> full switch on rel_g (stage-3
# index -1 so the gradient rule governs), the CG-budget staleness trigger 10 its/decade,
# rebuilds only on that trigger (drift 1e9)
FLAGS_OUTER="--strategy 1 --strategy-qc2 0.3 --strategy-qc3 0.2 --strategy-drift 1e9 --strategy-step 0.03 --strategy-cap2 0.5 --strategy-cap3 0.5 --forcing quadratic --forcing-power 0.5 --strategy-cg-budget 10 --strategy-cg-kmin 8 --strategy-stage2-iter 0 --strategy-stage3-iter -1 --cg-maxiter 300 --optim-maxiter 60"
# the pencil: built from the GN Hessian throughout, sketch budget 8000, the surrogate
# a-priori ellipsoids (Hessian kernel), 50 km cap, window coarsening at 3000 nodes / eps 0.1,
# row balance 0.1, one thread per rank, prior solves via the hypre hierarchy
FLAGS_PENCIL="--pencil-engine 1 --pencil-cache 8000 --pencil-zsolve 3 --pencil-threads 1 --pencil-build-gn 1 --pencil-ell-max-km 50 --pencil-tau-window 0 --pencil-smooth-km 15 --pencil-coarsen-above 3000 --pencil-coarsen-eps 0.1 --pencil-balance 0.1 --apriori-method surrogate --apriori-kernel hessian --zsolve-cheb-rtol 1e-2 --zsolve-hierarchy auto --zsolve-hypre-strong 0.1"
# tolerances live in the ini (state / adjoint / incremental 1e-10; probes 1e-4 by default)
FLAGS_COMMON="$FLAGS_PROBLEM $FLAGS_OUTER $FLAGS_PENCIL"
# per-run knobs (documented here, set in run.sh):
#   --sfn 0                       CG for the full-Hessian phase (1 = saddle-free Lanczos, |T|: R1 only, not in the paper)
#   --pencil-seed <n>             probe seed (default 20260805); R2 passes it explicitly, reps 3-6 vary it
#   --pencil-prec 1|0             the LG-PSF pencil or regularization preconditioning
#   --strategy-stage3-relg 1e-1   the GN -> full switch (both LGPSF arms and REG)
#   --optim-rtol 1e-6             termination on rel_g (REG: --optim-maxiter 25 instead)
#   --save-beta <dir>/beta.petsc --save-beta-iters 1     the bank, every iteration
#   --apriori-dump / --field-dump / LGH_FIT_DUMP          only where a figure needs them
# the PETSc options file (CG outer solve + -log_view): common/ini/petsc.neumann_opt_local_tightface_cg_logview
