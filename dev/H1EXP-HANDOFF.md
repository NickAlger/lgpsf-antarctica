# H1EXP handoff (state as of 2026-11-07; newest block first)

## >>> START HERE (2026-11-07). The results are final; the RELEASE PACKAGING has started: dev/REPRODUCIBILITY.md. <<<

- The plan for the public release (two levels: figures from data for anyone; reruns with ymir-uqice access), its decisions
  D1-D9 (agreed with Nick) and five slices: `dev/REPRODUCIBILITY.md`.  Slice 1 is done: `reproduce/runs.tsv` (the runs of
  record, their stage, needs and readers), `tools/inventory.py` -> `reproduce/INVENTORY.md` (98 runs of record, 5,375 node-hours;
  tags K / L / M), the README.  Slice 2 is done: `tools/scrub.py` (learns the account details from the records; a scrubbed
  mirror gives the same 73 locked hashes; tracked files clean; the history holds details in 8 commits, for slice 5).
  NEXT: slice 3, the figure data (scrub in place, commit the text record, the TACC-only banks, the Zenodo tarballs).
- `make locked-check` passed on 2026-11-07 (73 files identical); what the locked items read was traced with strace: 10,006 files,
  2.66 GB, all under results_h1exp/.
- No acceptance machinery for reruns (Nick): Newton paths diverge under rounding and rejoin; the reproducer judges against our
  logs.  The gate becomes a smoke run without a verdict.
- F5 (beta iterates) is out of the paper and of locked/; its data goes to Zenodo.  F2 was never run.

## (2026-11-03, evening) 13 paper items LOCKED; locked/ = 73 files + locked_figures_and_tables.{tex,pdf}.

Since the afternoon block below:
- `locked/locked_figures_and_tables.{tex,pdf}`: every locked figure and table with its reference caption and nothing else,
  generated from the wrappers by `tools/locked_document.py` (make locked writes and compiles it; 14 pages, no warnings).  The
  PDF is TRACKED (28 MB, Nick's exception) and reproducible (no dates, fixed id).  It replaced the label-only preview.tex.
- M3 panels give max |phi| over the nodes (lower-case phi = one impulse, Phi = the kernel), not phi(x0).
- OVERLEAF RENDERS WITH pgfplots 1.18 (the laptop: TeX Live 2019, 1.16).  Ellipses drawn in scopes with
  x={(axis direction cs:1,0)} broke there (M3 row C); M1 and M3 now draw every ellipse / circle as a parametric \addplot in
  data coordinates (`tools/tikzfile.py ellipse_plot`).  Use it for any shape inside an axis; ask Nick to check new figures in
  Overleaf (memory overleaf-pgfplots-version).
- The M3 locator is MERGED into the mesh figure (Nick, to save ~half a page): its continent panel is a plain map with M3's
  lettered impulse boxes A..G (black) beside the red 600 km box (`meshes/make_fig.py --map-boxes`; make locked builds
  impulse_gallery first, for its gallery_boxes.txt); locator.py archived; captions cross-reference fig:meshes / fig:gallery.
- Nick has synced Overleaf with all of the above.
- PAUSED / LEFT: F5 (choose among the three beta-iterate prototypes, then TikZ), F2 (presumably dropped), N1 (text only);
  the row-balancing audit is parked until after the paper.  Paper length is a concern (Nick): look for further merges.

### (2026-11-03, afternoon) 13 paper items LOCKED (M1 and M3 + locator added, commit 6ed72ac; locked/ = 75 files).

Both TACC jobs landed and are synced (the data needed an rsync beyond sync.sh: apriori/ and phi_*.petsc); M1 and M3 run on the
anchor MAP by default and are in figures/locked/ and locked/.  M3's panels give max |phi| (lower-case phi = one impulse,
Phi = the kernel).  LEFT: F5 (choose among the three beta-iterate prototypes, then TikZ) and F2 (presumably dropped); N1 is
text.  The block below is the morning's state (its "WAITING ON TACC" part is done).

### (2026-11-03, morning) 11 paper items LOCKED; M1 and M3 built, waiting on two queued TACC jobs; F5 / F2 to decide.

**Layout (reorganized 2026-11-03, commit 7c0449e).**  `figures/locked/<item>/` = the generators of the locked items (with the
code they import), `figures/wip/` = M1 (apriori), M3 (impulse_gallery), F5 (beta_iterates), F2 (strong_scaling),
`figures/archive/` = isaac2015 and superseded.  `locked/` = the deliverable: `overleaf/` (the 35 files, flat; PNGs
untracked), `SHA256SUMS`, `MANIFEST.md` (per item: files, packages, make target, generator, inputs), `preview.tex` (all locked
items in paper order at 390 pt).  `make locked` rebuilds + copies + compiles the preview; `make locked-check` rebuilds and
compares, touching nothing.  `paper/` is reserved for release snapshots (copy `locked/` there at submission).  CONFIG=h1exp is
the Makefile default; build output dirs keep their old names (build/h1exp/fig_*).  Every .tikz goes through
`tools/tikzfile.py` (lines outside the picture end in %: no stray spaces).

**LOCKED (11):** T1 newton table; F1 wall convergence (seeds) + T2; F4 MAP; F6 reg-sweep maps + L-curve + T3; F8 build cost; F7
spectra + PCG + T4 (+ supplementary physical-RHS PCG); probe-count table; F3 area; mesh figure (M40 continent -> 600 km ->
four 200 km zooms; meshes named M40 / M50 / M75 / M150) + T5 (numbers re-checked against the logs); M2 LG modes (updated to
the tag G-M policy: no angular cap, two-column counting rule); M5 window / support (updated to tags H-M: tau_w 4, tau_a 4,
coarsening above 250 at eps_c 0.3).

