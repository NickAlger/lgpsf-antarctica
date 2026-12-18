# R11 read-out -- the table at the albmap_40 MAP (job 3586254, 2026-10-10, skx-dev, 16 nodes, 26 min)

`albmap40map_sweep_V4/`: ARM=V4 (`flags.sh` FLAGS_ROWFIT_V4, THE TABLE, ROWFIT-REDESIGN change 8), MODE=sweep: fits at
K = 10 / 25 / 40 from one hashed pool, each scored against the same 50 held-out probes (hashed 1000..1049), the fit dump
(LGH_FIT_DUMP v6, `fitdump/fit_c{1,2,3}_k{10,25,40}`) and the a-priori dump; the sketch fixed at 200.  The binary: the
2026-10-09 late-evening heads (environment/56-58; ymir h1exp `8d0f2efd`, lgpsf `fef583e`, lgpsf-hessian `534f3b4`).
Two earlier attempts died at launch and are not the method's: 3586156 (the head node's module tree had no Intel MPI
under gcc/13.2.0; `env.sh` now falls back on a login-node environment snapshot) and 3586220 (an env check I had just
added refused ymir's own libtool libraries; fixed).  The record of both: dev/H1EXP-HANDOFF.md, the night block.

The comparison is the MAP run's OWN production ladder at the same MAP (`R9_mesh/albmap40_newton/run.log`, the last
build, iteration 32, 24 nodes): tag G's row fit, seven rungs k = 10, 15, .., 40 inside one fit call, each rung scored
against its own 5 held-out probes.

## (a) robustness

