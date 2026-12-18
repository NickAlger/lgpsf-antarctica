# H1EXP campaign plan -- albmap_40 with the table (final, 2026-10-11)

Drafted 2026-10-10, reviewed by Nick the same day (D12-D15), revised after the adoption decision and the pre-submission review
on 2026-10-11 (D2 adopted; D4, D9, D13 revised; D14 done).  Every item is a dated decision.  Companion documents: `PLAN.md`
(the paper's tables and figures, unchanged designs), `archive/WAVES-PLAN.md` (the wave mechanics and read-out criteria; its run tables
describe the albmap_75 campaign and are history), `SPECTRAL-PLAN.md` (F7 / T4), `ROWFIT-REDESIGN.md` (the table),
`results_h1exp/R11_rowfit/readout.md` (the validation run), `H1EXP-HANDOFF.md` (the TACC command blocks and the review record),
the cost notes (not public).
One SU = one node-hour on Stampede3 skx; a 24-node 48 h job is 1,152 SU.

**What happens next, in order.** (1) TACC: the tag H worktrees and build (environment/60-62), the gate G0 and the two smokes on
skx-dev (wave 0.3).  (2) The sweep: seven jobs, submitted together, nothing else (wave A).  [(1) and (2) are SUBMITTED, 2026-10-11
evening: skx-dev jobs 3589006 (gate) / 3589008 (build-only smoke) / 3589010 (ladder smoke); skx jobs 3589017-3589023 (the sweep).]
(3) Read-out A: Nick inspects the
L-curve and the renders of the seven MAP betas and names the gamma; `common/map.env` is set.  (4) REG (24 nodes, 48 h) and the
MAP-dependent runs (wave B), the spectra (wave C), the mesh study (wave D), in parallel.

## 1. The configuration (what changed since the hold of 2026-10-07)

- albmap_75 was undermeshed for the LG fit (mesh artifacts in the impulses, lobes between nodes); the production mesh is
  **albmap_40** (1,190,403 basal nodes, 3.57 M volume nodes; 24 nodes for anything with a pencil).  The albmap_40 MAP run (tag G,
  gamma 1e-2) is done: 34 Newton iterations, 15.2 h on 24 nodes = 365 SU, row fits 51% of the wall.
- The row fit is **the table** (ROWFIT-REDESIGN change 8, Nick's design of 2026-10-09): the a-priori ellipsoid at the surrogate
  mean and circles h / sigma / 3 sigma at the node; every admissible guess climbs its own cold LG ladder and has a fixed-frame
  entry at every level; the best cross-validation entry ships; window 4 sigma, assembly cut 4 sigma, coarsening above 250 window
  points at eps 0.3 with no full-window re-score, probe rungs 10 / 25 / 40 / ... in steps of 15 to the cap 100 while qcE > 0.25,
  frame floor 0.3 quadrature spacings, no ceiling.  Validated at the albmap_40 MAP (R11, 2026-10-10: qcE 0.448 / 0.286 / 0.210 at
  10 / 25 / 40 probes against the MAP run's ladder 0.479 / 0.291 / 0.223, frames inside their bounds, no cancelling pairs, nnz -26%,
  the 40-probe fit a quarter of the rank-seconds of tag G's average rung) and on the 531 true impulses at that MAP (2026-10-11,
  maintainer's notes, not public: the random rows' median error 0.42 / 0.28 / 0.19 / 0.13 at 10 / 25 / 50 / 100 probes,
  the fast rows converging, 30% of rows window-bound by sub-spacing surrogate widths, 4% zero impulses).  **Adopted by Nick on
  2026-10-11**; tag `paper-det-H` on the four repos; `results_h1exp/common/flags.sh` `FLAGS_PENCIL` carries it.  The first
  end-to-end Newton run with it (the ninth mesh, laptop, 2026-10-11) follows tag G's path exactly (15 iterations, the same builds
  and switch, the same converged cost) with better held-out error and 25-30% sparser builds.