**WAITING ON TACC (both queued 2026-11-03, ~12 h queue):**
- job 3676035: the a-priori dump at the ANCHOR MAP (I8_apriori/albmap40_anchor; the override variable is BETA, not BETA_IN).
  Sync: `bash common/sync.sh I8_apriori/albmap40_anchor`.  Then M1: `make apriori M1_AP=$PWD/results_h1exp/I8_apriori/
  albmap40_anchor/apriori/ap_b1_ M1_BANK=$PWD/results_h1exp/B1_sweep/g1e-2/beta/beta.petsc M1_FIT=$PWD/results_h1exp/R4_area/
  albmap40/fitdump/fit M1_K=100 M1_NOTE="..."` (make those the Makefile defaults); M3 then also takes M3_AP from it.
- job 3676325: the 7 M3 impulses A..G at the anchor MAP (I7_impulse/albmap40_m3, points_m3.txt).  Sync:
  `bash common/sync.sh I7_impulse/albmap40_m3`.  Then M3: M3_IMP=.../I7_impulse/albmap40_m3, M3_PTS=.../points_m3.txt,
  M3_SEL=0,1,2,3,4,5,6 (the new impulse.txt's indices; check the nodes equal points_m3.txt's), make them the defaults,
  rebuild, show Nick, then move M1 / M3 to figures/locked and add them to LOCKED_TARGETS / LOCKED_FILES + MANIFEST.
- The R4c fit dumps (N = 10 / 25 / 55 / 100, 2.1 GB) are already synced (M1 and M3 use them).

**M1 design (Nick, 2026-11-03):** three panels in the Pine Island 600 km box over log10 beta (viridis): (a) the length-scale
formula ell = sqrt(4 H eta / beta) along the flow, ell / 2 across, centred at the NODE; (b) the screened-Poisson surrogate
(kernel 1 moments, centred at the surrogate mean; flagged rows dashed, isotropic fallback); (c) the fit at N = 100 (the
closest to a ground truth).  1-sigma ellipses, white, 40 km lattice; NO error measure (qualitative).  `make apriori`.

**M3 design (Nick, 2026-11-03; supersedes M4):** rows A..G = impulses 000 PIG trunk (surrogate mean wins), 001 PIG shear
margin (node centre wins), 529 / 014 / 011 / 273 (simple blob -> complicated), 021 (interior spike); columns N = 10 / 25 / 55
/ 100 then the truth (right).  Plotted: row x0 of Phi = M^-1 A M^-1, A the UNSYMMETRIZED row model, spike included (s / m at
x0); each row on its own scale = the truth's max incl. the spike; window ball dotted, fitted ellipse at 4 sigma green, x0 x,
surrogate mean +, faint element edges 0.12 pt + darker ice margin 0.45 pt; Phi(x0) per panel; rows lettered, with a separate
locator map (locator.py).  7 rows + caption fit one page at 390 pt.  `make impulse_gallery`.

**TO DECIDE (Nick):** F5 -- which of the three prototypes (LGPSF iterates; REG at matched Newton iterations; LGPSF vs REG at
matched wall time; `figures/wip/beta_iterates/`) go in, then TikZ.  F2 strong scaling -- never run; no more big TACC runs, so
presumably out of the paper.

**N1 (row-balancing numbers, text only):** `make balance_numbers_h1exp` -> build/h1exp/balance_numbers.txt, now on the paper's
data (R4c + R6 at N = 10 / 25 / 55 / 100).  Quote the MEASURED numbers (before: busiest owner rank 5.1 x the mean fitting
seconds, 24% of the rows carry half; after: 1.47 x realised; rows / bytes moved), not the plan's predicted 1.10.

