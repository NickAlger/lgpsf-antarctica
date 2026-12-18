# Adaptive GLR sketch -- design note (draft for Nick's review, 2026-09-28)

> **2026-10-12, tag I (GLR-MEMORY-REDESIGN.md, Nick):** the schedule is a FIXED LADDER.  The next width is
> `min(growth * ell, ell_max)` unconditionally (`lgh_glr_adapt_t.fixed_ladder = 1`, ymir `--glr-fixed-ladder 1`):
> 4000 -> 8000 -> 16000 -> 32000 -> 48000, EVERY build from `ell0` (the warm start at `prev_kept / rho` is gone from
> ymir), stopping at the first rung with kept <= rho * ell or at the ceiling.  The kept-based jump
> `ceil(1.1 kept / rho)` below is the tag H rule, reachable with `fixed_ladder = 0` for A/Bs.  Why: the warm start made
> every later build at a capped gamma a one-shot build at the ceiling (three slabs through the eigensolve; the parked
> fix below, freeing Y and W before the eigensolve, is now done too), which is how the albmap_40 sweep's 3.16e-3 run
> ran out of memory on 24 nodes on 2026-10-11; with the ladder the memory of every rung is known in advance.  Also
> since tag I: the extension destroys the old Q as soon as its columns are copied (the step's transient is
> ell2 + 3 k_new slab columns, not ell1 + ell2 + 3 k_new).

> **2026-09-30, after the first A4 (tag E):** the memory model below missed one term. The
> extension formed the border block Q_all^T (F Q_new) as one replicated ell2 x k_new array on every
> rank, twice (the local product and the allreduce target): 2.3 GB per rank for 15415 -> 21971 and
> 2.0 GB for 8000 -> 16000, i.e. 110 / 98 GB per node of 48 ranks on top of a 73-80 GB base. Both A4
> jobs died there (PETSc out of memory; a bus error). Tag F (lgpsf-hessian) forms the border in
> 128-column panels like the one-shot T formation, so the extension's extra memory is the slab term
> (ell_old + ell_new + 3 k_new columns) plus two ell2 x 128 buffers. A4 is rerun on tag F; the ceiling
> decision (30000 vs 64000) waits for it. **A4 on tag F (2026-10-01): PASSED, 64000 adopted** -- g1e-2 stops
> TOLERANCE at 21971 (kept 15029, GLR 462 s at 8 nodes); g1e-4 RANK-CAPPED at 64000 after 4000, 8000, 16000,
> 25139, 39494, 61992, 64000 (kept 63741; GLR 3004 s, of which the dense stage 2035: the eigensolve is 297 s at
> 61992 and 432 s at 64000; the last step adds 2008 columns for 617 s); head node peak 133 GB, max rank 4.0 GB,
> aggregate peak bound 145 GB/node. **2026-10-02: 64000 WITHDRAWN, ceiling 48000.** A4 reached the ceiling only
> by extension. A later build of a run warm-starts at ceil(prev_kept/rho) clamped to the ceiling, as a ONE-SHOT
> build, which keeps Q, Y and W (3 x ell slab columns) alive through the eigensolve; at 64000 the ranks were at
> 3.5 GB each (168 GB/node) and the pdsyevd workspace allocation failed (B1 g1e-3, g3.16e-4, g1e-4, second
> build). One-shot at 47612 fits (B1 g3.16e-3). Lesson: a ceiling test must include a one-shot build AT the
> ceiling (`--glr-ell0 <ceiling>`), not only the extension path. Parked fix: free Y and W before the eigensolve
> in the one-shot build. Follow-up (not done): snap to the ceiling when the next width would land
> within ~10% of it, which removes the near-cap double step. Also observed: a sketch that keeps all but a few of its
> columns (3999 of 4000) takes the ceil(1.1 kept/rho) branch, so the widths ran 4000, 6285, 9858,
> 15415, 21971 (five eigensolves) rather than doubling.

## Why

The GLR stage keeps the eigenpairs of F = S^-1 B S^-T above the cut (|lambda| > 1). Its sketch
width ell is fixed today (`--pencil-cache` + 200). A1 (gamma 1e-2) saturated its 8200 columns at
every build. A3 then measured the true rank at the cut: 15,229 at gamma 1e-2. Because F ~ 1/gamma,
the rank grows fast as gamma falls: ~1,000 at 1e0, ~4,300 at 1e-1, ~15k at 1e-2, roughly 50k at 1e-3
(extrapolated). A fixed ell fails both ways:
- too small, and it truncates by rank rather than by tolerance (A1);
- too large, and it pays for a wide sketch where the rank is small (gamma 1e0).

Both distort the method's cost as a function of gamma (L-curve study, purpose Cii) and the balance
between components (strong scaling, Biii). An adaptive sketch sizes ell to the rank at the
tolerance, up to a stated ceiling.

## What exists

- **lgpsf-hessian `lgh_glr_extend(glr, k_new, report)`** (public API; ScaLAPACK backend
  `lgh_glrd_extend_incr`):
  - The k_new new columns continue the same hashed sketch.
  - q power passes run on the new block only.
  - The new block is orthogonalized (BCGS2) against the old Q.
  - T is bordered by symmetry, then the dense eigensolve is redone at the new size.
  - The result is span-equivalent to a one-shot build at ell + k_new. Tests: `test_glr`
    (extend 30 + 10 == one-shot 40, spectrum to 1e-10) and ymir's gate G-D5 (PIG 2457,
    one-shot 2200 reproduced to the printed digit).
- **ymir `--glrd-extend k`:** only that gate (build at ell - k, extend once). No loop and no rule.