- Three cuts (Nick, 2026-10-10): the L-curve stops at gamma 1e-3; three probe seeds at the L-curve gamma, one of them the sweep's
  own run, no determinism repeat; the spectra report the top 300 eigenvalues from Lanczos runs of 400 steps, extended until
  converged (revised 2026-10-28, D7: 400 steps fixed, every converged value plotted).  Gamma 1e-3 keeps its 48 h.
- After the review (Nick, 2026-10-11): REG on 24 nodes, matched with the LGPSF runs; the sweep gates everything that depends on
  gamma, REG included, and the gamma is chosen by eye from the L-curve and the MAP renders.

## 2. Decisions

| # | decision | status |
|---|---|---|
| D1 | production mesh albmap_40 for every result; albmap_150 / albmap_75 remain the mesh study's other columns | decided 2026-10-07/08; in force with D2 |
| D2 | the row fit is the table: `FLAGS_PENCIL` at tag H (a-priori guess at the surrogate mean + circles h / sigma / 3 sigma; fixed and fitted columns; floor 0.3 quadrature spacings; window 4 sigma, cut 4 sigma; coarsening 250 / 0.3; probe rungs 10 / 25 / 40 / ... in steps of 15, `--strategy-kmax` 100, the qcE target 0.25 decides where a build stops -- 40 in the usual case) | **adopted 2026-10-11** after R11 and the 531-impulse gallery |
| D3 | L-curve gammas 1e0, 3.16e-1, 1e-1, 3.16e-2, 1e-2, 3.16e-3, 1e-3 (seven); 3.16e-4 and 1e-4 dropped; gamma 1e-3 runs with the 48 h wall | decided 2026-10-10 |
| D4 | the adopted gamma is chosen by Nick from the sweep -- the L-curve and renders of the seven MAP betas, inspected by eye (expected 1e-2 as on albmap_75); its sweep run is the MAP of record.  **The sweep gates every run that depends on gamma, REG included**: wave A is the sweep alone, read-out A precedes everything else | decided 2026-10-05; the gate stated 2026-10-11 |
| D5 | Newton table: three probe seeds at the adopted gamma = the sweep's run + two more (seeds 1000 apart since the review); no same-seed determinism repeat | decided 2026-10-10 |
| D6 | non-determinism is illustrated by repeat Hessian fits at the MAP (build-only sweeps: the same seed twice, a different seed once), reporting the rows that changed and the qcE spread, and mentioned in the text | decided 2026-10-10 |
| D7 | F7 spectra: Lanczos 400 steps, fixed (no extension); F7 plots every converged Ritz value (bound < |theta - 1| / 10), unconverged ones are not drawn, and the converged count per run is reported.  Was (2026-10-10): the 300 largest deviations, extended in place until the 300th converged | decided 2026-10-10; revised 2026-10-28 (Nick: ~320 values converge per run at 400 steps) |
| D8 | T4 condition numbers: Gauss-Newton Hessian at ONE MAP, four gammas (1e0 / 1e-1 / 1e-2 / 1e-3) x five preconditioners, loose Lanczos with the stopping rule and the tight check | decided 2026-10-05, unchanged |
| D9 | the REG baseline is one 48 h run at the adopted gamma, submitted after read-out A (D4) | decided 2026-10-05; the order settled 2026-10-11 |
| D10 | F2 strong scaling (R10) on hold | decided 2026-10-05, unchanged |
| D11 | a run that reaches its wall is a capped point, reported as such; a capped run's last iterate is not a MAP of record | decided 2026-10-05 / 2026-10-10 |
| D12 | wall requests per gamma: 12 h for 1e0 .. 1e-1, 24 h for 3.16e-2 and 1e-2, 48 h for 3.16e-3 and 1e-3 (albmap_75's ratios x the projected 8 h; shorter requests backfill sooner) | decided 2026-10-10 |
| D13 | the REG run on 24 nodes, the same as the LGPSF runs (F1 / T1 / T2 compare wall clock, so the node counts must match; 12 nodes would have biased them towards our method), 48 h | decided 2026-10-10 as 12 nodes; revised 2026-10-11 |
| D14 | the adoption gate (wave 0) ends with an in-depth review of the plan, the scripts and the code by six agents (two Fable 5.1, two Opus 5.5, two Sonnet 5.5, extra-high effort) before the first sbatch; findings fixed first | decided 2026-10-10; **done 2026-10-11** (H1EXP-HANDOFF.md, the review block) |
| D15 | the Newton iteration cap is 250 (`FLAGS_OUTER`, was 60; the albmap_75 reruns used 120) so that the wall request is the effective cap; the REG run's own cap likewise above anything 48 h can reach | decided 2026-10-10 |
| D16 | tag I (`paper-det-I`; `GLR-MEMORY-REDESIGN.md`): the GLR sketch climbs a fixed doubling ladder 4000 -> 8000 -> 16000 -> 32000 -> 48000 in every build (no warm start), the prior's CHOLMOD factor is shared per socket (2 copies per node instead of 48), the old preconditioner is freed before the new build, a failed build is a hard error, NaN guards in the state solver's line search, a `[MEM]` line per iteration and build.  EVERY gamma is re-run on tag I with the walls of D12 and 24 nodes (48 nodes rejected: it forfeits the scaling comparisons).  The tag H sweep of 2026-10-11/12 (five converged, 3.16e-3 out of memory at its second build, 1e-3 cancelled) is retired to `*_tagH` as a record: its MAPs are valid, its timings superseded | decided 2026-10-12 |
| D17 | every fixed probe-count sweep (R4c / F3, FR, T4, the spectra R6a / R7 / R8, T5, M3, M4) uses N = 10 / 25 / 55 / 100 (55 a rung of the production ladder; was 50); the fit repeats FR run 10 / 25 / 55 / 100 on skx (24 nodes), two with the same seed and one with another (D6) | decided 2026-10-26 (Nick) |
| D18 | every regularization solve uses the exact CHOLMOD factor: REG's Newton preconditioner (gamma K)^-1 moves from GMRES + GAMG to 1e-12 to the factor the pencil and the spectral REG runs already use (ymir --reg-solve 1, default); tag `paper-det-L` = tag K + this change (ymir h1exp 7deedebc; the libraries' tag L = their tag K commits).  The LGPSF path never calls it (0 such solves in the ninth-mesh gate, which reproduces tag K's laptop reference exactly), so the tag K sweep stands; waves B-C run on tag L | decided 2026-10-26 (Nick) |
| D19 | the own-column repair (guard B): a row whose own node lies beyond the assembly cut and whose dropped kernel value there exceeds 1e4 x the global median |own-column entry| ships it untrimmed (dev/BADROW-GUARD-2026-10-28.md); tag `paper-det-M` = tag L + this; the runs with a 100-probe fit at seed 20260805 are redone on it (T4 LGPSF100 x 4, R6a gn/full lg100, R8 gn lg100, R4c x 2, FR x 3; ~450-500 SU); every other run stands (no production build used more than 45 probes; the guard does not fire on any calibration dump below 100 probes) | decided 2026-10-28 (Nick) |
| D20 | the area and mesh studies on albmap_40: the four discs re-cut at albmap_40 density (ymir_meshsheet --maxaspect 40) with the MAP of record restricted to them; R9 on albmap_150 / 75 / 50 with albmap_40 from R4c, the MAP interpolated; T5 kappa(REG) and kappa(LGPSF55) (was LGPSF100: one build gives T5's wall and its kappa); dev/AREA-MESH-PREP-2026-10-30.md | decided 2026-10-30 (Nick) |

## 3. Measured unit costs behind the estimates

| quantity | value | source |
|---|---|---|
| gamma 1e-2 Newton run, 24 nodes, with the table | ~8 h = ~200 SU projected (tag G measured 15.2 h = 365) | R9 MAP run + R11 |
| sweep gammas relative to 1e-2 (albmap_75's ratios) | 0.46 / 0.38 / 0.39 / 0.55 / 1 / 2.9; 1e-3 at the cap | B1_sweep logs (tag G) |
| one tight Hessian apply at the MAP (CG, Lanczos step) | 0.29 SU (44 s on 24 nodes) | the MAP run's CG |
| one probe apply (inc-rtol 1e-4) | 0.03 SU | R11 |
| one table build at the MAP with the production GLR | ~13 SU (~2000 s on 24 nodes) | readout.md (d) |
| one build-only sweep (3 fits, 90 applies, two dumps) | 7 SU (26 min on 16 nodes) | R11 |
| memory | head node 121 GB in the tag G Newton run on 24 nodes at a 22-26k sketch; 77 GB in the build-only sweep on 16; ~150-160 GB projected at the 48,000 ceiling (three estimates, the review) | mem_node0.txt |

### 3a. Tag K unit costs and the estimates for what remains (2026-10-26)

Measured on the tag K sweep (24 nodes = 24 SU per hour):

| quantity | gamma 1e0 - 1e-1 | gamma 1e-2 | gamma 1e-3 |
|---|---|---|---|
| one CG iteration (tight Hessian apply + preconditioner) | 46 s | 40 s | 42 s |
| one preconditioner build (probes + fit + GLR) | 190-920 s | 970-2,400 s | 1,600-7,200 s |
| one loose probe apply (incremental 1e-4) | 4-5 s | 4-5 s | -- |
| setup (mesh, fields, forward problem) | 41 s | 41 s | 41 s |
| whole Newton run | 1.7-2.4 h | 5.7 h | 26.3 h |

Estimates (these replace the per-run SU of section 4's tables where they differ):

| run | basis | SU each | SU total |
|---|---|---|---|
| R3 REG, 1e-2 | the 48 h wall binds | 1,152 | 1,152 |
| R2 x 2 | as the sweep's 1e-2 run: 5.7 h (5-8 h); request 10 h | ~140 (120-190) | ~280 (240-380) |
| FR x 3 (skx, 24 nodes) | setup + 150 probe applies (12 min) + fits at 10 / 25 / 55 / 100 (~30 min) + one Newton step (~5 min): ~1 h | ~24 | ~70 |
| R4c x 2 | 200 probe applies (15 min) + fits (~30 min) + one production GLR at 1e-2 (25-40 min) + dumps (~10 min): 1.5-2 h | 36-48 | ~85 |
| I3 x 5 (12 nodes) | ~15 min each (one state solve + dump) | ~3 | ~15 |
| T4 x 20 (GN, loose Lanczos <= 200 steps by the rule, tight check) | build + 100-200 loose steps at 5-6 s + ~10 tight applies; LGPSF ~0.5 / 0.7 / 1.0 / 1.7 h at 1e0 / 1e-1 / 1e-2 / 1e-3, REG ~0.4 h | 10-40 | ~410 (300-550) |
| R6a x 8 (tight Lanczos 400) | build ~0.5 h + 400 steps at ~41 s + true-residual checks: ~5.5 h | ~130 | ~1,060 (no extensions, D7 revised 2026-10-28) |
| R7 x 2 (REG, tight, 400) | 400 steps at ~40 s + checks: ~5 h, no build | ~120 | ~240 |
| R8 x 7 (PCG 300, tight, GN) | LGPSF: build ~0.5 h + 300 iterations at ~40 s: ~3.8 h; REG ~3.4 h | 80-90 | ~600 |
| **waves B-C as submitted together** | | | **~3,900 (3,500-4,700)** |
| R4 discs x 4 (later) | 1-2 nodes, ~1 h | 2-3 | ~10 |
| R9 mesh study (later) | albmap_150 on 3 nodes, albmap_75 on 16: 4 builds + Lanczos K = 60 each | | ~100-200 |
| **everything remaining** | | | **~4,000-4,900** |

Uncertainties: (1) [void since 2026-10-28: no extensions, D7]; (2) T4's 1e-3 builds at the 48,000 ceiling took 1,600-7,200 s in the 1e-3 Newton run, the upper end in the
full-Hessian stage -- T4 builds from the GN Hessian at the 1e-2 MAP, so the low end is assumed, not measured; (3) REG may converge
before its wall; (4) builds at a fixed 100 probes are not yet measured on tag K (scaled from the 25-45-probe builds).

## 4. The waves

Dependencies: the sweep gates everything (D4).  Downstream of read-out A, REG, the repeats, the fit repeats, R4c, the dumps, T4,
the spectra and the PCG curves are mutually independent and can be in the queue together (skx: 60 submitted / 40 running per
user, 256 nodes).  Every Newton job reads the gate's verdict at its start and refuses a FAIL or a PASS earned by another binary.

### Wave 0 -- the adoption gate

| step | what | where | status / SU |
|---|---|---|---|
| 0.1 | I7 (531 true impulses at the albmap_40 MAP) lands; the table through lgpsf's own operator layer against them (maintainer's notes, not public); Nick decides D2 | TACC, laptop | **done 2026-10-11**; 96 SU |
| 0.2 | tag `paper-det-H` on ymir / lgpsf / lgpsf-hessian / ellipsoid_tree (the R11 commits; all pushed); `flags.sh` `FLAGS_PENCIL` = the table; `env.sh` points at the `-H` worktrees and requires the table's `[CONFIG]` fields; B1 / R3 / R2 on albmap_40; `retire_tagG.sh`; `docs/` at tag H; environment/60-62 | laptop | **done 2026-10-11** |
| 0.3 | on TACC (Nick): `retire_tagG.sh`; environment/60 (login) -> 61 -> 62 (idev; 12 tests); the gate `G0_gate/gate.slurm` on skx-dev (references regenerated on the laptop from the tag H binary: `golden_tagH_n4.fp`, whose final line equals tag G's; `cholmod_laptop_n4.ref`); the build-only smoke `R11_rowfit/run.sh` (reproduce R11 within the probe solves' noise); the ladder smoke `MODE=ladder` (the production ladder + adaptive GLR + one Newton step at scale, recommended by the review) | login node, idev, skx-dev | DONE 2026-10-11: the gate PASSES (job 3589342 after 3589006 died at launch on a bad node; verdict names the tag H binary; golden final line = laptop's; CHOLMOD run = laptop's to six digits); smokes READ OUT (3589008 reproduces R11 to 1e-5 in qcE; 3589010 ran the production ladder at scale, 0 failed rows, one GN step; `R11_rowfit/readout.md`, last section); found and fixed on the way: env.sh's env check appended to libsc.so (4232e66) | ~10 (build) + ~7 + ~10 (smokes) + ~1 (gate) |
| 0.4 | the pre-submission review (D14): six agents on commit 4becefa | laptop | **done 2026-10-11**: all six found the flags, `[CONFIG]` checks, ladder, table rules and limits correct; the fixes are the commits 2997a80..0f1224d (the gate references, the smoke after the retirement, `lga_map` requiring a finished run, the gate verdict naming the binary, the `-H` tree guard, all-rank memory logging, R2's seeds and wall, R3's notes / glob / gating, I3's guard, environment/60, R11's record arms, the failed-row watch); H1EXP-HANDOFF.md has the list |

### Wave A -- the sweep (alone)

| run | what | nodes x wall | SU | feeds |
|---|---|---|---|---|
| B1 x 7 | the L-curve sweep (D3), cold starts, production Newton (GN -> full at rel_g 1e-1, the table from iteration 0, Newton cap 250 (D15)), the adaptive sketch (ceiling 48,000), PETSc's memory peak logged | 24 x (12 / 12 / 12 / 24 / 24 / 48 / 48 h) (D12) | 1,750-2,300 expected; up to 2,900 if 3.16e-3 also runs to its wall | F6, T3, F8; the adopted gamma's run is T1's first row and the MAP of record |

The seven jobs go in together (`bash B1_sweep/run.sh`), nothing else with them.  **SUBMITTED 2026-10-11 evening** (jobs 3589017-3589023,
1e0 .. 1e-3 in grid order), before the gate and the smokes had run: the skx queue is the critical path (24-node jobs have waited a day
or more), every sweep job reads `G0_gate/verdict.txt` when it starts (a FAIL, or a PASS for another binary, refuses to run; RUNNING
or absent runs anyway), and a pending job is cancelled for free (`scancel`) if the gate or a smoke shows a problem.  **Watch on the first job**: its first build's
`[PENCIL] iter 0:` line gives fit and fallback counts; n - fit - fallback (n = 1,190,403) are failed rows (no model: R11 had 51);
more than ~0.1% at the cold start stops the sweep for a look.

**Tag H outcome (2026-10-11/12) and the tag I re-run (D16).**  Five jobs ran on tag H: 1e0 (24 Newton iterations, 1.97 h, cost
7023.709), 3.16e-1 (20, 2.07 h), 1e-1 (21, 2.68 h) 3.16e-2 (23, 3.23 h) and 1e-2 (30, ~6.5 h, cost 1915.721; eight builds at sketch
21.5-26.8k with 14.8-18.0k kept; node 0 peak 125.6 GB) converged; 3.16e-3 died out of memory in its second build (the warm start asked
for a one-shot 48,000 sketch; the dense eigensolver's 399 MB per rank failed on ranks already at 3.4-4.4 GB) and 1e-3 was
cancelled (both now `B1_sweep/g*_tagH`, with the five others).  The whole sweep is re-run on tag I, same walls, same node count: `bash B1_sweep/run.sh` after
`retire_tagH.sh`, the tag I build, the gate and the ladder smoke (H1EXP-HANDOFF.md, START HERE 2026-10-12).  Predicted
(GLR-MEMORY-REDESIGN.md section 4): heavy-node peaks 82 / 82 / 90 / 111 / 137 / 146 / 159 GB of 192 for the seven gammas; walls
2.0 / 2.1 / 2.8 / 3.6 / 7.5-9 h for 1e0 .. 1e-2, ~15 h for 3.16e-3, ~28 h (20-47) for 1e-3, which may still cap at 48 h.

**Read-out A** (laptop): `sync.sh B1_sweep/g<gamma> --map` for the seven; `make CONFIG=h1exp lcurve_h1exp beta_maps_h1exp` (the
L-curve with capped runs marked; the seven MAP betas on the albmap_40 mesh, continent and zoom boxes, the step from each gamma to
the next).  Nick names the gamma (D4); `common/map.env` takes it, with `LGA_FN_ITER` and `LGA_F5_ITERS` from
`tools/readout_newton.py B1_sweep/g<gamma>`.  Also read: the adopted run's Newton / CG counts against the tag G MAP run (34
iterations, 275 CG) -- the table's effect on the optimization path; the per-build breakdown (`tools/wall_breakdown.py --builds`);
the failed-row count per build; the memory peaks of the 48 h runs.

### Wave B -- REG and the MAP of record (after read-out A)

| run | what | nodes x wall | SU | feeds |
|---|---|---|---|---|
| R3 | REG (no pencil) at the adopted gamma, one run to the 48 h wall on 24 nodes (D13), per-iteration betas; the first job after read-out A | 24 x 48 h | ~1,150 (the wall binds) | T1, F1, T2 REG arm |
| R2 x 2 | two more probe seeds at the adopted gamma (D5; seeds 20261805 / 20262805) | 24 x 24 h requested (set `WALL` from the sweep run's measured wall x 1.5; ~8 h expected) | ~400 | T1 (median of three, the spread in the caption), F1, T2, F4, F5 |
| FR x 3 | fit repeats at the MAP (D6): build-only sweeps (`R11_rowfit/run.sh` with `BETA=$MAP_BETA`, `PSEED`), seed s twice + seed s' once; rows changed, qcE spread, `[PENCIL-TABLE]` shares | 16 x 1 h (skx-dev) | ~20 | the non-determinism sentence, T1's caption |
| R4c | the continental probe sweep N = 10 / 25 / 55 / 100 (55 since 2026-10-26) from one pool against 100 held out, with the a-priori dump and the v6 fit dump | 16-24 x 2 h | ~15 | F3 top rung, T5's albmap_40 column, M1, M3, M4, M5 |
| R4 x 4 | the disc rungs (the discs re-cut from albmap_40: tooling, `restrict_beta.py` and the mesh cuts) | 3-6 x 1 h | ~15 | F3 |
| I3 | the field dumps (beta, speeds, misfit, iterates) | 12 x short | ~10 | F4, F5 |
| T4 x 20 | the condition numbers at the MAP of record (D8): 4 gammas x 5 preconditioners, loose Lanczos (cap 200, the stopping rule), the tight check | 24 x 2-4 h | 300-500 | T4 |

**Scripts still on albmap_75, to be moved before this wave** (B1, R3 and R2 are done): `R4_area/run.sh`, `R6_spectra/run.sh` and
`table.sh`, `I3_dump/run.sh`, `I7_impulse/run.sh` and `I8_apriori/run.sh` (a MESH knob with the albmap_75 default),
`R9_mesh/run.sh`, `waveD.sh` and its parts, `R10_strong_scaling/run.sh` (on hold).  Each needs `--connfile` for albmap_40, 24 nodes
for a production build, and fresh output directories beside the tag G ones.  Until the adopted gamma's run exists, every script
that calls `lga_map` stops with "no MAP bank": that is the gate.

### Wave C -- the spectra (needs only the MAP of record)

| run | what | nodes x wall | SU | feeds |
|---|---|---|---|---|
| R6a x 8 | LGPSF type-2 spectra at the adopted gamma, GN AND full Hessian x 10 / 25 / 55 / 100 probes (2026-10-26), tight (ini 1e-11), Lanczos 400 steps checkpointed, not extended (D7, revised 2026-10-28) | 24 x 8-12 h | ~1,100 (8 x ~140; tag K timings, 2026-10-26) | F7 |
| R7 x 2 | REG spectra, the same protocol, GN and full Hessian | 24 x 8-12 h | ~280 (2 x ~140) | F7, T4's REG rows |
| R8 x 7 | PCG type-1 curves, GAUSS-NEWTON ONLY, 300 iterations, no stopping tolerance: random right-hand side for REG and LGPSF 10 / 25 / 55 / 100 (5), and the physical right-hand side (the gradient at the first full-Newton iterate) for REG and LGPSF55 (2) | 24 x 4-6 h | ~700 | F7 type 1 |

Read-out C: the converged count per run at 400 steps (D7, revised 2026-10-28: no extension; F7 draws only the converged values).

### Wave D -- the mesh study and the record

| run | what | nodes x wall | SU | feeds |
|---|---|---|---|---|
| R9 | the mesh columns albmap_150 and albmap_75 (the MAP interpolated; 4 builds each + Lanczos K = 60); albmap_40's column is R4c | 3 / 16 x 1-4 h | 150-300 | T5, M4 |
| R10 | strong scaling | on hold (D10) | 0 (300-500 if revived) | F2 |

### Totals

| wave | SU |
|---|---|
| 0 gate | ~150 (I7 96 + build + gate + smokes) |
| A the sweep | 1,750-2,300 (up to 2,900 if 3.16e-3 runs to 48 h) |
| B REG + MAP-dependent | ~1,900-2,100 (REG ~1,150, the wall binding; the rest 760-960) |
| C spectra | ~2,100 (R6a 8 + R7 2 + R8 7, 2026-10-26; was ~1,950) |
| D mesh study | 150-300 |
| **total** | **~5,900-6,800** expected; up to ~7,400 if 3.16e-3 runs to its wall; +300-500 if R10 is revived |
| **tag K, remaining after the sweep (2026-10-26, section 3a)** | **~4,000-4,900** (waves B-C together ~3,900; discs and R9 later) |

Spent on albmap_40 before this plan, outside these totals: the tag G MAP run 365, I8 4, R11 7.  The tag H sweep (D16, retired) spent
~395 SU on its five converged runs (47 + 50 + 64 + 78 + 156) plus the two aborted small-gamma attempts; the tag I
re-run is wave A's figure above, spent once more.

## 5. Calendar

The critical path is wave 0.3 (a day) -> the whole sweep (the L-curve needs all seven gammas; the 48 h runs land last) ->
read-out A (a day) -> REG and waves B and C in parallel (REG 48 h; the spectra a day of runs plus extensions).  24-node jobs of
24-48 h have waited ~1.5 days each in October; shorter requests backfill sooner (D12).  Three to four weeks if the queues behave.

## 6. What the cuts change in the paper

- **T1 / F1 / T2**: the spread over three probe seeds (not five); no same-seed replicate; the non-determinism paragraph cites the fit
  repeats (rows changed, qcE spread) instead of a run.  REG and LGPSF on the same 24 nodes, so wall clock is comparable.
- **F6 / T3 / F8**: seven gammas; the left end (1e-3) may be a capped point and is marked so.
- **F7**: every converged Ritz value of a 400-step run (D7, revised 2026-10-28; was the 300 largest deviations, before that 500); the converged count per run is reported.
- **T4, F3, T5, F4, F5, M1-M5**: unchanged in design; all on albmap_40.
- **F2**: on hold; the narrative is contingent on the data (PLAN.md).

## 7. Risks and open points

1. **Gamma 1e-3 at the cap**: the single largest item (up to 1,152 SU); on albmap_75 it hit the 60-iteration cap and was rerun with
   cap 120.  Reported as capped if it does not converge in 48 h (D11).
2. **Memory at the 48,000 sketch ceiling on 24 nodes**: ~150-160 GB of 192 projected for the 3.16e-3 and 1e-3 runs (the tag G MAP
   run peaked at 121-124 GB at a 22-26k sketch).  Thin but positive; nothing guards it beyond the memory log (`mem_node0.txt`,
   PETSc's `-memory_view` peak).  A lower `--glr-ell-max` for those two gammas would be a recorded deviation; Nick's call if the
   first 24 h runs' peaks say so.
3. **Failed rows under the table**: a row whose every guess is inadmissible at its own centre (or whose window holds fewer than
   two points) ships no model, not even a diagonal; 51 of 1.19 M at the MAP (harmless for the preconditioner, which takes |Lambda|).
   The cold start may differ: the watch on the first sweep job (wave A).
4. **Lanczos 400 for 300 deviations** is 1.33 steps per eigenvalue (was 1.6); the extension-in-place covers it, at a cost above
   the estimate where the extremes converge slowly.
5. **Launch failures**: three in one night on three different head nodes.  `env.sh` has the module-chain snapshot fallback, the
   libtool-aware library check and a 10-minute ldd retry; TACC forbids node exclusion without approval, so a failed launch is
   resubmitted plainly.
6. **The fit's wall gain is not mechanistically explained** (the work proxy says the table does 24% more kernel arithmetic yet
   finishes in a quarter of the rank-seconds); it does not block anything, and the sweep measures it again on the real Newton path.
7. **The disc meshes** for F3 must be re-cut from albmap_40 (tooling before wave B).
8. **The later-wave scripts** still carry albmap_75 (the list in wave B).
9. **The account details** are removed before the repo is public, not before the sweep (done 2026-12).
