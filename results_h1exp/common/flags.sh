# flags.sh -- THE shared flag block of the h1exp Newton runs (dev/H1EXP-PLAN.md section 7).  Every
# run.sh sources this and adds only the flags that define the run; newton_job adds the gamma.
# A COPY of results/common/flags.sh (the 2026-09-15 A/B's block, frozen), changed ONLY in:
#   - FLAGS_PROBLEM drops --beta-type 3 --low-bound --up-bound --scale-bound.  The CLI
#     overrides the ini, so the old block would silently run the ARCTAN law on top of the
#     h1exp ini (beta-type 2, exp); the law, the H1 prior (use-bilaplacian 0, [Stiff] mass
#     2e-7 since D5a, 2026-10-16; 1e-8 before), the heat-flux scale and the fill now come from the ini alone, and every job
#     checks the resolved values in the [CONFIG] line;
#   - --pencil-zsolve 4 (the CHOLMOD prior): the only Z-solve the Laplacian path accepts.
#     The --zsolve-* knobs are kept verbatim; they tune modes 0-3 and are inert under 4;
#   - one qcE target, 0.25, for both the GN and the full-Newton pencil builds (--strategy-qc2,
#     --strategy-qc3; the old block had 0.3 / 0.2).  Nick, 2026-09-26: simplification.
#
# problem: continental albmap_40 since tag H (the ini names albmap_75, the run scripts pass --connfile for albmap_40; albmap_150 in
# the P0 pilot), real data (Rignot), exp law and H1 prior from the ini
FLAGS_PROBLEM="--lbfgs 0 --full-hessian 0"
# outer loop (TAG K, 2026-10-19/20; the design in the maintainer's notes, not public): the forcing
# eta = min(0.5, rel_g^0.5); the own outer CG (--outer-cg 1: p'Hp and r'Pr tested at every iteration, the last
# positive-curvature iterate on negative curvature, GN fallback only at the first CG iteration), stopping on
# |Hp + g|_{M^-1} <= eta |g|_{M^-1} (--outer-cg-norm 1, the gradient's norm); CG cap 300 (a safety cap); the pencil from
# iteration 0 (stage 2 at 0), the GN -> full switch on rel_g < 0.1 (stage-3 index -1 so the gradient rule governs) WITHOUT a
# rebuild; rebuilds by the ECONOMIC rule (--rebuild-rule 1: rebuild when the extra CG work the pencil's staleness has cost,
# at the measured wall per CG iteration, reaches the last build's wall; no tuned constant); qcE target 0.25 in both phases
# (one target: qc2 = qc3); the line search: alpha0 = 1 at every iteration, at most 30 counted halvings (a trial rejected for
# non-finite friction is free), a capped state solve or a non-finite gradient rejects the trial, an exhausted search is a
# FAILURE (exit code 3).  --strategy-drift 1e9 and --strategy-step 0.03 are inert under the economic rule (kept verbatim);
# the tag J trigger's --strategy-cg-budget 10 / --strategy-cg-kmin 8 are dropped (tag J's block, for the record, below).
# Newton cap 250 since 2026-10-10 (Nick; was 60, the albmap_75 reruns of the smallest gammas used 120): never the
# binding limit unless something goes catastrophically wrong -- the wall request is the effective cap
FLAGS_OUTER="--strategy 1 --strategy-qc2 0.25 --strategy-qc3 0.25 --strategy-drift 1e9 --strategy-step 0.03 --strategy-cap2 0.5 --strategy-cap3 0.5 --forcing quadratic --forcing-power 0.5 --strategy-stage2-iter 0 --strategy-stage3-iter -1 --cg-maxiter 300 --optim-maxiter 250 --outer-cg 1 --outer-cg-norm 1 --rebuild-rule 1 --armijo-max-it 30"
# TAG J's outer block, for the record (every run before tag K): the PETSc CG (Euclidean stop, best-residual iterate), the CG-budget
# trigger and a rebuild at the switch, alpha0 0.5 in iterations 0-2, 20 halvings:
# FLAGS_OUTER_TAGJ="--strategy 1 --strategy-qc2 0.25 --strategy-qc3 0.25 --strategy-drift 1e9 --strategy-step 0.03 --strategy-cap2 0.5 --strategy-cap3 0.5 --forcing quadratic --forcing-power 0.5 --strategy-cg-budget 10 --strategy-cg-kmin 8 --strategy-stage2-iter 0 --strategy-stage3-iter -1 --cg-maxiter 300 --optim-maxiter 250"
# the pencil: built from the GN Hessian throughout, sketch budget 8000, window coarsening at
# 3000 nodes / eps 0.1 (250 / 0.3 since tag H), row balance 0.1, one thread per rank, prior solves by the CHOLMOD factor
# (zsolve 4).  TAG G (Nick, 2026-10-03; the ninth-mesh A/B in
# the maintainer's notes, not public): the a-priori ellipsoid is the
# screened-Poisson surrogate's second moment AS IS -- diffusion coefficient a = 2 H eta
# (--apriori-coef 2: the geometric mean of the longitudinal 4 H eta and lateral H eta membrane
# coefficients, so the surrogate blob has the true blob's area in the uniform case), no
# calibration (--apriori-calib 1), no flow stretch (--apriori-ratio 1; tags C-F had 1.67 by a
# ymir default), flagged rows isotropic at the same uniform-limit width (--apriori-fallback
# isotropic; the slice-40 recipe with its 15 km smoothing and 1.3 is gone, so --pencil-smooth-km
# is no longer passed), the window 3.5 sigma of that ellipsoid (= tag F's 5 sigma of the
# calibrated one to 1%; 4 sigma since tag H), and the LG mode ladder WITHOUT the angular cap (--pencil-wedge-ellmax 10:
# the full triangle 2p + ell <= level; tags C-F had ell <= 2).  The 50 km cap on ell stays
# (it bounds the fallback rows' ellipsoid).
# (Tag G, 2026-10-04: --pencil-frame-ceiling / --pencil-frame-floor were kept OUT of the block, off; since tag H the floor
# is 0.3 quadrature spacings and the ceiling stays off, in the block below.)
# TAG H (Nick, 2026-10-11; dev/ROWFIT-REDESIGN.md change 8, dev/CAMPAIGN-PLAN-2026-10-10.md D2): THE TABLE replaces tag G's shared
# ladder, decided after R11 (the table at the albmap_40 MAP: qcE 0.448 / 0.286 / 0.210 at 10 / 25 / 40 against tag G's
# 0.479 / 0.291 / 0.223, nnz -26%, a quarter of the rank-seconds per rung) and the 531-impulse gallery
# (maintainer's notes, not public).  What changes against tag G, all in the row fit: the window at 4 a-priori sigma (3.5) and the
# assembly cut at 4 fitted sigma (6); coarsening above 250 window points at eps 0.3 (3000 / 0.1); the probe ladder in
# steps of 15 (--pencil-k-step 15: rungs 10, 25, 40, ... up to --strategy-kmax 100 while qcE > 0.25; tag G stepped by 5);
# --pencil-ladder-table 1 (every admissible initial guess climbs its own cold LG ladder AND has a fixed-frame entry at every
# level; the best CV entry over {guesses} x {levels} x {fixed, fitted} ships, ties to fewer fitted parameters; no certificate,
# no separate baseline, no full-window re-score, patience 2); the guesses = the a-priori ellipsoid at the SURROGATE MEAN
# (--pencil-apriori-mean 1) and circles of radius h / sigma_max / 3 sigma_max at the node; the frame floor 0.3 quadrature
# spacings at each guess's own centre (--pencil-frame-floor 0.3), no ceiling (no clamp).  A tag G binary does not know
# --pencil-ladder-table (env.sh refuses it: LGA_TAG_STRINGS).  The nine flags after --pencil-wedge-ellmax are the ones that
# differ from tag G; the [CONFIG] check (env.sh lga_check_config) requires every one of them as the binary resolved them.
FLAGS_PENCIL="--pencil-engine 1 --pencil-cache 8000 --pencil-zsolve 4 --pencil-threads 1 --pencil-build-gn 1 --pencil-ell-max-km 50 --pencil-wedge-ellmax 10 --pencil-tau-window 4 --pencil-tau-assemble 4 --pencil-coarsen-above 250 --pencil-coarsen-eps 0.3 --pencil-k-step 15 --pencil-ladder-table 1 --pencil-apriori-mean 1 --pencil-frame-floor 0.3 --pencil-frame-ceiling 0 --pencil-balance 0.1 --apriori-method surrogate --apriori-kernel hessian --apriori-coef 2 --apriori-calib 1 --apriori-ratio 1 --apriori-fallback isotropic --zsolve-cheb-rtol 1e-2 --zsolve-hierarchy auto --zsolve-hypre-strong 0.1 --pencil-qc-fail 1 --pencil-chol-shared 2 --pencil-own-col-repair 1e4"
# the [CONFIG] fields of the table, as lga_check_config requires them (LGA_ROWFIT_CHECK=0 skips them for a development run).  The
# job sources env.sh alone, so env.sh carries ITS OWN COPY of this list (lga_check_config): change both together.
CONFIG_ROWFIT_H="pencil-tau-window=4 pencil-tau-assemble=4 pencil-coarsen-above=250 pencil-coarsen-eps=0.3 pencil-k-step=15 pencil-ladder-table=1 pencil-apriori-mean=1 pencil-frame-floor=0.3 pencil-frame-ceiling=0"
# TAG I (2026-10-12, dev/GLR-MEMORY-REDESIGN.md): the table as in tag H, plus the hard-error cutoff on the shipped fit's qcE
# (--pencil-qc-fail 1: at or above 1 the build failed and the program stops), the fixed sketch ladder (--glr-fixed-ladder 1,
# below) and the prior's factor shared per socket (--pencil-chol-shared 2).  env.sh's [CONFIG] check carries the same tail.
CONFIG_ROWFIT_I="$CONFIG_ROWFIT_H pencil-qc-fail=1 glr-fixed-ladder=1 pencil-chol-shared=2"
CONFIG_ROWFIT_J="$CONFIG_ROWFIT_I armijo-alpha0=1"   # tag J (2026-10-12): the failed-trial fix adds the test knob --armijo-alpha0, asserted at its default
CONFIG_ROWFIT_K="$CONFIG_ROWFIT_J glr-eigsolver=2 outer-cg=1 outer-cg-norm=1 rebuild-rule=1"   # tag K (2026-10-20): ELPA, the own CG, the economic rule (env.sh's lga_check_config carries the same tail)
# TAG G's block, for the record (every paper run before 2026-10-11; the albmap_75 sweep, the wave C / D runs of 2026-10-04..07):
# FLAGS_PENCIL_TAGG="--pencil-engine 1 --pencil-cache 8000 --pencil-zsolve 4 --pencil-threads 1 --pencil-build-gn 1 --pencil-ell-max-km 50 --pencil-tau-window 3.5 --pencil-wedge-ellmax 10 --pencil-coarsen-above 3000 --pencil-coarsen-eps 0.1 --pencil-balance 0.1 --apriori-method surrogate --apriori-kernel hessian --apriori-coef 2 --apriori-calib 1 --apriori-ratio 1 --apriori-fallback isotropic --zsolve-cheb-rtol 1e-2 --zsolve-hierarchy auto --zsolve-hypre-strong 0.1"
# the GLR build (Nick + co-authors, 2026-09-29; dev/archive/GLR-ADAPTIVE-DESIGN.md, dev/archive/GLR-BALANCE-DESIGN.md; the sketch schedule redone
# 2026-10-12, dev/GLR-MEMORY-REDESIGN.md): the adaptive sketch climbs a FIXED LADDER, 4000 -> 8000 -> 16000 -> 32000 -> 48000
# (--glr-ell0 4000, --glr-growth 2, --glr-fixed-ladder 1; EVERY build from 4000, no warm start), stops at the first rung with
# kept <= 0.7 ell (--glr-rho) or at the ceiling 48000 (--glr-ell-max; RANK-CAPPED then).  Tag H's rule (grow while
# saturated, else jump to 1.1 kept / rho, later builds warm-started at prev_kept / rho) made every later build at a capped
# gamma a ONE-SHOT build at 48000 that held three n x ell slabs through the eigensolve: the 3.16e-3 run's out-of-memory
# of 2026-10-11.  The ceiling 48000 dates from 2026-10-02 (the largest ONE-SHOT width that fit 8 nodes on albmap_75; 64000
# ran out of memory, 30000 before); --pencil-cache is unused under --glr-adapt 1.  The BLOCKED sparse matvec (one
# MatMatMult per 256-column tile).  The sparse-matvec nnz balance stays OFF (--glr-balance 0, explicit) in every paper
# run; it is an option only.  Not to be confused with --pencil-balance above, the FIT's row balance, which stays on.  The
# eigensolve grid stays 1D (the 2D grid measured no benefit).
FLAGS_GLR="--glr-adapt 1 --glr-rho 0.7 --glr-ell-max 48000 --glr-ell0 4000 --glr-growth 2.0 --glr-fixed-ladder 1 --glr-matvec-block 1 --glr-matvec-tile 256 --glr-balance 0"
FLAGS_PENCIL="$FLAGS_PENCIL $FLAGS_GLR"
# THE ROW-FIT REDESIGN'S ARMS (2026-10-09; HISTORY since tag H, 2026-10-11: V4 IS the production block above, so appending
# FLAGS_ROWFIT_V4 after FLAGS_PENCIL changes nothing -- R11_rowfit/run.sh, the gate's build-only smoke, still does).  Through
# 2026-10-10 tag G was the paper's configuration and these were under test in R11_rowfit.  The six flags override
# FLAGS_PENCIL's own values (ymir takes the last occurrence of a flag) -- a run that uses them appends them AFTER
# FLAGS_PENCIL and asks the in-job [CONFIG] check for them (LGA_TAU_WINDOW=4, LGA_CONFIG_EXTRA).  Every guess on its own
# cold LG ladder; the a-priori guess centred at the surrogate mean; probe rungs 10, 25, 40, ..., 100; coarsening at 250
# points / eps 0.3; the window at 4 a-priori sigma and the assembly cut at 4 fitted sigma.  Needs a binary built after
# 2026-10-09 (lgpsf-antarctica environment/56-58; lga_require_flags pencil-apriori-mean etc. refuses an older one).
FLAGS_ROWFIT_V2="--pencil-ladder-per-guess 1 --pencil-apriori-mean 1 --pencil-k-step 15 --pencil-coarsen-above 250 --pencil-coarsen-eps 0.3 --pencil-tau-window 4 --pencil-tau-assemble 4"
# the [CONFIG] fields the two arms of R11 require (the G arm states the tag G values through the new binary)
CONFIG_ROWFIT_V2="pencil-tau-assemble=4 pencil-coarsen-above=250 pencil-coarsen-eps=0.3 pencil-k-step=15 pencil-ladder-per-guess=1 pencil-apriori-mean=1"
CONFIG_ROWFIT_G="pencil-tau-assemble=0 pencil-coarsen-above=3000 pencil-coarsen-eps=0.1 pencil-k-step=0 pencil-ladder-per-guess=0 pencil-apriori-mean=0"
# V2 + the row fit's frame bounds (DIAG1, 2026-10-04: a collapsed or overflowed fitted frame is clamped / inadmissible; off in
# tag G).  The ninth-mesh smoke of 2026-10-09 found that the MEAN-CENTRED a-priori guess alone ships a degenerate frame at
# 10-15 probes (qcE 1e9-1e10 at those rungs, fine from 20 on); the frame bounds are the designed guard, so R11's third arm.
FLAGS_ROWFIT_V2FB="$FLAGS_ROWFIT_V2 --pencil-frame-ceiling 1 --pencil-frame-floor 0.1"
CONFIG_ROWFIT_V2FB="$CONFIG_ROWFIT_V2 pencil-frame-floor=0.1 pencil-frame-ceiling=1"
# THE CANDIDATE FOR ADOPTION (Nick, 2026-10-09; dev/ROWFIT-REDESIGN.md change 7): V2 + the robustness fix stated as rules, not a
# clamp -- the smallest fitted semi-axis at least 0.1 local spacings, the fitted ellipsoid inside the window's ball (its
# largest semi-axis plus the centre's displacement within the window radius), and a row whose search has no admissible
# candidate ships its a-priori baseline (--pencil-reject-inadmissible 1; no clamp: ceiling 0).  Validated on the ninth mesh
# (maintainer's notes, not public), then ONCE on albmap_40 (R11_rowfit, ARM=V3) against the MAP run's own ladder.
FLAGS_ROWFIT_V3="$FLAGS_ROWFIT_V2 --pencil-frame-floor 0.1 --pencil-frame-ceiling 0 --pencil-reject-inadmissible 1"
CONFIG_ROWFIT_V3="$CONFIG_ROWFIT_V2 pencil-frame-floor=0.1 pencil-frame-ceiling=0 pencil-reject-inadmissible=1"
# THE TABLE (Nick's design, 2026-10-09 evening; dev/ROWFIT-REDESIGN.md change 8) -- THE CANDIDATE FOR ADOPTION, superseding V3.
# Initial guesses: the a-priori ellipsoid at the surrogate mean, and circles of radius h (the local spacing), sigma and 3 sigma
# at the node (sigma the a-priori ellipsoid's largest semi-axis).  Every guess whose own frame passes the frame rules climbs its
# own cold LG ladder AND contributes a fixed-frame entry (the linear stage at its own frame) at every level; the best
# cross-validation score over the whole table ships, ties to fewer fitted parameters.  No separate baseline (the fixed column
# is the baseline), no certificate, no full-window re-score (the coarsened window is all the fit sees), the frame floor 0.3
# spacings of the quadrature at each guess's own centre, no clamp; a guess whose own frame is inadmissible is not climbed.
# --pencil-ladder-table 1 overrides --pencil-ladder-per-guess; --pencil-reject-inadmissible is moot (not passed).  Needs a
# binary built from the 2026-10-09 evening heads (environment/56-58).
FLAGS_ROWFIT_V4="--pencil-ladder-table 1 --pencil-apriori-mean 1 --pencil-k-step 15 --pencil-coarsen-above 250 --pencil-coarsen-eps 0.3 --pencil-tau-window 4 --pencil-tau-assemble 4 --pencil-frame-floor 0.3 --pencil-frame-ceiling 0"
CONFIG_ROWFIT_V4="pencil-tau-assemble=4 pencil-coarsen-above=250 pencil-coarsen-eps=0.3 pencil-k-step=15 pencil-apriori-mean=1 pencil-frame-floor=0.3 pencil-frame-ceiling=0 pencil-ladder-table=1"
# tolerances live in the ini (state / adjoint 1e-10, incremental 1e-11; probes 1e-4 by default)
FLAGS_COMMON="$FLAGS_PROBLEM $FLAGS_OUTER $FLAGS_PENCIL"
# per-run knobs (documented here, set in run.sh):
#   --sfn 0                       CG for the full-Hessian phase (1 = saddle-free Lanczos, |T|: R1 only, not in the paper)
#   --pencil-seed <n>             probe seed (default 20260805); R2 passes it explicitly, reps 3-6 vary it
#   --pencil-prec 1|0             the LG-PSF pencil or regularization preconditioning
#   --reg-alpha <gamma>           the H1 weight: newton_job's <gamma> argument, never here
#   --strategy-stage3-relg 1e-1   the GN -> full switch (both LGPSF arms and REG)
#   --optim-rtol 1e-5             termination on rel_g, as R2 (REG: capped by --optim-maxiter instead)
#   --save-beta <dir>/beta.petsc --save-beta-iters 1     the bank, every iteration
#   --apriori-dump / --field-dump / LGH_FIT_DUMP          only where a figure needs them
# the PETSc options file (CG outer solve + -log_view): results_h1exp/common/ini/petsc.neumann_opt_local_tightface_cg_logview
