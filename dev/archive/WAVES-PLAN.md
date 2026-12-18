# WAVES-PLAN -- every H1EXP run from the tag C bring-up to the paper, in submission waves

> **STATE 2026-10-05 (the sections from "Wave B" down are current; the header notes and waves A below
> are the record).**  Binary: tag G (`paper-det-G`), Newton runs on 8 nodes / 384 ranks, adaptive
> sketch with ceiling 48,000.  Wave B ran and is read out: **adopted gamma 1e-2**; the sweep's own 1e-2
> run is the anchor of everything that needs the MAP.  Wave C (six repeats + one 48 h REG run) and wave
> D (in parts, the pilot first) are ready to submit; strong scaling is on hold.  Day-by-day state and
> the commands: `H1EXP-HANDOFF.md`, top.

> **2026-09-29: the hold is LIFTED once the G0 gate passes on tag E.** The configuration switch is
> applied (Nick + co-authors):
> - `flags.sh` FLAGS_GLR: adaptive sketch + blocked matvec, `--glr-balance 0`, 1D grid;
> - `env.sh`: tag E trees, and the `[CONFIG]` check requires glr-adapt=1 / glr-matvec-block=1 /
>   glr-balance=0;
> - `newton_run.sh`: 8 nodes, 384 ranks.
>
> (As written on 2026-09-29; section 3's totals were redone on 2026-10-05 from the 8-node runs.) The
> node-hour totals below were computed for 4-node Newton runs. At 8 nodes the wall time drops
> but the node-hours rise, likely by 10-30% (the probes and the GLR scale sub-linearly).
> Recompute from the first 8-node runs of wave B rather than guess now.
>
> **(previous) ON HOLD (Nick, 2026-09-28):** waves B, C and D wait until the GLR build's strong scaling is
> sorted out.  That work is a development cycle, `results_h1exp/DEV1_glr_scaling/`, not part of
> this plan.  R10 stays in wave D with its planned configuration.  When it runs it gains the
> GLR breakdown instrumentation and new plots, and may use other node counts (4 and 128 are
> candidates).  Also still to apply before any wave: tag D (tiling, adaptive sketch,
> instrumentation), `--glr-adapt 1` in flags.sh, and 8 production nodes.

Draft for Nick's review, 2026-09-26.  Nothing here is scripted yet.  Binding inputs: the run-wave
decision in `H1EXP-PLAN.md` section 5 (Nick, 2026-09-26), the mesh rule (every production run,
the L-curve included, on albmap_75; albmap_150 only for mesh studies), `SPECTRAL-PLAN.md` v3, and
`PLAN.md` (the per-item designs: T1 ... T5, F1 ... F7, M1 ... M4).

## 0. Principles

- **Queue waits dominate** (12-15 h per submission on average, a few hours to over 24 h).  So
  everything that does not depend on a read-out goes in one submission, and jobs check their own
  preconditions (exit at once, at no cost, if a check fails) instead of waiting for a person
  between stages.
- **The skx queue's per-user limits** (`qlimits`, 2026-10-05): 60 jobs submitted, 40 running, 256 nodes in
  use, 256 nodes and 48 h per job (skx-dev: 4 submitted, 2 running, 16 nodes, 2 h).  A submission beyond
  60 is refused by sbatch; the scripts stop there and a rerun fills in the rest.  Wave C (7 jobs), B3 (3)
  and wave D's pilot (12) fit with what is queued; wave D's remaining parts (36 jobs, ~210 nodes) go once
  the pilot's short jobs have left the queue.
- **A job that dies at launch may have been handed a bad node.**  On 2026-10-04 two nodes with a broken
  `$WORK` mount (c485-041, c486-081) killed three jobs in a row: a job that dies at once frees its nodes at
  once and the next job in the queue gets them.  The nine sweep jobs that started in the same three
  minutes on other nodes were fine, so it was not the number of jobs starting together.  Read the failing
  node off the job's own output and resubmit with `LGA_EXCLUDE="<node>,<node>"` (`common/submit.sh`).
- **Be reasonable and judicious with node-hours** (Nick, 2026-09-26).  A few hundred node-hours here
  or there are not worth worrying about; a large cost is fine when it is important for the science;
  a very large one is Nick's decision.  So parallel submission should not add runs without a reason,
  and every wave's node-hours are listed (section 3) so large items are visible.
- **A read-out ends each wave.**  Nick and Claude read out together on the laptop (synced logs),
  and nothing in the next wave is submitted before it.  Waves A and B may repeat (A2, B2, ...) if
  something unforeseen turns up.
- **One binary everywhere**: tag G since 2026-10-03 (`paper-det-G`; this plan was written for tag C),
  flag block `results_h1exp/common/flags.sh` (qcE target 0.25 in both phases), albmap_75; Newton runs
  on 8 nodes / 384 ranks (since 2026-09-29), other jobs as their tables say.

Node-hours below are the budget each job may use (walltime x nodes) and, where one exists, an
estimate from the old configuration.  H1 regularization and the exp law may change the cost in
either direction; wave A measures that.

---------------------------------------------------------------------------------------------

## Before wave A: bring-up (no queue wait; idev + skx-dev)

| step | where | what | cost |
|---|---|---|---|
| 40 | login node | worktrees `ymir-uqice-C`, `lgpsf-hessian-C`; tags; `module show suitesparse/7.9.0` | 0 |
| 41 | idev, 1 node | configure + build ant_map_solve with CHOLMOD; string, libcholmod and MKL checks | ~2 node-h |
| 42 | idev (same session) | lgpsf-hessian `test_prior_cholmod` at n = 1 / 2 / 4 with the module's CHOLMOD and ymir's MKL variant | (included) |

If 42 fails: build SuiteSparse ourselves against `mkl_sequential` (not scripted yet), then repeat
41-42.  Wave A is submitted from the same login session once 41 and 42 pass.

---------------------------------------------------------------------------------------------

## Wave A -- the gate and the smoke test, on albmap_75

**Purpose.**  Be sure the new configuration works on the production mesh before the expensive
sweep: plumbing, the exp law, Stokes at small beta, memory, pencil build cost and GLR rank, REG
cost per Newton step.

| job | what | resources | node-h cap |
|---|---|---|---|
| A0 gate (`G0_gate/gate.slurm`) | (i) golden PIG run, old configuration, n = 4, against tag B's n = 4 fingerprint; (ii) CHOLMOD check: new configuration on the ninth mesh, gamma 1e-2, 3 Newton iterations, against the laptop run of the same command (self-checks R-consistency ~1e-16, delta_eff = 1e-8, [CONFIG]) | skx-dev, 1 node, 2 h | 2 |
| A1 smoke LGPSF (the P1 script) | LGPSF-GN-FN, R2 flags, cold start, one gamma, to rel_g 1e-5, memory logging on | 4 nodes, 36 h | 144 (old R2: 40-50 used) |
| A2 smoke REG (the P2 script) | REG-GN-FN at the same gamma, capped at 5 Newton iterations | 4 nodes, 24 h | 96 (old R3: ~19 per iteration) |

**Self-gating (DECIDED, Nick 2026-09-26).**  The gate job writes `G0_gate/verdict.txt` (PASS / FAIL, from
`check_repro.sh compare` against the committed tag-B n = 4 fingerprint, and from the CHOLMOD run's
self-checks and [CONFIG]).  A1 and A2 read it at start: FAIL -> exit at once; PASS -> run; not yet
written -> run, and log that the gate was pending (skx-dev waits are short, so this should be rare;
failing instead would cost a full queue wait).  The laptop comparison of the CHOLMOD run's numbers
is done at the read-out.

**Smoke gamma: 1e-2 (DECIDED, Nick 2026-09-26).**  Near the middle of the range equivalent to the
2015 Pine Island choice (8e-4 ... 0.4 on the exp law, H1EXP-PLAN 2.3), so A1's MAP, iteration count
and time to convergence are representative of the sweep near its likely corner, and a failure
points at the configuration rather than at an extreme gamma.  (1e-3, the stress case, was
considered; the sweep's small-gamma end is covered by its own restart segments.)

**Read-out A** (H1EXP-PLAN section 5 step 6, on albmap_75): convergence and iteration count;
line search and Stokes behaviour under exp (min / max beta, share at the extremes); the beta field
on the exp scale; memory per node (steady and setup transient), CHOLMOD factor time and nnz;
pencil build time; GLR kept rank against the 8200 sketch (H1 decays more slowly: saturation
risk); qcE and fallback; Z-solve time share; REG: CG iterations per Newton step, inner-solve
failures (logged, never an abort), time per iteration; the gate verdict and the CHOLMOD
comparison.  **Decide:** delta, cache size, strategy or tolerances if needed; the sweep's range and
its walltime / segment plan (from A1's time to convergence at gamma 1e-2).  Problems -> fix ->
wave A2.

**Node-hours: <= 242** (expected ~60-120).

---------------------------------------------------------------------------------------------

## Wave A2 (added at read-out A, 2026-09-28) -- the GLR rank

A1 converged (34 its, 12.8 h, 9 builds) and its MAP looks reasonably regularized (Nick, by eye), but
EVERY build saturated the 8200-column GLR sketch (kept 8161-8200), and the CG-budget trigger fired
repeatedly (15-23 its/decade against a threshold of 10), consistent with a truncated preconditioner.
Nick: raise the rank cap substantially (20000 proposed); first measure the actual numerical rank at
the cut (|lambda| > 1), unimpeded by the cap.  A3_glr_rank (skx-dev, one build at A1's final
iterate, 30 probes, --glrd-lam-dump for the whole kept spectrum, then timing applies):
- cache 20000, 4 nodes, 1D grid: production timing and memory (A1: 85-87 GB/node between builds,
  99.7 GB peak; GLR engine 330-414 s at 8200: F ~300 s + dense 52 s);
- cache 40000, 16 nodes, 2D grid: headroom, the actual rank if 20000 saturates too.
Read-out A2 sets the production --pencil-cache (flags.sh) before wave B.

## Wave B -- the gamma sweep (L-curve) on albmap_75  (RAN 2026-10-04 / 05 on tag G; read out 2026-10-05)

**Purpose.**  The L-curve and the MAP at every sweep gamma; the gamma choice; F6 / T3.  (Until
2026-10-05 also the MAPs of T4's non-adopted columns; T4 is now computed at one MAP, wave D.)

| job | what | resources | node-h |
|---|---|---|---|
| B1 sweep | LGPSF-GN-FN, R2 flags (one seed, 20260805), cold start, bank every iteration, one run per gamma on the half-decade grid 1e0 ... 1e-4 (nine runs; 3.16e-5 and 1e-5 dropped 2026-09-30).  48 h each, no restart segments.  Newton cap 60, raised to 120 for the reruns of 1e-3 and 3.16e-4 (`MAXITER=120 bash run.sh`; the capped runs are kept as `g<gamma>_cap60`) | 8 nodes each | ~980 for the nine first runs (1e-4 to its 48 h limit); up to 768 for the two reruns |
| B2 albmap_40 memory check | setup only: state solve + ONE pencil build (N = 50, at the initial guess) at albmap_40, 12 nodes / 576 ranks, at 1e-2; `-memory_view`.  For R9 (H1EXP-PLAN 6.2).  Tag F result: 153 GB per node (PETSc's peak), sketch 21,671; tag G (2026-10-06): 121 GB per node mean, head node 138 GB, sketch 21,678 | 12 nodes, ~2 h | ~24 |
| B3 coordinate dumps | basal-node coordinates of albmap_150 / 50 / 40 (setup only, --write-beta-x/y): the MAP transfer to R9 / I7 needs them | 2 / 8 / 12 nodes, minutes | ~5 |

**Read-out B (2026-10-05; H1EXP-HANDOFF.md section 0 has the numbers).**
- Converged to rel_g 1e-5: 1e0, 3.16e-1, 1e-1, 3.16e-2, 1e-2, 3.16e-3 (17-50 Newton iterations, 2.2-16.9 h).
  1e-3 and 3.16e-4 stopped at the 60-iteration cap (rel_g 1.1e-2 and 0.16) and are **rerun from scratch
  with cap 120** (Nick: the sweep's timings go into the paper, so no continuation segments;
  `B1_sweep/continue.sh` exists for a run that ends at the walltime).  1e-4 is walltime-bound (about
  1 h per iteration: builds at the 100-probe cap) and is **not resubmitted**.
- The L-curve has no sharp corner; the bend is the region 1e-2 ... 3.16e-2 (turning angle per unit arc
  length; the interpolating spline's maximum-curvature point is 1e-2 but can only fall on a grid point
  and is sensitive to the tail).  Nick's reading of the fields: 1e-2 best, 3.16e-3 defensible, larger
  gammas over-regularized, smaller ones under-regularized.  The reruns cannot move the bend
  (`figures/locked/reg_sweep/corner_checks.py`).
- The discrepancy principle (10% of the observed speed as the error) selects nothing: the misfit floor
  is 10-20 times that level at every gamma (RMS velocity error 28 ... 15 m/a).
- **DECIDED (Nick, 2026-10-05): the adopted gamma is 1e-2.**  No wave B2.
- B2 / B3: the first jobs failed on /work2 I/O errors and were resubmitted (2026-10-04); their read-out
  is still due (B3's coordinates are needed for R9, wave D's `mesh` part).

**No REG in wave B (DECIDED, Nick 2026-09-26).**  Capped REG runs would measure only the first,
transient Newton iterations, which do not reflect the later ones that dominate REG's cost; and the
later iterations will hit the 300-iteration CG cap at every gamma, so capped runs would hardly
distinguish the gammas.  T3 therefore reports the LGPSF arm per gamma; REG appears at the adopted
gamma only (R3).

---------------------------------------------------------------------------------------------

## Wave C -- the Newton repeats and the REG baseline at the adopted gamma (1e-2)

`bash results_h1exp/waveC.sh 1e-2`.  Needs only the gamma.

| job | what | resources | node-h |
|---|---|---|---|
| C1 R2 x 6 | LGPSF-GN-FN at 1e-2: five probe seeds (20260805-09) + one same-seed replicate; cold starts; bank every iteration | 8 nodes, 12 h requested (the sweep's 1e-2 run took 5.8 h) | 6 x ~46 = ~280 |
| C2 R3 (REG) | REG-GN-FN at 1e-2, cold start, toward rel_g 1e-5 within ONE 48 h run (Nick, 2026-10-05: no chained segment, so no restart inside the timing record; `SEGMENTS=2` restores the 96 h chain of 2026-09-28); REG is reported by its cost and rel_g at the budget | 8 nodes, 48 h | 384 |

**What the repeats are for (changed 2026-10-05).**  T1 / F1 / T2 and the spread across probe seeds and
across a same-seed replicate.  They NO LONGER choose the MAP: the anchor of every run that needs "the
MAP" is the sweep's own 1e-2 run, `B1_sweep/g1e-2` (`results_h1exp/common/map.env`; Nick, 2026-10-05).
The reason: the adopted gamma is a sweep value, and the three completed solves at 1e-2 (tags C, F, G)
agree, cost 2004.620, fields identical but for a few isolated nodes, the tag G run being the consensus.
So wave D does not wait for wave C.  **If the repeats' converged values differ significantly (the old
configuration's six repeats split into two nearby minima), stop and assess together** (Nick): the wave D
runs would then sit on one of them.

The old C3 (T4's non-adopted columns on their own sweep MAPs) is gone: T4 is computed at one MAP
(wave D, part `table`).

**Read-out C.**  T1 / F1 / T2 from the repeats; the median repeat is T1's and F1's representative run.

---------------------------------------------------------------------------------------------

## Wave D -- everything that needs the MAP, from the anchor run, in parts

`PARTS="..." bash results_h1exp/waveD.sh` (a part's prerequisites are checked before anything is
submitted; a directory that already has a submitted job is skipped).  **The pilot goes first** (Nick,
2026-10-05): `PARTS="table sweep dump" GAMMAS=1e-2`, the first FIXED-count 100-probe builds at the anchor MAP, whose
time and memory decide whether the node counts and walltimes below hold.

| part | job | item | what | resources |
|---|---|---|---|---|
| `dump` | I3 | F4, F5 | field dump at the MAP and at F5's milestone iterates of the anchor run (0, 6, 13, 20) | 4 nodes, ~10 min each, 5 dumps |
| `sweep` | R4c | F3, T5 column | the albmap_75 build sweep (one probe pool, counts 10 ... 100, 100 held-out) and the disjoint held-out repeat; `--apriori-dump` and the fit dump for M1 / M3 / M4 | 8 nodes (was 4), 3 h |
| `discs` | R4 | F3 | the disc rungs r300 ... r2000 on the restricted MAP (`R4_area/inputs/`, tracked) | 1-2 nodes |
| `table` | R6b | T4 | **at ONE MAP, the anchor's, for gamma = 1e0, 1e-1, 1e-2, 1e-3, GN Hessian only** (Nick, 2026-10-05; `R6_spectra/table.sh`): 4 gammas x 5 preconditioners = 20 loose kappa runs (inc-rtol 1e-4, stopping rule, tight check) | LGPSF pairs at gamma <= 1e-2 on 8 nodes, the rest on 4; 12 h |
| `spectra` | R6a + R7 | F7 type 2 | LGPSF Lanczos (4 builds x 2 Hessians) and REG Lanczos on BOTH Hessians (the GN one added 2026-10-05, so the GN PCG curves have their spectrum), all tight, **every spectrum cut at its 500 largest deviations from 1** (Nick, 2026-10-05): Lanczos cap 800, extendable in place | 8 nodes, 24 h, 10 jobs |
| `pcg` | R8 | F7 type 1 | plain PCG on the **GN Hessian only** (Nick, 2026-10-05: plain CG stops at negative curvature, which the full Hessian has along the path): 5 pairs x 300 its, random b; + the physical right-hand side (the gradient at the anchor run's iterate 18) for REG and LGPSF50 | LGPSF pairs on 8 nodes, REG on 4; 12 h |
| `impulse` | I7 | M3, M4 | impulse responses at the chosen points on albmap_75 (`I7_impulse/points.txt`, chosen from the I3 dump) | 4 nodes, short |
| `mesh` | R9 (+ I7) | T5, M4 | albmap_150 / 50 / 40: a nested build sweep + kappa(REG) and kappa(LGPSF100) on GN each, by the T4 rule; impulses on those meshes.  Needs the anchor MAP interpolated with B3's coordinates | **3 / 16 / 24 nodes** (Nick, 2026-10-05; were 2 / 8 / 12): ranks proportional to size at albmap_75's load on 8 nodes (1,188 / 1,090 / 1,033 rows per rank against 1,066), so T5's build times stay weak scaling; ~90-105 GB per node.  B3's coordinates are redone at the same node counts first |
| `scaling` | R10 | F2 | strong scaling.  **ON HOLD (Nick, 2026-10-05)**, never in the default set: with the tag G sketch (~22,000 columns at 1e-2) the 1- and 2-node points do not fit in memory and 4 nodes is thin | undecided |

**Why the node counts changed (2026-10-05).**  The 4-node defaults dated from a sketch of 8,000 columns.
At tag G the adaptive sketch is ~23,000 at 1e-2 and 48,000 (the ceiling) at 1e-3.  From the tag F / G
measurements, total memory is about 0.81 GB per rank + (182 GB + 10.4 GB per 1,000 sketch columns) x
(N / 409,545); nodes hold 192 GB.  That is ~145 GB per node for an LGPSF build at 1e-2 on 4 nodes and
~210 at 1e-3; ~143 for albmap_50 on 8 and albmap_40 on 12 (B2 measured 153 there for one 50-probe
build, so the model is about 10% low on that mesh).  What a 100-probe fit adds is not in the model: the
pilot measures it.  **Pilot (2026-10-06):** a fixed 100-probe build at the anchor MAP on 8 nodes took 2,984 s
(the fit 1,665 s) at 73-75 GB per node (PETSc's aggregate peak; head node 76-80 GB), so the model is ~20% high
there and the 8-node choices hold.

**Why T4 is at one MAP, and what that costs.**  One variable changes between columns (gamma) instead
of two; no column waits on a sweep run; the REG rows follow exactly from one run (the regularization
is gamma R with R fixed).  The price: for gamma other than 1e-2 these are not systems anyone solves,
and the fixed field is smoother than the small-gamma MAPs, whose roughness is what costs LGPSF there
(T3: final probe count 15 -> 55, 60 at most, baseline rows 5% -> 16% from gamma 1 to 1e-3).  The text must send the
reader to T3 for that.  At 1e-3 the full Hessian may be indefinite at this field (flagged, not a kappa).

**Why the spectra are cut at 500.**  REG's spectrum at 1e-2 has about 15,000 eigenvalues above 2 (the
low-rank step's kept rank; about 900 above 100, 4,100 above 10), not the ~6,000 of the old
configuration: resolving it all is ~17,000 applies at 54 s (six chained 48 h jobs).  The 500 largest
make the figure's point (REG's 500th is still of order 100).  REG's extent is quoted as an estimate
from the low-rank step; T4's count row at |mu - 1| > 0.1 is dropped.

**Read-out D** is the paper: every figure and table from `make CONFIG=h1exp`, as each run lands.

---------------------------------------------------------------------------------------------

## 1. Dependencies, in one place

- A needs the bring-up.  A1 / A2 need the gate's verdict (self-gated).
- B needs read-out A.
- C needs only the adopted gamma.
- D needs only the anchor run (`common/map.env`, set 2026-10-05), not wave C.  Inside D:
  - `discs` needs the restricted MAP (done, tracked in git);
  - `impulse` needs the points, chosen from `dump`;
  - `mesh` needs B3's coordinates (sync `--big`) and the interpolation on the laptop;
  - `pcg`'s physical right-hand side needs the anchor run's bank iterate 18 (on TACC);
  - a 384-rank bank has the node order of the 192-rank coordinate dumps (checked 2026-10-05 against
    a tag G fit dump; I5 had checked 192 / 384 / 768 bitwise in the old configuration).

## 2. Things likely to need attention

1. **The first fixed-count 100-probe builds** (the pilot; the sweep's 1e-4 run reached 100 probes three
   times by its ladder, on 8 nodes at the 48,000 ceiling, without a memory failure): time (30-35 probes take 1,300-1,600 s at 8 nodes)
   and memory.  They decide the walltimes of `table` / `sweep` / `mesh`.
2. **Sketch ceiling at small gamma**: at 1e-3 and below the sketch saturates at 48,000 (the ceiling is a
   memory limit at 8 nodes); the T4 column at 1e-3 runs with a rank-capped preconditioner, as the sweep.
3. **Distinct minima across seeds** (old configuration: two groups).  Not seen in the three completed
   solves at 1e-2 (one seed); the repeats test it.
4. **The small-gamma sweep runs**: Newton iterations do linear-solve work when the CG tolerance sits at
   its cap (3.16e-4), and after the switch CG stops on negative curvature for many iterations (1e-3);
   when the ladder climbs to 80-100 probes its fits dominate a build (7,000-13,000 s summed over the
   rungs; one fit at a fixed count costs less).
   Also: R8's physical right-hand side on the FULL Hessian at iterate 18 may give a truncated curve: the
   anchor run's CG stopped on negative curvature at iterations 21-26 and the PCG driver is plain CG.
   And: `PARTS="table spectra pcg discs"` is 57 jobs in one command; if the queue limits jobs per user,
   sbatch fails part way and the command is rerun (submitted directories are skipped).
5. **Strong scaling** needs a redesign before it runs (start at 4 or 8 nodes, or cap the sketch).
6. **Figures**: F6 / T3 from the cold-start sweep (`lcurve.py`, `beta_maps.py`, `fig_reg_sweep`); F4 / F5
   read the anchor run; T1 / F1 read the median repeat.  The spectral figure and table generators still
   assume five gammas and the old REG spectrum (Makefile `SPEC_ALPHAS`): to adapt when the data land.

## 3. Node-hours (rough; the pilot refines D)

| wave | node-h |
|---|---|
| A | <= 242 budgeted (ran; not recomputed) |
| B | ~980 for the nine first runs if 1e-4 uses its 48 h + up to ~770 for the two reruns |
| C | ~660 (six repeats ~280, REG 384) |
| D | ~1,800-2,200 after the GN-only decisions: `table` ~300-500 (20 jobs), `spectra` ~1,040 (10 jobs), `pcg` ~240 (7 jobs), `mesh` ~200-400 (3 / 16 / 24 nodes), the rest < 100 |

Not a budget test: the list is there so the large items are visible.

## 4. Decisions, collected

1. Wave A's smoke gamma: **1e-2 (2026-09-26).**
2. Self-gating of A1 / A2 on the gate verdict: **yes.**
3. The sweep grid: **half-decades, 1e0 ... 1e-4, nine runs** (2026-09-30).
4. REG in wave B: **none**; REG at the adopted gamma only (R3).
5. **Adopted gamma: 1e-2 (2026-10-05).**
6. **The MAP for wave D: the sweep's own 1e-2 run (2026-10-05)**; was "the median of the five seeds"
   (2026-09-26).  Stop and assess if the repeats differ significantly.
7. **Capped sweep runs (1e-3, 3.16e-4): rerun from scratch, cap 120 (2026-10-05)**; 1e-4 not resubmitted.
8. **R3: one 48 h run (2026-10-05)**; was two chained segments.
9. **T4: one MAP, gammas 1e0 / 1e-1 / 1e-2 / 1e-3 (2026-10-05)**; was each gamma at its own MAP, five
   columns.  T4's GN rows: **kept** (R6b on both Hessians).
10. **F7's spectra: the 500 largest deviations, REG included (2026-10-05)**; was all ~6,000 of REG's.
    R7: **full Hessian only** (2026-09-26); R6a's GN pairs kept for internal plots.
    F7 layout: **tentatively 1 x 3**, GN PCG | full-Hessian PCG | full-Hessian spectrum.
11. R8's physical right-hand side: **REG and LGPSF50 for each Hessian**, 4 runs.
12. **F5 shows the anchor run (2026-10-05)**; its third row (relative speed misfit): lean yes, decide on
    seeing the dumps.
13. **Node counts raised where the tag G sketch needs it (2026-10-05); wave D pilot first.**  R9 on 3 / 16 /
    24 nodes, ranks proportional to mesh size (weak scaling kept), B3 redone at those counts.
15. **GN and full Hessian (2026-10-05):** condition numbers (T4) and PCG curves (R8) on the GN Hessian only;
    the type-2 spectra on both, REG's GN spectrum added; the optimization keeps its GN -> full switch and T1
    reports the full-Newton CG counts and the solves stopped by negative curvature.  PLAN.md F7 + T4 has the table.
14. **R10 strong scaling: on hold (2026-10-05).**