No rung's qcE blew up (0.448 / 0.286 / 0.210, monotone).  Zero rows ended in the clamped fallback at every K.
`[PENCIL-TABLE]` at K = 40: 965,021 rows shipped a fitted-frame entry, 225,331 (19%) a fixed-frame entry; 2,757 rows
(0.23%) had a guess whose own frame was inadmissible at its centre and was not climbed.  The dump's frames against the
rules (a bounds check in the maintainer's notes, not public): see the last section.

## (b) quality

| probes K | 10 | 25 | 40 |
|---|---|---|---|
| the table, qcE against 50 held out | 0.448 | 0.286 | 0.210 |
| the MAP run's ladder, qcE against its own 5 held out | 0.479 | 0.291 | 0.223 |

Better at every rung, by 2-6%.  Caveat: different held-out sets (50 fixed probes against 5 per rung), so "within a few
percent" is the resolution of this comparison.  qcM tracks qcE within 0.002 at every K.

## (c) cost

READ THE REPORT LINES RIGHT: `[PENCIL-FIT]` and the `t=` of `[PENCIL]` cover ONE fit call.  The MAP run's ladder is
seven rungs inside one call, so its line is the SUM over the rungs; the sweep's line is its LAST fit (K = 40) alone.
(The ninth-mesh smoke's "fit wall 22.6 s = tag G's 22.8 s" in the maintainer's notes compared one fit at
K = 25 with a three-rung ladder; corrected there.)

| per fit call | MAP run, one rung (1/7 of the build's line) | the table, K = 40 |
|---|---|---|
| nodes | 24 (1152 ranks) | 16 (768 ranks) |
| fit wall | ~635 s (4447 / 7) | 231 s (max/mean 1.00) |
| rank-seconds | 7.3e5 | 1.8e5 |
| window nodes per row | 584 (4.86e9 / 7 / 1.19e6) | 734 (+26%; the 4 sigma ball against 3.5: +31% expected) |
| fit points per row | 294 (51% of the window; coarsen above 3000 / eps 0.1) | 171 (23%; 250 / 0.3) |
| LM evaluations | 3.0e8 | 3.8e8 (+27%: more guesses climbed) |
| work proxy (points x evals x modes) | 9.1e11 | 1.13e12 (+24%) |
| nnz of the operator | 467 M | 345 M (-26%, the 4 sigma cut; as predicted) |

The table's fit at K = 40 costs a quarter of the MAP run's average rung in rank-seconds, on 42% fewer fit points but 27%
more LM evaluations.  The work proxy says the table does MORE arithmetic in the fit kernel, so the wall gain lies in what
the proxy does not count (tag G's full-window re-score at the guard, its release stage and certificate, and the proxy's
own blindness to the mode-set size in the least-squares solves); the mechanism is NOT pinned down from these logs.  The
MAP run's seven rungs are not equal either (later rungs carry more probes), so 635 s understates its K = 40 rung.
On the ninth mesh the per-rung comparison went the OTHER way (the table's one fit at K = 25, 22.6 s, cost as much as
tag G's three rungs at K <= 20), where the windows are 100 nodes per row and the coarsening never bites: the table's
per-row cost is bounded by the coarsening (250 points), tag G's grew with the window.  What this means for a Newton run:
the row fits were 51% of the albmap_40 MAP run's wall (4447 s of fit per build); a three-rung table ladder would take
~10 min per build on 16 nodes.

Memory: the head node peaked at 77 GB (mem_node0.txt, 16 nodes); the whole sweep (setup, 90 applies at 6.8 s each,
three fits, two dumps) ran 26 min.

## the a-priori dump

`apriori/ap_b1_*` (282 MB) is the same stage as I8's dump at the same MAP, written by the new binary with the row-fit
options on; the a-priori stage does not read them.  CROSS-CHECK DONE (2026-10-10, `cmp` + the vectors): the 8 geometric fields (x, y, mass, H, bcoef,
bprime, mtdir, W) are bitwise equal; the 23 state-dependent ones differ at round-off -- velocity, viscosity, ell and the
selected-kernel Sxx / Syy at 1e-16 .. 1e-14 relative (the nonlinear Stokes solve is not bitwise reproducible across runs), the
surrogate's second moments T1 / Sxx_s at 1e-7 .. 1e-6 (the moments lose ~5 digits, as the code says), sigma_max changed by
7e-11 median, 4.4e-6 at most, no node above 1%.  The a-priori stage of the new binary is the old one.
The a-priori lines of the two logs agree: ell cap 50 km on 4831 nodes (I8: 4834, the cap's edge at round-off), sigbar median 1.44 / 1.59 km.

## the dump's frames (bounds_check.py, tau 4)

`bounds_check.py fitdump/fit 4` (the rules it checks: smallest 1-sigma semi-axis >= 0.1 h with h the nearest-neighbour spacing at
the node -- weaker than the table's own 0.3 quadrature spacings at the guess's centre -- and largest semi-axis + the centre's
displacement <= 4 sigma_max of the a-priori):

| call | shipped searched rows | below the floor | outside the window | coefficients abs max | held-out qcE from the .qc sidecar | top rows' error share |
|---|---|---|---|---|---|---|
| c1, K = 10 | 913,489 of 1,190,403 | 0 | 0 | 1.35 | 0.4483 | 1.8%, 0.8% |
| c2, K = 25 | 1,001,405 | 0 | 0 | 150 | 0.2856 | 0.9%, 0.8% |
| c3, K = 40 | 965,021 | 0 | 0 | 5.12 | 0.2097 | 1.5%, 0.7% |

No cancelling pairs (change 7's smoke had abs c up to 2.6e9), every frame inside its bounds, the sidecar's qcE equal to the log's,
and no single row dominating the error (DIAG1's blow-up was ONE row).  Criterion (a) holds.

## (d) the build's components, and Nick's position (2026-10-10)

`tools/wall_breakdown.py R9_mesh/albmap40_newton/run.log --builds`, the last build (iteration 32, 24 nodes), with the table's
fit projected from R11 (231 s at K = 40 on 16 nodes, scaled to 24 nodes; the K = 10 / 25 fits assumed cheaper than the K = 40 one,
which the counting rule makes likely but R11 did not time them separately; the B matvecs follow nnz; the sketch widths stayed at
~22,000 / 15,400 kept across the late builds, so the rest of the GLR does not move):

| component of one build | MAP run, tag G | with the table (projected) |
|---|---|---|
| probes (45 applies at 5.3 s) | 245 s | ~245 s |
| row fits, incl. the triplet assembly of the sparse operator | 4447 s (7 rungs) | ~350-450 s (3 rungs) |
| symmetrization | 6 s | 6 s |
| GLR: prior Z-solves in the sketch | 260 s | 260 s |
| GLR: B matvecs | 873 s | ~650 s (nnz -26%) |
| GLR: orthogonalization | 255 s | 255 s |
| GLR: T formation | 53 s | 53 s |
| GLR: reduced eigensolve | 14 s | 14 s |
| GLR other + leftover | 75 s | 75 s |
| build total | ~6200 s | ~1900-2000 s |

Under tag G the row fits were 72% of a build and the GLR 19%; with the table the GLR becomes the dominant component (~60%, led by
the B matvecs), the fits ~20%, the probes ~12%; eigensolve, T formation and symmetrization are negligible in both.  Whole run: the
MAP run's 15.2 h on 24 nodes (fits 51%, CG solves 22%, GLR 19%, probes 3%, objective / gradient 3%) would become ~8.3 h (CG ~41%,
GLR ~35%, fits ~11%).  The first build (iteration 0) fitted in 252 s even under tag G -- the early ladder stopped at its first rungs
-- so the saving is in the converged-regime builds.  The next lever after the table is the B matvec share of the GLR (the sketch
width, or a cheaper sketch application), not the fit.

**Nick, 2026-10-10: strong lean towards adoption; the final decision waits for the I7 experiments** (job 3587035: the 531 true
impulses at the MAP; the R11 dump's rows and the table through the Python bindings against them; maintainer's notes, not public).

**The 51 rows (review D14, 2026-10-11).** `[PENCIL-TABLE]` accounts for 965,021 fitted-frame + 225,331 fixed-frame rows = 1,190,352 of
1,190,403; the dump at K = 40 has the other 51 as status 3 (FAILED: no model -- a window of fewer than two points, or every guess
inadmissible at its own centre, so nothing to climb).  A Newton run's log prints `fit=` and `fallback=` per build; failed rows are
n - fit - fallback.  No row shipped a flagged (no admissible entry) winner: `[PENCIL-REJECT]` is not printed under the table, but the
dump's frames pass the rules (the frame-check table above).

## The tag H smokes (wave 0.3; jobs 3589008 and 3589010, 2026-10-11, skx-dev, 16 nodes; binary sha256 6110994e...)

**Build-only smoke** `albmap40map_H_sweep_V4/` (the same command as R11 on the tag H binary; 27 min): R11 reproduced within the
probe solves' noise, closer than the tolerances asked for (qcE within 1e-5, rows within 40, nnz within 2e-4).

| K | qcE (tag H / R11) | fitted rows | fixed rows | nnz |
|---|---|---|---|---|
| 10 | 0.448278 / 0.448278 | 913,485 / 913,489 | 276,867 / 276,863 | 490,053,854 / 490,136,278 |
| 25 | 0.285564 / 0.285562 | 1,001,426 / 1,001,405 | 188,926 / 188,947 | 352,352,558 / 352,363,524 |
| 40 | 0.209716 / 0.209727 | 965,059 / 965,021 | 225,293 / 225,331 | 344,536,528 / 344,536,378 |

The table's own line is the same (2,757 guesses not climbed, 0 clamped rows); fit wall 231.5 s against 230.7; node-0 memory
78 GB (sketch 200).  The job's node lacked Intel MPI under gcc/13.2.0 in its module tree (the 2026-10-09 failure); `env.sh`'s
snapshot fallback fired and the job ran (`env_check.txt`: "modules from: snapshot").

**The 51 failed rows, explained** (the same 51 gids as R11's; `[LGH-FIT-DEBUG]` prints the first failure on rank 0 only, which
had none, so the message never appeared -- a post-campaign fix in lgpsf-hessian).  From the k = 40 dump: every one of the 51
has an a-priori ellipsoid with sigma_max <= 0.25 h (h = the nearest-neighbour spacing; sigma_max / h from 0.18 to 0.250, the
population's 1st percentile of sigma_min / h is 0.38), so the 4 sigma_max window holds ONE node, the row's own, and nothing can
be fitted or even scored; 43 of the 51 carry the isotropic fallback ellipsoid (a flagged surrogate row at the apriori-floor,
0.25 x the lumped mass, which is small where the mesh is fine: h 0.47-3.6 km, median 0.78).  They sit at the margins near
(330, -2000), (250, -850), (-2400, 1250) km and a few more spots.  Count 0.004%; harmless for the sweep's watch (0.1%).  The
ladder smoke at iterate 10 (a different surrogate: sigbar median 2.08 km against 1.59, 78,327 flagged rows against 85,462) has
no failed row at all.

**Ladder smoke** `albmap40map_ladder_V4/` (MODE=ladder: the production strategy from iterate 10 of the albmap_40 MAP run, cost
2094.747, the table, the adaptive GLR capped at 24,000, one Newton step with CG capped at 20; 38 min, ~10 SU): the production
ladder at scale works.  Banner `k0 10, step 15, k_max 100, table ladder`; rungs 10 / 25 / 40: qcE 0.4328 / 0.2987 / 0.2251
(target 0.25 met at rung 3); 996,202 fitted + 194,201 fixed = all 1,190,403 rows (0 failed); 795 guesses not climbed; nnz
395.8 M; probes 347 s, the three rungs' fits 466 s, the GLR 1,368 s (ell 4,000 -> 6,285 -> 9,866 -> 15,449 -> 23,239 -> 24,000,
the smoke's ceiling; production's is 48,000 on 24 nodes, where the GLR dominates the build as in tag G), build 2,230 s; the
Gauss-Newton step: CG 2 iterations at rtol 0.5 (1,189 Krylov), line search alpha 0.5, cost 2094.747 -> 1993.446, 94 incremental
solves all converged, "Done optimizing".  Node-0 memory peak 130 GB (of 192) at ell 24,000 on 16 nodes.  PETSc's 42 "unused
options" are the `bbt_` multigrid block of the PETSc file, not used by this path.  The libsc.so sha256 in this job's
`env_check.txt` differs from the build-only smoke's (ant_map_solve, libymir, libmangll, libp4est identical) because
`lga_env_check` itself appended its "env check OK" line to libsc.so.0.0.0 -- its library loop reused the report file's
variable; 13 bytes per job beyond the ELF section headers, invisible to the loader (fixed in env.sh the same night; the file
truncated back to 777,488 bytes).  The pristine build's libsc sha256 is the first smoke's f15c9fdb....

**Ladder smoke, tag I** `albmap40map_ladder_V4/` (job 3590551, 2026-10-12, the same 16 skx-dev nodes, the same iterate and
ceiling; tag H's smoke above is now `albmap40map_ladder_V4_tagH/`; 44.6 min by sacct, ~12 SU).  The first run of the fixed
doubling ladder and the socket-shared prior factor at scale; everything that should be equal is, everything that should be
smaller is:

| | tag H smoke (3589010) | tag I smoke (3590551) |
|---|---|---|
| GLR rungs (new columns) | 4000, 6285, 9866, 15449, 23239, 24000 (6 rungs) | 4000, 8000, 16000, 24000 (4 rungs; ceiling, RANK-CAPPED) |
| t_F per rung | 176 / 101 / 154 / 238 / 339 / 31 s | 177 / 180 / 342 / 346 s (43-44 ms per new column in both) |
| t_dense per rung | 15 / 11 / 25 / 60 / 132 / 46 s | 15 / 23 / 85 / 142 s |
| engine (F + dense) | 1368 s (1039 + 288) | 1357 s (1045 + 266) |
| final GLR | kept 16852 / 24000, lam max 1.8973e+07, 372 negative | identical |
| fit ladder qcE at k = 10 / 25 / 40 | 0.4328 / 0.2987 / 0.2251 | identical; 795 guesses not climbed in both |
| rows fitted + fixed (failed) | 996,202 + 194,201 (0) | 996,213 + 194,190 (0); nnz 395.76 M against 395.76 M |
| fit wall / build wall | 463 s / 2230 s | 456 s / 2164 s |
| prior factor per node | 595.6 MB x 48 ranks = 28.6 GB | 586.1 MB x 2 copies (shared over 24 ranks each, sockets from the cpu topology) = 1.2 GB |
| node-0 sampler peak (MEMLOG) | 130.4 GB | 93.3 GB |
| `[MEM]` after the build | (no line in tag H) | heaviest node 69.5 GB resting, heaviest rank 3.99 GB anon (hwm 5.33), mean rank 1.37 GB, shmem 0.92 GB per rank |
| Newton step | CG 2 outer at rtol 0.5 (98 s), alpha 0.5, cost 2094.747 -> 1993.446, 94 incremental solves / 4887 Krylov | the same; 99.6 s; 1993.453 (fit round-off); 4885 Krylov |
| `[PENCIL-WARN]` / hard error | n/a | none |

Reading.  (a) The F stage costs 43-44 ms per NEW column at every rung in both tags (the `matvec` row is 158 / 162 / 313 / 310 s of
177 / 180 / 342 / 346), so the ladder's shape sets the total, not the shared factor: to the same final width the F time is the same,
and four rungs instead of six save 22 s of dense work.  (b) The `[LGH-PRIOR-CHOL] Z-work` line's blocked solves fell from 345 s
(comm 327) to 206 s (comm 190) for the same 110.6 M column-solves, but this is not a faster solve: the per-rung `z_solve` row is
63.8 s max in both tags; the `zs_exch` row runs ~70 s on the early rungs and ~23 s on the later ones in BOTH tags (12 calls of
5-6 s against 24 calls of 1 s), and tag I has two early rungs where tag H had four.  Unexplained in both; not a tag I matter.
(c) The 37 GB drop in the node-0 peak is the factor's 27 GB plus the fewer rungs and the end-of-build trim; the resting
`[MEM]` figure is the first same-method number for the sweep's heavy nodes (plan section 4 predicts 82-159 GB peaks at 24 nodes).
(d) Not exercised here: the 32000 and 48000 rungs (the smoke's ceiling is 24000); they are first climbed by the sweep's 3.16e-3
and 1e-3 cold starts, which tag H's 3.16e-3 run did with the replicated factor.  Verdict: the sweep is GO on tag I.