## Proposal

**Where.** The loop goes in lgpsf-hessian as a new entry point:

    int lgh_glr_compute_adaptive (Mat B, lgh_prior_t *prior, const lgh_glr_opts_t *opts,
                                  const lgh_glr_adapt_t *ad, lgh_glr_t **glr,
                                  lgh_glr_report_t *report);

It is reusable and testable in the library. ymir calls it in place of `lgh_glr_compute` when
adaptive mode is on.

**Parameters** (`lgh_glr_adapt_t`; ymir options in brackets):

| parameter | meaning | default |
|---|---|---|
| rho `[--glr-rho]` | oversampling condition: stop once kept <= rho * ell | **0.7** |
| ell_max `[--glr-ell-max]` | ceiling on ell (memory); beyond it the build is RANK-CAPPED | **30000** (confirmed by Nick) |
| ell0 `[--glr-ell0]` | first sketch width | 4000; later builds in a run start at max(ell0, ceil(prev_kept / rho)) |
| growth `[--glr-growth]` | width factor while the sketch is saturated | 2 |
| on/off `[--glr-adapt 0|1]` | adaptive mode | 1 in the H1EXP runs (0 keeps today's fixed ell = `--pencil-cache` + 200) |

The cut (`--pencil-engine-trunc`, |lambda| > 1), the power passes (q = 1), FLIP and the seed are
unchanged.

**Loop** (after each build or extension: kept, ell, next = |lambda| of the first mode not kept):

    ell <- ell0 (or the warm start); build
    repeat:
      if kept <= rho * ell:                   stop: TOLERANCE (the sketch is >= 1/rho wider than the rank)
      if ell >= ell_max:                      stop: RANK-CAPPED (kept at the ceiling's resolution)
      if kept == ell (saturated):             ell_new <- growth * ell
      else:                                   ell_new <- ceil(kept / rho) * 1.1     (aim just past the rule)
      ell_new <- min(ell_new, ell_max);  extend by ell_new - ell

- **Why the oversampling condition, not "next < cut":** with q = 1, the last Ritz values of a
  randomized sketch are biased low, so next can drop below the cut before every true eigenvalue
  above it is resolved. Requiring spare columns (ell >= kept / rho) is the standard safeguard.
- **Calibration:** the A4 validation run below measures directly whether rho = 0.7 recovers the
  rank A3 found (15,229).

**Logging** (one line per step; one summary per build):

    [PENCIL-GLRD-ADAPT] iter i step s: ell E kept K (K/E r) next X t_F Fs t_dense Ds
    [PENCIL-GLRD-ADAPT] iter i: final ell E kept K status TOLERANCE|RANK-CAPPED steps S t_engine Ts

T3 (the sweep) and T4 carry the kept rank, the final ell and the capped flag for each gamma.
A RANK-CAPPED build is reported as such, never as tolerance-limited.

## Costs and memory

- **F applies** (the Z-solves and B products): each column once, the same as a one-shot build at
  the final ell. Orthogonalization: about the same.
- **Dense eigensolves:** one per step at the full current size. With growth 2 the earlier steps
  add at most ~14% over the final one. The ceil(kept / rho) step usually stops the loop in one or
  two steps once the rank is bracketed.
- **Memory:** an extension briefly holds the old and the new Q (a copy) plus three k-column
  blocks, so the peak is about (ell_old + ell_new + 3k) columns of n_p-row slabs, more than a
  one-shot build at ell_new. ell_max must fit that peak on the chosen layout.
  - Rough estimate for 30k on 8 nodes: ~120-160 GB/node (with the CHOLMOD tiling fix).
  - To be measured (A4), not trusted.
  - A later improvement, if needed: preallocate Q with spare column capacity to avoid the copy.
- **Eigensolve grid:** production uses the 1D grid. At 30k on 384 ranks the dense eigensolve may be
  slow. A4 also times it, and `--glrd-grid2d 1` is the alternative.

## Determinism

- The final operator equals a one-shot build at the final ell (span-equivalent; to rounding).
- The final ell depends on the path (ell0, the warm start from earlier builds). So two runs agree
  when their builds follow the same sequence of widths. That holds within a run and across repeats
  with the same history.
- The hashed sketch keeps it partition-independent, as today.

## Implementation and tests (after review)

1. **lgpsf-hessian:** `lgh_glr_adapt_t`, `lgh_glr_compute_adaptive`, and report fields
   (final ell, steps, capped). Tests: adaptive == one-shot at the final ell (spectrum and kept);
   the rho stop; the ell_max cap with the capped flag; the warm start. n = 1, 2, 4.
2. **ymir `example/antarctica`:** the options above; the call in the pencil rebuild; the warm start
   across rebuilds; the log lines; `[CONFIG]` gains `glr-adapt` / `glr-rho` / `glr-ell-max` (the
   in-job check verifies them).
3. **Laptop:** ninth-continent mesh, adaptive against one-shot at the final ell.
4. **TACC A4 (skx-dev):** adaptive at gamma 1e-2 from ell0 = 4000 on 8 nodes, at A1's final
   iterate. Checks: it recovers ~15,229 kept; the peak memory; the per-step times.
5. **Then:** a new tag (with the CHOLMOD tiling fix), rebuild, re-gate; production flags
   (`flags.sh`) switch to adaptive with 8 nodes; wave B.

## Decisions (Nick, 2026-09-28)

1. ell_max = 30,000 columns.
2. ell0 = 4000 and growth = 2.0 as defaults.
3. Adaptive mode everywhere in the new configuration (every H1EXP run).
Plan approved; implementation per the steps above.
