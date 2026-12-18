# Row-fit redesign -- proposed changes and the validation plan (2026-10-08)

> **Status (2026-10-09, late evening): CHANGE 8, THE TABLE, IS THE CANDIDATE FOR ADOPTION.**  Nick's design (his mental model of the
> row fit, checked against the code and then made the method; the paragraph under change 8 below is the whole method).  Implemented
> behind flags in lgpsf `fef583e` (`LadderScope::Table`), lgpsf-hessian `534f3b4` (`ladder_table`, `ladder_patience`), ymir h1exp
> `8d0f2efd` (`--pencil-ladder-table`, `--pencil-ladder-patience`, `[PENCIL-TABLE]`); every option OFF = tag G.  Tested: lgpsf suite
> 246 / 246, the MPI gate bitwise at n = 1 / 2 / 4 with a table pass, lgpsf-hessian test_fit at n = 1 / 2 / 4.  Ninth-mesh smoke
> (maintainer's notes, not public): rung 1 qcE 0.296 (V3 0.309, tag G 0.327), 0.190 at 25 probes, nnz 463k,
> the cancelling pairs GONE (|c| max 1.4 against 2.6e9), floor 0.1 worse than 0.3, patience off neutral (+6% wall); fit wall 22.6 s =
> tag G's, above V3's 16.9 (the fixed column's basis evaluations; a 2 s saving noted).  flags.sh `FLAGS_ROWFIT_V4`; `R11_rowfit/run.sh`
> ARM=V4 is the default; the TACC build `environment/56-58` points at these heads.  Nick submits.
>
> **Earlier status (2026-10-09, afternoon): IMPLEMENTED BEHIND FLAGS, UNDER TEST.**  Changes 1-3 and 5 are in the three libraries'
> heads, every new option OFF by default so a build from them with flags.sh's tag G block is tag G's row fit
> (lgpsf's shared ladder is bitwise what it was: the suite, the MPI gate at n = 1 / 2 / 4 and a fit through the
> pre-change Python module agree).  The flags: `results_h1exp/common/flags.sh` `FLAGS_ROWFIT_V2` = `--pencil-ladder-per-guess 1
> --pencil-apriori-mean 1 --pencil-k-step 15 --pencil-coarsen-above 250 --pencil-coarsen-eps 0.3 --pencil-tau-window 4
> --pencil-tau-assemble 4`.  Where the code is: lgpsf `ProbeFitConfig::ladder` (`LadderScope::PerGuess`) and
> `fit_operator`'s `mu_prior` (through `RowFitProblem::prior_mu`, the delegate's wire format and `DistFitInput::mu_prior`);
> lgpsf-hessian `k_step`, `ladder_per_guess`, `lgh_fit_set_prior_center` (+ the window guard and
> `rows_prior_outside`); ymir `example/antarctica` the four flags, the surrogate mean into the bridge, the `[CONFIG]`
> fields, `[PENCIL-PRIOR]`.  **The A/B at the albmap_40 MAP on skx-dev: `results_h1exp/R11_rowfit/run.sh`** (ARM=G|V2,
> MODE=sweep|pcg; 16 nodes, 2 h each; the binary from `environment/56-58`).  Change 4 (freezing) is not implemented;
> change 6 (the column-owner phases) is PARKED (Nick, 2026-10-09: "there must be a simpler way to think about it").
> **The ninth-mesh smoke of the new binary (2026-10-09, maintainer's notes, not public): the MEAN-CENTRED a-priori
> guess alone ships a degenerate frame at 10 and 15 probes (qcE 1e9-1e10 at those rungs, fine from 20 on; no other change
> does it); the frame bounds `--pencil-frame-ceiling 1 --pencil-frame-floor 0.1` (DIAG1's guard, off in tag G) cure it
> (rung 1 0.3075 against tag G's 0.3274).  So R11 has a third arm, `ARM=V2FB` = V2 + the frame bounds, and that is the
> arm to run; whether the bounds join the redesign (a change 7) is Nick's call.**
> Tag G stays the paper's configuration until the A/B passes.  Evidence for 1-3 and 5: the maintainer's notes (not public;
> the 31 albmap_40 impulses of 2026-10-07, the real I8 a-priori dump).

## Why

The fitted-impulse galleries showed albmap_75 undermeshed for the LG fit (2026-10-07).  On the albmap_40
impulses: the true impulse's centroid sits one to three a-priori sigma from the node on the fast ice and the
SURROGATE MEAN sits 2-6 km from that centroid; production pins the centre at the node.  The production ladder
already refits every initial guess at every rung (the warm start is one extra candidate, neutral, +14-20%
evaluations); its single global patience prunes between centres at rung 1, where one Gaussian cannot tell
them apart; its +5 probe steps refit every row 7-19 times per build; its coarsening threshold (3,000 points)
never triggers on the windows seen, while coarsening at 250 points costs nothing measurable.

## The changes

**1. Initial guesses and the ladder** (lgpsf, the bridge): cold starts only.  Four guesses per row -- the three
circle rungs at the point source (as today) and ONE a-priori ellipsoid, the surrogate covariance centred at
the SURROGATE MEAN (today: at the point source).  Every guess climbs the LG mode ladder on its own, cold at
every rung, with its own early termination (patience 2 on its CV; the counting rule as today); the best CV
over all guesses wins.  No warm candidate.  Measured (29 rows x 2 seeds, real a-priori): mean true error
0.498 -> 0.464 at 25 probes, 0.290 -> 0.254 at 100; evaluations 312 -> 269 and 771 -> 615.
Plumbing: ymir passes the surrogate mean (it computes it: `moments.mean`, dumped as mux1/muy1) to
lgpsf-hessian, two doubles per row; the a-priori `InitialGuess` gets `mu = mean`; the window stays at the
point source (unchanged); flagged rows carry the node as their mean (unchanged).  Guard: a mean outside the
window falls back to the node.

**2. Coarsening** (lgpsf-hessian flags): `--pencil-coarsen-above 250 --pencil-coarsen-eps 0.3` (today 3000 /
0.1).  Measured: error 0.290 -> 0.291 at 100 probes, 0.498 -> 0.497 at 25; 2.4x faster per fit; on albmap_40
every window holds 3x the points, so this is what keeps the fit at albmap_75's cost.

**3. The probe schedule** (lgpsf-hessian): rungs 10, 25, 40, 55, 70, 85, 100 (steps of 15; today steps of
the QC count, 5).  No apply is wasted between rungs on any schedule; the refit work (every row, every rung) is
the sum of the rung counts: to 40 probes 75 (1.9x the final fit) against 175 today; to 100, 385 (3.85x)
against 1,045; overshoot at most 15 probes.  Implementation: the ladder's step becomes a parameter
(`k_step`, default 15) independent of `n_qc`; the held-out probes stay 5 per rung and are reused as fit probes
at the next rung as today.  (An extrapolation rule -- qcE ~ k^-0.6 held to a few percent over 10..100 on the
pilot -- could replace the fixed step later; the per-row freeze below is the other lever.)

**4. OPTIONAL: freeze converged rows** (lgpsf-hessian, off by default): rows whose per-row held-out qcE (the
.qc sidecar's quantity) is at or below a per-row target are not refit at later rungs.  At 25 probes 67% of
rows meet 0.25 (63% of the response energy), at 50 probes 77%.  Nick's concern (2026-10-08): the CG
convergence seen so far may lean on rows that are OVER-converged relative to the global target, so a per-row
target of 0.25 may be too loose; the threshold is a knob, and the A/B below decides.  The library has the row
gate (`RowStatus::GatedOut`); the bridge sets it from the previous rung's per-row QC.

**5. (2026-10-09, Nick) One number for both: the window at 4 a-priori sigma and the assembly truncation at 4 fitted
sigma** (today 3.5 and 6): `--pencil-tau-window 4 --pencil-tau-assemble 4`.  Why 4 for the cut:  Measured on the
anchor's dump (maintainer's notes, not public): at production probe counts the fitted rows have
3-4 modes and the 4-sigma cut drops 0.1% of a row's energy (90th percentile 0.2%) against a fit error of
0.22-0.25, for 34% fewer stored entries (the window, at ~6 fitted sigma, already binds for half the rows at
tau 6); 3.5 sigma: 0.6% for -45%; 3 sigma: 2.4% for -57%.  At 100 probes (25 modes) 4 sigma costs 4%.  The
savings land in the GLR sketch's B matvecs (14% of the albmap_40 run) and in the operator's memory.  Why 4 for the
window (Nick): one number, and with coarsening at 250 points the 31% larger window costs little: the fit's halo (the
union of a rank's windows, pushed once per build) grows 14-31%, the per-row points are coarsened to the same cell
count, the VarPro work is unchanged; it serves the mean-centred candidate on rows whose surrogate mean is 2 sigma
off (Totten, Byrd grounding line) and it relaxes the window's own clipping on the 29-36% of rows whose fitted
ellipsoid exceeds the a-priori one.  Entries against today's 3.5 / 6: about -28% (against -34% for 3.5 / 4).

**6. (2026-10-09) The owner-side phases of giant-window rows.**  Finding: the fit wall is set by the ranks that
own the giant-window rows through the phases that scale with the RAW window and stay with the owner -- window
resolution, the halo, coarsening, the full-window re-score, assembly -- about 1e-5 s per window node, 90-104x
the mean on the busiest albmap_40 rank, so the wall is 13-17x the mean work and the row balance cannot reach it
(only the search migrates; its weight IS the coarse work, verified).  A cap on the window by node count was
proposed and REJECTED (Nick, 2026-10-09): the window's size is physics (the a-priori ellipsoid) and is honoured
as is.  What remains, in order:
  (a) ship the MODEL, not the data: the cell structure of a row is geometry only (centre, frame, eps), so the
      ranks that own the window's columns can bin their own columns into the row's cells and return cell
      partials (mass, probe means: cells x (k + 2) doubles) instead of the owner gathering every node's probes;
      likewise the finalists' full-window re-score (each column owner scores its columns, returns a few
      doubles) and the assembly (each column owner evaluates the row's kernel at its own columns).  The
      owner-side work then spreads by column ownership, which is far more uniform than row ownership, the
      halo of raw probes disappears (200 GB on the wire per build on albmap_40 today), and the result is the
      same operator on the same windows.  A smaller change than the parked rows-and-columns architecture:
      the search still runs wherever the balance puts it;
  (b) cheaper per node: profile the owner-side path (1e-5 s per node is 10-100x a kernel evaluation or a
      memory pass), re-score on the coarse cells, assemble only inside the 4-sigma ellipsoid (change 5);
  (c) a hybrid: (a) for rows above a size threshold only.
Until one of these lands, the 4-sigma window of change 5 costs 31% more of exactly this on albmap_40.
Agreed by Nick (2026-10-09): (a) is the right way.  The implementation plan: `lgpsf/dev/column-owner-phases-plan.md`
(stages 0-3: timers; assembly at the column owners + the symmetrization on the column layout; baseline and
re-score partials; a data-independent coarsening with cell partials and the raw-probe halo retired).

**7. (2026-10-09, Nick) The robustness fix, as rules.**  The ninth-mesh smoke found the mean-centred a-priori guess (change 1)
shipping a degenerate frame at 10-15 probes: on one row a 31 km x 8 m needle, longer than its 13 km window, centred 0.5 km from
the node, with a coefficient of -2e125 cancelled at the diagonal by a spike of 7e9 (maintainer's notes, not public;
the mechanism in `lgpsf/dev/degenerate-frames-note.md`: the linear-stage cross-validation never scores the frame, the needle's
residualized column is numerically tiny and equilibration erases its scale, and the containment rule's escape hatch let the
best inadmissible candidate through).  Decided: (a) **the floor stays a collapse guard at 0.1 local spacings** (a floor at the
mesh width -- "narrower than the mesh is mesh noise" -- is the right principle but touches more than half the rows of
albmap_75 and the ninth mesh, 21% of which have both axes under one spacing; it is a different model, for later, enforced in
the search rather than as a clamp); (b) **containment counts the centre's displacement**: the fitted ellipsoid inside the
window's ball, largest 1-sigma semi-axis + |mu - node| <= the window radius (one radius, no slack); (c) **nothing inadmissible
ever ships**: a row whose search has no admissible candidate takes its a-priori baseline (`--pencil-reject-inadmissible 1`,
lgpsf `reject_inadmissible`; no clamp, `--pencil-frame-ceiling 0`).  Measured cost (the anchor's dumps): at production counts
0.2-0.4% of rows below the floor and 1.4-2.4% outside the window take the baseline, 3% and 6% at the 10-probe rung; the
outside rows carry 0.04-0.12% of the held-out energy.  flags.sh `FLAGS_ROWFIT_V3` = V2 + these; R11's `ARM=V3`.  **Ninth-mesh smoke (2026-10-09, evening): the blow-up is gone -- rung 1 qcE 0.309 (tag G
0.327, the unguarded redesign 3e10), 0.192 at 25 probes, 94 of 6,279 rows rejected to the baseline, nnz -25%, fit wall 17 s against
23; every shipped row obeys both rules.  Residual: 57 rows at 10 probes (9 at 25) still ship cancelling pairs on frames at the floor
(|c| up to 2.6e9, held-out error share 0.000; tag G ships the same kind today); closing that needs a rule the floor is not (VarPro
refusing a mode the spike already spans, or an admissibility rule against the cancellation) -- Nick's call.**
Superseded the same evening by change 8, which keeps (b) and makes (a) and (c) consequences of one table.

**8. (2026-10-09, evening, Nick's design) THE TABLE.**  Nick wrote down his mental model of the row fit, the code was checked
against it (five differences: one baseline per row at the node rather than one per guess; a 0.05 certificate that stops every
ladder; the counting rule counting the spike; the circle rungs' top at the window radius, on the containment bound; coarse scores
inside the ladder with a full-window re-score only at the guard), and he decided the method should be what the model says, from
first principles, "the simplest, most easily justified method that still performs well".  The method, in one paragraph: row at
node x; window the ball of radius 4 sigma_max about x; quadrature the graded coarsening of the window (250 points / eps 0.3);
guesses the a-priori ellipsoid at the surrogate mean and circles of radius h (the local spacing), sigma_max and 3 sigma_max at
x; levels the nested LG sets L = 0..10; for every guess whose own frame is admissible and every level, two fits on the
quadrature -- the frame FIXED at the guess (the linear stage: that guess's baseline) and the frame FITTED by VarPro from the
guess -- each carrying the spike and scored by 5-fold cross-validation of the linear stage; the counting rule counts what each
entry fits (k >= 2 (m + 1) fixed, k >= 2 (m + 1 + 3) fitted, so the fixed column reaches higher levels at few probes);
admissible = the 1-sigma ellipsoid inside the window with its displacement, and its smallest axis at least 0.3 spacings of the
QUADRATURE at its own centre (so a guess sitting on coarse cells is held to the cells it sits on -- the companion rule that
makes coarse-only scoring safe); ship the admissible entry with the lowest score, ties to fewer fitted parameters (a fixed frame
has none); patience 2 on the fitted column only, a cost device; no certificate (the entries are independent, so no entry may end
another's ladder); no release stage, no clamp, no separate baseline, no full-window re-score (the honest end-to-end check is the
held-out response of the assembled operator, which the sweep measures per row).  A guess whose own frame fails the rules is not
climbed, which replaces the "mean outside the window takes the node" special case.  Nick's choices on the open points: circles
h / sigma / 3 sigma at x with the a-priori shape kept out of them ("the circles are a backup in case something goes wrong with
the a-priori fit; bringing the a-priori covariance into the backup rungs muddles this idea"); the floor at 0.3 to be tried on the
ninth mesh (the cancelling pairs of change 7 live at 0.1); patience left at 2, patience off tried on the ninth mesh; the
certificate off here and a note to turn it off by default in lgpsf; if the aliasing of high angular modes on 0.3-graded cells
bites, adjust the coarsening, not the method.  Evidence already in hand for coarse-only scoring: the laptop coarsening sweep
(maintainer's notes, not public) fitted on the cells with no re-score and its errors against the true impulses were
unchanged (0.290 -> 0.291 at 100 probes, 0.498 -> 0.497 at 25).  Where the code is: lgpsf `LadderScope::Table` (probe_fit.hpp:
the fixed column, the per-guess floor, the guess admissibility, the parameter tie-break; `ProbeFitResult::winner_fixed /
fixed_score / guesses_skipped`), `table_rungs` (init_dictionary.hpp), the operator layer's table path (no baseline, no re-score;
`FitDiagnostics::guesses_skipped`), the delegate's wire format; lgpsf-hessian `ladder_table`, `ladder_patience`,
`rows_guess_skipped`; ymir `--pencil-ladder-table`, `--pencil-ladder-patience`, `[PENCIL-TABLE]`, two `[CONFIG]` fields.
flags.sh `FLAGS_ROWFIT_V4`; R11's `ARM=V4` (the default).  `rows_fit` / `rows_fallback` now mean: a fitted-frame entry won /
a fixed-frame entry won.

## The validation (Nick, 2026-10-09): ninth mesh, then ONCE on albmap_40

No A/B on Stampede3.  The ninth-mesh smoke (maintainer's notes, not public; `V4` against `V3` and `GT`, plus
`V4_pat` (patience off) and `V4_f01` (floor 0.1) for the two knobs Nick wanted tried) must show the blow-up gone and the ladder
comparable; then ONE run at the albmap_40 MAP (`R11_rowfit/run.sh`, ARM=V4, MODE=sweep, skx-dev) read against the MAP run's own
production ladder at the same MAP: no rung blows up, the dump's frames inside their bounds, qcE at 25 / 40 within a few percent of
production's at the same counts, the fit wall per rung comparable, nnz lower.  If so, ADOPT: tag the four repos, flip FLAGS_PENCIL
to V4, retire the arms.  The 531-impulse comparison on the laptop is the finer check.

## (superseded) The A/B (2026-10-09): what R11 measures

Two arms through ONE binary (the 2026-10-09 heads; every new option off = tag G), at the albmap_40 MAP run's own bank
(`R9_mesh/albmap40_newton`), gamma 1e-2, skx-dev 16 nodes, 2 h per job:
- `MODE=sweep` (R4c's instrument): fits at 10 / 25 / 40 probes from one hashed pool, each scored against the same 50
  held-out probes; the fit dump and the a-priori dump.  Read: qcE per count (`[PENCIL-SWEEP]`), the fit wall and the
  busiest rank (`[PENCIL-FIT]`), nnz, LM evaluations, `[PENCIL-PRIOR]` (how many means fell outside their window).
  The dump's rows against the 531 true impulses (I7_impulse/albmap40_map, when it lands) on the laptop: the
  acceptance's "deployed error on the 531 impulses".
- `MODE=pcg` (R8's instrument): one build at 40 probes with the production adaptive GLR (ceiling 24,000 for 16 nodes),
  then 60 PCG iterations on a random right-hand side.  Read: the residual curve (`[SPEC-PCG]`), the build's parts.
Change 3 (the probe step) does not enter a fixed-count build; it is exercised by the laptop's Newton smoke
(MODE=build V2: the `[LGH-LADDER]` rungs 10, 25, 40) and by the eventual Newton run.

## The validation plan (Nick, 2026-10-08)

1. This document.
2. When the queued albmap_40 MAP run returns with its 531 impulses and the a-priori dump at that MAP
   (`R9_mesh/map40.sh`): fit the impulses according to 1-3 in the laptop harness (`per_guess_ladder.py`,
   `coarsen_sweep.py` with `--ap`), against production, at 10 / 25 / 40 / 55 / 70 / 85 / 100 probes; the
   measure is the deployed row's error against the true impulse and the held-out score; look at the fits.
3. If that goes well: implement 1-4 behind flags, then Hessian builds at the albmap_40 MAP on skx-dev with the
   plan, and an A/B of the freeze (on / off, same probe count, same seed) by a few CG solves at the MAP with
   random right-hand sides (`--spectral pcg`): CG iterations to a fixed tolerance, the build's qcE, the fit
   wall.  The same A/B at the albmap_75 anchor MAP costs 8 nodes.
4. Adopt if the CG counts hold and the builds are cheaper; otherwise adapt.

## Acceptance, roughly

Against the tag G build at the same probe count: deployed error on the 531 impulses not worse on aggregate
and better on the fast rows; the build's fit wall lower; CG iterations at the MAP within noise with the
freeze off; with the freeze on, CG iterations within noise or the threshold is lowered.

### R11, the one validation run at the albmap_40 MAP (2026-10-10; `results_h1exp/R11_rowfit/readout.md`)

ARM=V4 (the table) on skx-dev, 16 nodes, 26 min, against the MAP run's own tag G ladder at the same MAP (24 nodes): qcE 0.448 /
0.286 / 0.210 at K = 10 / 25 / 40 (50 held out) against 0.479 / 0.291 / 0.223 (5 held out per rung); no rung blew up, zero clamped
fallbacks, 19% fixed-frame winners, 0.23% of rows with a guess not climbed; nnz -26% (the 4 sigma cut, as predicted); the K = 40
fit 231 s on 16 nodes against ~635 s per rung on 24 (a quarter of the rank-seconds, mechanism not pinned down: the work proxy is
+24%; on the ninth mesh the per-rung comparison went the other way).  Criteria (a)-(c) of `R11_rowfit/run.sh` hold.  The finer check
against the 531 true impulses (I7, resubmitted as job 3587035) is pending.  Build components (readout.md (d)): the fits fall from 72% of a build to ~20%, the GLR becomes dominant.  Nick (2026-10-10): strong lean
towards adoption; the final decision waits for the I7 experiments.