**PARKED until after the paper (Nick):** why the balanced fit stays slow -- in the maintainer's notes (not public)
(56-79% of the fit wall lies outside the rows' seconds; hypothesis: unbalanced
owner-side work ~ window nodes x N; next: per-phase timers in lgpsf's dist_fit on the laptop).

## >>> START HERE (2026-11-02, late). The read-out is complete; the paper's figures/tables are being finalized for JCP. <<<

Target: JCP (elsarticle preprint, 12pt: \textwidth 390 pt).  Nick copies .tikz / .png / table bodies into Overleaf and rewrites
captions; every paper figure is pgfplots, previewed at 390 pt (12pt article, textwidth=390pt).  DONE (make CONFIG=h1exp <target>):
- F1 wall convergence (paper = repeats): wall_convergence_repeats -> fig_wall_convergence_repeats/wall_convergence_repeats.tikz
  (+ T2 wall_breakdown_body.tex); labels REG-GN, LGPSF-seed1/2/3 (seed2 = rep3), last iterate = 1/2|g^T p| estimate, R12 J at
  1152 ranks.  T1: newton_table (newton_table_h1exp.tex wrapper; #CG; build solves 2 per probe; dashed switch rule).
- F4 MAP: map_paper -> fig_map_paper (3 PNG + map_paper.tikz, vertical bars, units in titles).
- F6 reg sweep: reg_sweep_paper -> maps tikz (gamma 1..1e-3), L-curve tikz (turning-angle corner on 1e-2), T3 body (J_d, J_r
  sci notation).  F8 build cost: build_cost_h1exp -> build_cost_h1exp.tikz (data verified vs logs).
- F7 spectra: spectral -> spectral_eigs.tikz (2x2), spectral_pcg.tikz (random RHS only; physical RHS = supplementary
  spectral_supp_fig, no new runs), T4 t4_gn_body.tex (kappa_0 only, qcE column; kappa_1 kept in R6_spectra/t4_kappa.csv).
- Probe table: probe_sweep_paper (N x qcE|nnz x A1,A2,B; held-out check in caption).
- F3 area: area_scaling_h1exp -> area_map.tikz + area_map_continent.png + area_table_body.tex (compact; side by side).
- Diagnostics recorded: R4_area/qc_diagnostics (location explains the area trend), R9_mesh/support_diagnostics (inconclusive).
- Rank dependence of J = the known solver frame (compare only at one rank count).
NEXT (not done): T5 mesh table to pgfplots/paper format; the M figures (lg_modes, window_support); collaborator PDF
(build/h1exp/collab/h1exp_preliminary_2026-11-02.*) refresh.  Laptop: 13 GB -- cap memory (ulimit -v) on every run.

## >>> START HERE (2026-11-01). Every tag M rerun, the discs and R9 are back and synced; R12 is rerun at 1152 ranks. <<<

- FOUND: J at a fixed beta depends on the rank count.  R12 (12 nodes / 576 ranks) gave misfit 1571.420 at the MAP; every
  1152-rank run loading the same file prints 1571.452 (tag K and tag M alike; regularization identical to 9 digits; the
  1e-10 / 1e-12 tolerance pair moves J by only 5e-8).  The laptop golden runs already showed it (n = 1: 7.695867, n = 4:
  7.691326).  Cause not found.  Nick: rerun R12 at the Newton runs' rank count -- run.sh now 24 nodes (NODES= knob); the
  576-rank results are kept as results_h1exp/R12_cost_eval_n576/ (move the TACC copies the same way before submitting).
- READ-OUT DONE 2026-11-01 (all but F1): F7 / T4 rebuilt (LGPSF100 kappa_0 at 1e-2 = 125, was 2303; kappa monotone in N at every
  gamma; the full-Hessian LGPSF100 spectrum in); the probe table (0.125 at 100 for every seed); F3 and T5 generated (make
  CONFIG=h1exp area_scaling_h1exp mesh_table_h1exp).  Node order verified for all R9 runs (verify_order, 1e-11 km) and the discs
  (regularization term equal to 16 digits; r2000 not checked: too big for the laptop).  Nick: F3 and T5 presented as planned.
  Diagnostics recorded: results_h1exp/R4_area/qc_diagnostics (per-row qcE maps: location explains the size of the variation
  across discs, a smaller systematic domain effect up to ~0.03 remains -- Nick: a mechanism we can claim) and
  results_h1exp/R9_mesh/support_diagnostics (rows with |D| < N/2: inconclusive beyond C150).  The rank dependence of J is the
  known solver frame (maintainer's notes, not public), not a bug.
- 2026-11-02: R12 at 1152 ranks in (28 / 30; the anchor's it33_tight and rep4's it36_tight lost to a node / a /work2 I/O error, not
  needed).  J matches the Newton logs; prod -> tight shifts every J by 3.0e-7.  J* = rep3's last iterate 1915.85409160528684; rep4's
  last +1.5e-10, the anchor's +3.2e-7.  F1 and the repeats figure use it (make_fig.py --jfull; make CONFIG=h1exp wall_convergence
  builds both).  Each run's LAST iterate is drawn from the 1/2|g^T p| estimate (--last-estimate; Nick 2026-11-02: below ~1e-7
  the reference J* is not reliable -- the anchor sits 3.2e-7 above rep3 with only 1.5e-8 left to its own minimum).
  Collaborator PDF: build/h1exp/collab/h1exp_preliminary_2026-11-02.pdf.  THE READ-OUT IS COMPLETE.
- Read-out so far: the guard repaired one row in every seed-20260805 fit at 100 probes (R4c x2, FR a/b, all seven LGPSF100
  spectra), none elsewhere; qcE at 100 is 0.125 (was 0.42).  Discs qcE 10/25/55/100: 0.46-0.50 / 0.27-0.30 / 0.15-0.17 /
  0.10-0.12.  R9 qcE at 55: C150 0.12, B75 0.16, B50 0.17 (A40 0.17).  TODO: verify_order on R9 + discs; F1 (with the new
  R12), F7, T4, the probe table, F3, T5; whether to investigate the rank dependence (laptop, small mesh, n = 1/2/4).

## >>> START HERE (2026-10-30, night). Discs + R9 inputs APPROVED; r300 laptop smoke running; then the TACC block. <<<

- Queued on TACC (tag M): T4 lg100 x4, R6a gn/full lg100, R8 gn lg100, R4c x2, FR x3, R12 x30 (job ids in the 2026-10-28 block).
  When they land: sync R6_spectra/g*, R4_area, R11_rowfit, R12_cost_eval; read out ([PENCIL-OWNCOL] one repaired row; qcE ~0.12 at
  100; F7/T4 LGPSF100; F1 J - J* from R12).
- Area + mesh studies (dev/AREA-MESH-PREP-2026-10-30.md, D20): discs re-cut at --maxaspect 40 (R4_area/inputs/meshes40/*.p8c,
  untracked) + betas; R9 = C150 (R9_mesh/inputs/meshes/albmap150_recipe.p8c, untracked) / B75 / B50 + betas (restrict_beta
  --outside nearest); scripts updated (49f4af0).  Smoke: r300.sh (maintainer's notes, not public; run/run.log;
  expect the sweep lines and "node order: IDENTICAL").  Then TACC: rsync the two meshes dirs to $WORK/lgpsf-antarctica/results_h1exp/
  (same paths), git pull, `RUNGS="r300 r500 r1000 r2000" bash R4_area/run.sh`, `bash R9_mesh/run.sh` (9 jobs).
- SUBMITTED 2026-10-30 night: R9 3664178-3664186 (9 jobs; a second submission was refused by the manifest guard), the discs
  3664204 (r300, 1 node) / 3664205 (r500, 2) / 3664206 (r1000, 4) / 3664207 (r2000, 14).  On TACC the old tag G disc runs
  (2026-10-07, jobs 3573634-37, albmap_75 discs) were moved to R4_area/r*_tagG first.  Sync later: R4_area, R9_mesh.
- Also this session: the guard (tag M), the [COST-FULL] line, the F1 J - J* estimate, T1 cut-row fix, the switch-iteration fix,
  the representative run = rep3 (median by wall), the Bebop plan (deferred).

## >>> START HERE (2026-10-30, evening). AREA + MESH STUDY PREP STARTED: dev/AREA-MESH-PREP-2026-10-30.md. <<<

The tag M runs (block below) are queued.  Meanwhile the R4 discs and R9 are being prepared on albmap_40 (laptop: the disc cut,
coordinates, the MAP restricted / interpolated, the two scripts; then TACC commands).  Decisions (Nick): R9 meshes 150 / 75 / 50
(40 = R4c), T5's LGPSF kappa at N = 55, the beta inputs may be committed.  Record and steps: dev/AREA-MESH-PREP-2026-10-30.md.  PAUSED the same evening: the mesh study's meshes await Nick (B150's coastal features vs C150's shared outline; see the
prep doc's last section); the discs are ready apart from a smoke test and copying their meshes to TACC.

## >>> START HERE (2026-10-28, evening). TAG M (`paper-det-M`) IS CUT: tag L + the own-column repair.  THE 100-PROBE RUNS ARE REDONE ON IT. <<<

Why: one row's 100-probe fit (seed 20260805, the gamma 1e-2 MAP) shipped half of a cancelling spike/kernel pair (diagonal -0.22,
truth ~1e-10): R4c / FR qcE 0.42, LGPSF100's 0.0027 eigenvalue and kappa_0 2303.  Record and decision (guard B, c = 1e4 x the
global median |own-column entry|): `dev/BADROW-GUARD-2026-10-28.md`.  Tags: ymir h1exp 3310047d (the repair 5f5c01ab + [COST-FULL], the cost at 17 digits,
2026-10-29; the tag was moved there before anyone fetched it), lgpsf ab835f5, lgpsf-hessian 20fa369, ellipsoid_tree b96414c.  Laptop: lgpsf 247/247 + the MPI gate (global median = serial, bitwise, n = 1/2/4);
lgpsf-hessian 15/15; ymir ninth-mesh gate at the default: 0 repaired rows, the path within the n = 4 spread of the tag K/L
reference and of a repair-off control (18 its, final 5.175690e+01, builds 0 and 9, CG 101); provoked (1e-12): 11 of 15 rows
repaired, runs normally (maintainer's notes, not public).  Completed runs stand: no production build
used more than 45 probes; the guard is calibrated not to fire there (largest harmless 441 x median in 20 dumps, failure 2.8e6).
Scripts: environment/82-84; env.sh defaults to the tag M trees and checks `pencil-own-col-repair=10000` and `[PENCIL-OWNCOL]`;
flags.sh passes `--pencil-own-col-repair 1e4`; run.sh guards *-tagM; `retire_k100_tagL.sh`.

THE TAG M BLOCK (Nick, TACC):

    scancel 3652229                                                   # the held full_lg100 tight: rerun on tag M
    cd $WORK/lgpsf-antarctica && git pull
    bash environment/82_tagM_worktrees_LOGIN_NODE.sh                  # login node: worktrees ymir-uqice-tagM, lgpsf-hessian-tagM, lgpsf-tagM
    idev -N 1 -n 48 -m 120
    bash $WORK/lgpsf-antarctica/environment/83_build_tagM_IDEV.sh 2>&1 | tee $WORK/build_tagM.log   # expect "all required strings present"
    bash $WORK/lgpsf-antarctica/environment/84_ctest_tagM_IDEV.sh 2>&1 | tee $WORK/ctest_tagM.log   # lgpsf-hessian 15/15
    exit
    cd $WORK/lgpsf-antarctica/results_h1exp/G0_gate && sbatch gate.slurm   # skx-dev; against gate_n4_tagK.log (same machine)

The tag M gate (job 3659827, 2026-10-30): FAIL on the Newton count alone (18 vs the tag K TACC gate's 15; final 5.175690e+01
equal, builds 0 and 9 equal, [PENCIL-OWNCOL] 0 repaired in both builds).  The path is the laptop's 18-iteration one to <= 4e-5
(the two n = 4 paths part near iteration 12).  Nick passed it by hand; verdict.sh now accepts the Newton count within +-2 of the
same-machine reference OR of the laptop reference (the two known paths), and its re-run on the gate log gives PASS with the
tag M binary's sha256 00cf0929... (the Newton jobs check that).

SUBMITTED 2026-10-30 (Nick): retire_k100_tagL.sh, T4 gn_lg100 x 4, R6a gn / full lg100 tight, R8 gn lg100 PCG, R4c x 2 (~545 SU).
Then (2026-10-30, the SUs settled; Bebop port deferred): FR x 3 and
R12 x 30 submitted too.  Jobs: T4 lg100 3659899 (1e0) / 3659900 (1e-1) / 3659901 (1e-2) / 3659902 (1e-3); R6a / R8 at 1e-2
3659903, 3659904, 3659907; R4c 3659916-3659917; FR 3661173-3661175; R12 3661176-3661205 -- all pending at submission.
(Superseded:) NOT YET (Nick to discuss SU use with colleagues first): FR x 3 (~55 SU) and R12_cost_eval (~35-60 SU).  Until FR reruns, the probe
table's FR columns at 100 probes are tag L (the bad row; moved to R11_rowfit/fr_*_sweep_V4_tagL by the retire script); until R12
runs, F1's late J - J* points stay the 1/2 g^T p estimate.

After the gate PASSES (the reruns, ~450-500 SU; dev/CAMPAIGN-PLAN-2026-10-10.md D19):

    cd $WORK/lgpsf-antarctica/results_h1exp && bash retire_k100_tagL.sh   # the tag L 100-probe runs -> *_tagL
    source common/map.env && LGA_RES=$PWD; lga_map; R=R6_spectra/run.sh
    for g in 1e0 1e-1 1e-2 1e-3; do PAIR=gn_lg100 GAMMA=$g BETA=$MAP_BETA MODE=lanczos INC_RTOL=1e-4 K=200 RHS=random SEGMENTS=1 RESTART=0 WALL=05:00:00 bash $R; done   # T4 x 4
    for h in gn full; do PAIR=${h}_lg100 GAMMA=1e-2 BETA=$MAP_BETA MODE=lanczos INC_RTOL=tight K=400 RHS=random SEGMENTS=1 RESTART=0 WALL=12:00:00 bash $R; done   # R6a x 2
    PAIR=gn_lg100 GAMMA=1e-2 BETA=$MAP_BETA MODE=pcg K=300 RHS=random SEGMENTS=1 RESTART=0 WALL=12:00:00 bash $R   # R8
    bash R4_area/run.sh                                               # R4c x 2 (albmap40, albmap40q1100)
    for r in "fr_a 20260805" "fr_b 20260805" "fr_c 20261805"; do set -- $r
      PARTITION=skx NODES=24 WALL=04:00:00 BETA=$MAP_BETA K=10,25,55,100 OUT=$1 PSEED=$2 bash R11_rowfit/run.sh; done   # FR x 3
    bash R12_cost_eval/run.sh                                         # R12: J at 17 digits at the last 5 iterates of the 3 seeds, 2 tolerances (30 jobs x 12 nodes, ~40 SU)

Read-out: `[PENCIL-OWNCOL]` in every log (repaired rows; at the 100-probe builds of seed 20260805 one row, 274477, is
expected to be repaired); R4c / FR qcE at 100 probes ~0.12-0.13; LGPSF100's smallest eigenvalue and kappa back in line.

## >>> START HERE (2026-10-28). Waves B-C read out for launch failures: 37 good, 6 running, 6 to resubmit; the launch watchdog is in. <<<

**What happened.** /work2 returned I/O errors to the dynamic loader at `ibrun` start-up (libpetsc / libymir / libmangll:
"cannot read file data: Input/output error").  When every rank failed, ibrun exited at once (3644047: env.sh unreadable;
3644070: exit 255).  When only SOME ranks failed, the rest waited in MPI start-up forever and the job's watcher kept waiting
for a [CONFIG] line: 3644066 (7.6 h), 3644073 (3.0 h), 3644080 (2.1 h) -- cancelled by Nick -- and 3644059 (TIMEOUT at its
5 h wall); ~17.6 h x 24 nodes = ~420 node-hours.  env.sh's ldd retry runs on the head node before the launch, so it cannot
see this.  **The fix (2026-10-28): `lga_launch` in common/env.sh**, used by R6_spectra/run.sh, common/newton_run.sh and
common/oneshot.sh: a start-up I/O error before [CONFIG] kills the attempt (its log kept as `<log>.launchN`) and relaunches
after 60 s; no [CONFIG] 20 min after the first attempt = LAUNCH FAILURE, the job cancels itself (exit 4); an exit before
[CONFIG] with no such error is not retried; after [CONFIG] the configuration watcher as before.  Laptop test with a stub
ibrun (start normally / I/O error and hang, then start / always fail / hang silently / early crash / config mismatch): all
six as intended.  Not exercised on TACC yet: that killing an attempt takes its remote ranks down (if not, they idle until
the job ends).  The detection matches exactly the five failed logs of this wave and none of the good ones.

| status | runs |
|---|---|
| good (37) | R2 rep3 (converged, 30 its, 6.2 h), rep4 (40 its, 6.6 h); FR a/b/c; I3 map/it00/it07/it19/it27; R4c both; T4 1e0 (5), 1e-1 (4), 1e-3 (4); 1e-2: T4 column (5), GN tight (5), full lg25 / lg55 tight |
| running at the sync (6) | full_reg tight (3644072); PCG random lg10/25/55/100, PCG gradient lg55 |
| resubmit (6) | g1e-1/gn_lg10_lanczos (T4), g1e-3/gn_lg25_lanczos (T4), g1e-2/full_lg10_lanczos_tight, g1e-2/full_lg100_lanczos_tight, g1e-2/gn_reg_pcg_random, g1e-2/gn_reg_pcg_gradient |

**D7 revised (Nick, 2026-10-28): the spectra run a FIXED 400 Lanczos steps, no extension; F7 draws every converged Ritz
value (bound < |mu - 1| / 10), drops the unconverged ones, and reports the count.**  Measured at 400 steps (gamma 1e-2):
~320 converged per run (gn REG 332; LGPSF 318-321, of them 73-111 below 1); the first unconverged value is at rank 235-300 of
the deviations.  (A stricter absolute test, bound < 1e-2 -- the `conv` column of `spectra.py ritz` -- gives 139-220; it is not
F7's.)  figures/locked/spectral/make_fig.py does this now (and lg50 -> lg55, D17).  The extension budget of section 3a is void.

**Resubmitted 2026-10-28 (Nick, at 7c0bf79, the new launch code in every body):** 3652223 g1e-1/gn_lg10_lanczos (T4),
3652225 g1e-3/gn_lg25_lanczos (T4), 3652226 g1e-2/full_lg10_lanczos_tight, 3652229 g1e-2/full_lg100_lanczos_tight,
3652230 g1e-2/gn_reg_pcg_random, 3652231 g1e-2/gn_reg_pcg_gradient -- all pending at submission.

Laptop only: the synced copies had tag G files mixed in (retire_waves_tagG.sh had not been run here); moved to
`R6_spectra/g1e-2_tagG/` and `I3_dump/tagG/`.

## >>> START HERE (2026-10-27). WAVES B-C SUBMITTED ON TAG L: 50 jobs, all pending at submission. <<<

Nick ran the block (retire_waves_tagG.sh first; R2 with WALL 12 h, FR with WALL 4 h; waveD's dry run checked: 44 jobs, no skips):

| what | jobs | IDs |
|---|---|---|
| R3 REG, 1e-2 (24 x 48 h) | 1 | 3643997 |
| R2 seeds 20261805 / 20262805 (reps 3, 4) | 2 | 3644000-3644001 |
| FR fr_a / fr_b (seed 20260805) / fr_c (20261805), 10/25/55/100 | 3 | 3644005-3644007 |
| I3 map, it00, it07, it19, it27 (12 nodes) | 5 | 3644033-3644037 |
| R4c albmap40, albmap40_qc1100 | 2 | 3644038-3644039 |
| T4 gamma 1e0 / 1e-1 / 1e-3 (reg, lg10, lg25, lg55, lg100) | 15 | 3644040-3644050, 3644057-3644061 |
| gamma 1e-2: T4 column (5), spectra R6a + R7 tight (10), PCG R8 (7) | 22 | 3644051-3644055, 3644062-3644082 |

The 256-node cap runs ten 24-node jobs at a time.  Read-outs as groups land (`sync.sh <dir>`): R3 / R2 against B1_sweep/g1e-2
(T1, F1, T2); FR: rows changed, qcE spread (D6); R4c: the probe sweep; T4: the kappa table; spectra: the converged count at 400
steps (no extension: D7 revised 2026-10-28, see START HERE 2026-10-28); PCG: the type-1 curves.  Not yet: the R4
discs (re-cut from albmap_40), R9.

## >>> START HERE (2026-10-26, evening). GAMMA 1e-2 ADOPTED; THE TAG L GATE PASSED -- SUBMIT THE MONDAY BLOCK BELOW AS IT IS. <<<

- Tag L built on TACC (environment/81: all required strings, one libcholmod, libelpa, libHYPRE): binary sha256
  9b22befd0ac9b243165259584adee86dad4b4abf810275ec86c498c5171635e3.  The gate (job 3641791): PASS against TACC's tag K gate log --
  final 5.175690e+01, builds 0 and 9, Newton 15 = 15, CG 88 vs 90, R-consistency 2.843e-16, reg-solve=1, 0 CHOLMOD
  regularization solves (the LGPSF path is untouched).
- gamma 3.16e-3 (job 3638609): CONVERGED, 37 Newton its, 8.9 h -- all seven sweep points converged on tag K.
- Read-out A (2026-10-26): the tag K L-curve (build/h1exp/fig_reg_sweep/lcurve_h1exp.pdf) bends without a sharp corner; the
  spline's maximum curvature is at 0.0075, the discrete curvature (turning per arc length, Menger) peaks at 1e-2; the MAP renders
  (beta_maps_h1exp_*).  **Nick adopted gamma = 1e-2**; B1_sweep/g1e-2 is the MAP of record (common/map.env).  Record:
  results_h1exp/B1_sweep/readout_B_prelim.md.
- The tag L sequence and the waves-B-C notes below are DONE / current; only the Monday block remains.

## >>> (earlier, 2026-10-26) WAVES B-C READY TO SUBMIT TOGETHER (Monday early morning), once 3.16e-3 has landed and Nick confirms gamma 1e-2. <<<

What changed for it (2026-10-26; Nick's decisions in dev/CAMPAIGN-PLAN-2026-10-10.md D17, section 3a, the wave C table):
- every fixed probe-count sweep uses 10 / 25 / 55 / 100 (55 a ladder rung); FR at 10 / 25 / 55 / 100 on skx, 24 nodes, two runs
  with the same seed and one with another (D6);
- F7 = three panels: GN PCG | GN spectra | full-Hessian spectra; R6a x 8 (GN and full x 4 probe counts), R7 x 2 (REG, GN and
  full), R8 x 7 (GN only: 5 random right-hand sides, 2 physical); T4 GN only;
- scripts moved to albmap_40 / 24 nodes on tag K: R6_spectra/run.sh (--connfile, 24 nodes, any lgN), table.sh (lg55, 5 h),
  R4_area/run.sh (albmap40 rungs, default), I3_dump/run.sh (--connfile, 12 nodes), waveD.sh (sweep albmap40, spectra K 400 /
  12 h, lg55); common/map.env: LGA_FN_ITER 21, LGA_F5_ITERS "0 7 19 27" (the tag K 1e-2 run; bank .itNN = iterate NN);
- retire_waves_tagG.sh moves the tag G outputs (R6_spectra/g*, I3_dump/map, it*) aside: table.sh / waveD.sh would otherwise
  SKIP those names silently;
- laptop smoke on tag K (ninth mesh, n = 4): Lanczos LGPSF + REG, PCG, the fit sweep, the I3 dump, REG Newton -- all exit 0.
- NOT in this batch: the R4 discs (re-cut from albmap_40 first, then a coordinates job), R9 (interpolated inputs to commit),
  I7 / I8.  waveB.sh is obsolete (the old WAVES-PLAN wave B): do not run it.

TAG L FIRST (2026-10-26, D18: REG preconditioning by the exact CHOLMOD factor; ymir h1exp 7deedebc, tag paper-det-L; the
libraries unchanged).  env.sh now points at ymir-uqice-tagL and requires reg-solve=1; B1 / R2 / R3 refuse anything but *-tagL.
Before Monday, on TACC:

    cd $WORK/lgpsf-antarctica && git pull
    bash environment/80_tagL_worktrees_LOGIN_NODE.sh                 # login node: ymir-uqice-tagL; the libraries' tag K trees verified
    idev -N 1 -n 48 -m 120
    bash $WORK/lgpsf-antarctica/environment/81_build_tagL_IDEV.sh 2>&1 | tee $WORK/build_tagL.log   # expect "all required strings present"
    exit
    cd $WORK/lgpsf-antarctica/results_h1exp/G0_gate && sbatch gate.slurm   # skx-dev; judged against gate_n4_tagK.log (same machine)

The gate should reproduce tag K's TACC gate (the LGPSF path is unchanged).  Its PASS names the tag L binary's sha256; R3 (which
reads the verdict at its start) refuses to start without it, so submit the Monday block only after the PASS.  Laptop validation of the change (2026-10-26): the two inverses agree to the
printed digits; REG Newton paths agree up to n = 4 noise (two Krylov runs part at the same iterate); a REG CG iteration ~2%
cheaper; the ninth-mesh LGPSF gate reproduces the tag K laptop reference exactly, with 0 CHOLMOD regularization solves.

THE MONDAY BLOCK (login node; ~50 jobs with the 60-submitted cap; the 256-node cap runs ten 24-node jobs at a time):

    cd $WORK/lgpsf-antarctica && git pull
    bash results_h1exp/retire_waves_tagG.sh          # expect R6_spectra/g1e-2 -> g1e-2_tagG, I3_dump/{map,it*} -> I3_dump/tagG/
    cd $WORK/lgpsf-antarctica/results_h1exp
    bash R3_reg_baseline/run.sh 1e-2                              # REG, 24 x 48 h -- first: the longest
    WALL=10:00:00 bash R2_newton_fn/run.sh 1e-2                   # two seeds (REPS "3 4": 20261805, 20262805)
    MAP=$WORK/lgpsf-antarctica/results_h1exp/B1_sweep/g1e-2/beta/beta.petsc
    for r in "fr_a 20260805" "fr_b 20260805" "fr_c 20261805"; do set -- $r
      PARTITION=skx NODES=24 WALL=03:00:00 BETA=$MAP K=10,25,55,100 OUT=$1 PSEED=$2 bash R11_rowfit/run.sh; done   # FR x 3
    DRY=1 PARTS="dump sweep table spectra pcg" bash waveD.sh      # look first: 5 + 2 + 20 + 10 + 7 jobs
    PARTS="dump sweep table spectra pcg" bash waveD.sh            # I3, R4c, T4, R6a + R7, R8

Expected cost (section 3a): ~3,900 SU (3,500-4,700), REG 1,152 of it.  Read-outs as they land: `sync.sh <dir>`.

## >>> START HERE (2026-10-25). SIX OF SEVEN SWEEP POINTS IN ON TAG K; 3.16e-3 RESUBMITTED (job 3638609). <<<

- 1e0 / 3.16e-1 / 1e-1 / 3.16e-2 (jobs 3635005-3635008): all CONVERGED, 19-23 Newton its, 1.7-3.4 h, 4-5 builds (24-33% of the
  wall), every rebuild decision consistent, no INDEFINITE_PC; each faster than tag I's run at the same gamma (2.0-3.8 h).
- 3.16e-3 (job 3635009) died at launch on a /work2 I/O error on node c492-044 (35 ranks could not read libymir / libp4est);
  kept as `B1_sweep/g3.16e-3_launchfail_3635009/`; resubmitted as job 3638609 (24 nodes, 48 h).
- Read-out: `results_h1exp/B1_sweep/readout_B_prelim.md`.  NEXT: when 3638609 lands, sync and read out; then the L-curve on
  tag K and read-out A (Nick names gamma); then REG and waves B-D.
- Laptop: tag I's slurm files for the five gammas were in the tag K folders after the sync; moved to `g*_tagI/`.

## >>> START HERE (2026-10-24). gamma 1e-3 CONVERGED ON TAG K; THE REST OF THE SWEEP IS QUEUED (jobs 3635005-3635009). <<<

- gamma 1e-3 (job 3627420): CONVERGED in 89 Newton its, 26.3 h, rel_g 6.9e-8; no INDEFINITE_PC; 7 builds (all at the 48,000
  ceiling, 31% of the wall), every decision consistent; switch at 30, negative curvature in 37 solves over iterations 30-70
  (rel_g 0.072 -> 2.5e-3 in short steps), then 19 iterations to the end.  Tag J's run (3594560) had stopped at iteration 80
  (44.4 h) on the qcE hard error (1.84 >= 1), not at its wall.  Read-out: `results_h1exp/B1_sweep/readout_B_prelim.md`.
- Queued 2026-10-24 (24 nodes each): 1e0 3635005, 3.16e-1 3635006, 1e-1 3635007 (12 h), 3.16e-2 3635008 (24 h), 3.16e-3
  3635009 (48 h).  NEXT: as they land, `sync.sh B1_sweep/g<gamma>` and the same read-out; then the L-curve on tag K and
  read-out A (Nick names gamma); then REG and waves B-D.
- Laptop: the sync merged tag J's slurm files into `B1_sweep/g1e-3/`; moved to `g1e-3_tagJ/` (synced in full 2026-10-24).

## >>> START HERE (2026-10-21). TAG K PASSED THE GATE AND gamma 1e-2; gamma 1e-3 IS QUEUED (job 3627420, 24 nodes, 48 h). <<<

- The gate G0 (job 3623128): PASS, re-evaluated by hand after a verdict.sh fix (9b6d9e9): the same MAP as the laptop (5.175690e+01)
  and the same builds (0, 9), in 15 Newton iterations against 18 -- the paths part by round-off from iteration 10, so the Newton
  count is now judged (+-2) only against the same machine's reference, `G0_gate/gate_n4_tagK.log` (kept on TACC).  Before it, the
  idev smoke caught an env.sh bug (unescaped brackets in LGA_TAG_STRINGS refused the tag K binary; 564c5b8) and confirmed ELPA
  runs (`[GLR-DIAG] elpa2 ... grid 2 x 2`, eigenvectors orthonormal to 1.75e-14).
- gamma 1e-2 (job 3623136): ALL GUARDRAILS PASS -- CONVERGED in 35 Newton its, 4 builds (tag J 8), build wall 36% (65%), total
  20,675 s = 5.7 h (8.6 h), 275 CG (204), node-0 98.2 GB.  First in production: a reference solve on negative curvature (r0 = 0,
  rebuilds early, as intended) and `[STATE-FAIL]` trials rejected by the line search.  Read-out: `results_h1exp/B1_sweep/
  readout_B_prelim.md` (tag K section).
- NEXT: when 3627420 lands, `common/sync.sh B1_sweep/g1e-3` and the same read-out (the run tag J lost to INDEFINITE_PC); then the
  other five gammas.
- Laptop note: the sync merges into an existing directory -- the laptop's `B1_sweep/g1e-2/` held tag J's files; its slurm files
  moved to `g1e-2_tagJ/`, and the whole tag J run was re-synced there (2026-10-21).

## >>> START HERE (2026-10-20). TAG K (`paper-det-K`) IS CUT: ELPA + delta 2e-7 + the Newton-loop redesign; THE WHOLE CAMPAIGN IS REDONE ON IT. Next: Nick's TACC block below (retire, build, gate, then gamma 1e-2 as the first campaign run AND the check of the production rebuild timing). <<<

**Tag K** (all four repos, pushed): ymir `ea17c718` (h1exp), lgpsf-hessian `7b81e91` (main), lgpsf `fef583e`, ellipsoid_tree
`b96414c`.  Against tag J:
- ELPA is the GLR's eigensolver (the 1e-3 `DIVERGED_INDEFINITE_PC` was MKL pdsyevd's non-orthonormal V; `ELPA-ADOPTION.md`).
- delta = 2e-7 km^-2 (D5a; the ini, env.sh's checks) -- a NEW configuration: every MAP, the L-curve, everything is redone.
- The outer loop (ymir example/antarctica; design and laptop gates: the maintainer's notes (not public);
  the docs: `docs/model/newton_cg.tex`):
  - the own outer CG (`--outer-cg 1`): p'Hp and r'Pr tested at every iteration, the last positive-curvature iterate on negative
    curvature, GN fallback only at the first CG iteration; it stops on the gradient's M^-1 norm (`--outer-cg-norm 1`); one monitor
    line per iteration in PETSc's layout;
  - the line search: alpha0 = 1 at every iteration, 30 counted halvings (a non-finite-friction trial is free), a capped state solve
    or a non-finite gradient rejects the trial, an exhausted search is a FAILURE: `[NEWTON] status: FAILED`, exit code 3, and the job
    fails ("LINE SEARCH FAILED");
  - the economic rebuild rule (`--rebuild-rule 1`): rebuild once the CG iterations the preconditioner's staleness has cost (over the
    build's reference rate), at the measured wall per CG iteration, reach the last build's wall; no rebuild at the GN -> full switch;
    `[REBUILD]` / `[STAGE]` lines; no tuned constant.  The tag J trigger (10 its/decade after 8 its) is gone from the flag block.
- The gate G0 is MODERNIZED (Nick, 2026-10-20): ONE run, the paper's configuration end to end on the ninth mesh (gamma 1e-2, rel_g
  1e-5), with the rule on its deterministic clock (`--rebuild-clock 1`: a CG iteration costs 1, a build 60) so the path is comparable
  across machines; judged against the laptop run (final cost 1e-5, the SAME build iterations 0 and 9, kept rank, Newton +-2).
- The allocation is no longer in the repository: `export SBATCH_ACCOUNT=<allocation>` (in ~/.bashrc on TACC) before any sbatch;
  submit.sh refuses without it.

**THE TACC BLOCK (Nick):**
(2026-10-20, later: the first pass of 77-79 ran on the WRONG trees -- `$WORK/ymir-uqice-K` and `$WORK/lgpsf-hessian-K` already existed
from environment/68 at `diag-basis-K`, and 77 skipped existing directories; 79's CMake warned "Manually-specified variables were not
used: ELPA_ROOT LGH_WITH_ELPA" and its tests passed on the old pre-ELPA library.  Nothing of that pass is tag K.  FIXED: the tag K
worktrees are `ymir-uqice-tagK` / `lgpsf-hessian-tagK`, 77 refuses an existing directory that is not at `paper-det-K`, 79 refuses a
configure without ELPA and a test_glr without libelpa.  Re-run 77, 78, 79 after `git pull`; the old -K diagnostic trees stay.)
1. Login node: `cd $WORK/lgpsf-antarctica && git pull` (main has tag K since 2026-10-20); `bash results_h1exp/retire_tagJ.sh`
   (the seven sweep runs and the tag J gate outputs -> *_tagJ); `bash environment/77_tagK_worktrees_LOGIN_NODE.sh`.
2. `idev -N 1 -n 48 -m 120`; `bash $WORK/lgpsf-antarctica/environment/78_build_tagK_IDEV.sh 2>&1 | tee $WORK/build_tagK.log` (it
   REFUSES a binary without ELPA or the tag K strings; expect "all required strings present", one libcholmod, libelpa);
   `bash $WORK/lgpsf-antarctica/environment/79_ctest_tagK_IDEV.sh 2>&1 | tee $WORK/ctest_tagK.log` (lgpsf-hessian's tests with ELPA).
3. The gate: `cd $WORK/lgpsf-antarctica/results_h1exp/G0_gate && sbatch gate.slurm` (skx-dev, 1 node, 2 h; laptop 36 min).  PASS
   expected; afterwards keep its log as the same-machine reference for later re-gates: `cp gate_n4.log gate_n4_tagK.log`.
4. Sync (`results_h1exp/common/sync.sh G0_gate`), Claude reads it out.
5. The first campaign run, which is ALSO the check of the rule's production timing: `GAMMAS="1e-2" bash results_h1exp/B1_sweep/run.sh`
   (24 nodes, 24 h wall).  THE GUARDRAILS, fixed before the run (tag J's 1e-2 run, 24 nodes: 31 Newton its, 204 CG, 8 builds =
   19,946 s = 65% of 30,816 s): `[NEWTON] status: CONVERGED`, exit 0, no FAILED and no `INDEFINITE_PC`; every `[REBUILD]` decision
   consistent (`check_rebuild.py`; maintainer's notes, not public); Newton iterations <= 45; builds <= 8 and their share of the wall clearly
   below 65%; total wall below 30,816 s.  The MAP is a new problem (delta), not compared with tag J's.  A missed guardrail is read
   out, not retried blindly.  Also reported (not a guardrail): any `[REBUILD] reference solve: ... r0 0.00` -- a build whose first
   solve ended on negative curvature (or abnormally); r0 = 0 then counts every later CG iteration as excess, so the rule rebuilds
   early (by design, Nick 2026-10-21: it errs on the side of rebuilding).
6. After the 1e-2 read-out: 1e-3 (`GAMMAS="1e-3"`, 48 h; the run that died of INDEFINITE_PC on tag J), then the rest of the sweep,
   then the waves of the campaign plan.


## Earlier blocks

Everything before tag K (2026-10-19 back to the tag C era: ELPA adoption, the indefinite-preconditioner reviews, tags J, I, H,
the albmap_40 switch, tags G..C) is in `dev/archive/H1EXP-HANDOFF-history.md`, newest first as before.
