# Balancing the GLR build's sparse matvec (draft for Nick's review, 2026-09-28)

> **OUTCOME (Nick, 2026-09-29; CONFIRMED with the co-authors the same day): the paper uses BLOCKING
> ONLY** (`--glr-matvec-block 1`).  The sparse-matvec balance is an option, OFF by default and OFF
> (explicitly `--glr-balance 0`) in every paper run.  The FIT's row balance (`--pencil-balance
> 0.1`, lgpsf's water-filling) is unaffected and stays on.
> - No rebalancing and no node-level sharing: the GLR build is not a contribution of the paper,
>   and the balance machinery is complex for what it buys.
> - Balance stays implemented and tested in lgpsf-hessian, off by default, and is not used.
> - The 2D grid measured no benefit (DEV1 vs DEV2), so the 1D default stays.
> - Why: DEV2 (`results_h1exp/DEV2_glr_balance/`). Blocking alone takes the GLR build at ell 22000
>   from 902 to 524 s at 8 nodes and 163 s at 64. Balance adds about 30% at 4-16 nodes and
>   nothing at 64-128, where the ghost wall it creates offsets it.
> - Estimates for blocking only (from the blocking-only runs and the heaviest rank's nnz): about
>   715 / 524 / 345 / 220 / 163 / 130 s at 4 / 8 / 16 / 32 / 64 / 128 nodes.
> - The paper's story: the row fits scale; the simple GLR scales moderately (0.4 efficiency from 8
>   to 64 nodes); its absolute cost is modest next to the CG solves and the Stokes solves the
>   preconditioner saves.


## 1. The problem, measured

DEV1 (`results_h1exp/DEV1_glr_scaling/`: A1's MAP, one fixed B, one-shot ell 22000, 8 to 64
nodes) built the GLR preconditioner in 902, 697, 478 and 384 s. That is a 2.35x speedup for 8x
the nodes.

**The sparse matvec with B is the wall.** It is 67% of the build at 8 nodes and 81% at 64, and
it speeds up only 1.95x.

**The cause is the nonzeros per rank.** Rows per rank are balanced (max/mean 1.13); nonzeros are
not. nnz(B) max/mean per rank is 27, 43, 65 and 96 at 8, 16, 32 and 64 nodes. Matvec time is
proportional to the heaviest rank's nonzeros, at about 2 ns per nonzero per matvec.

The heavy rows are the coastal fast-flow regions, with large ellipsoids on a dense grid.

**Row lengths** (B from the DEV1 fit: 409,545 rows, 76.0M nonzeros):
- median 71, mean 185, 99th percentile 1,221, 99.9th percentile 14,508, longest 24,824;
- the heaviest 1% of rows hold 24% of the nonzeros.

**Best contiguous split** (same global order, only the ownership boundaries move):

| nodes | today (equal rows) | best contiguous split |
|---|---|---|
| 8 | 25 | 1.008 |
| 16 | 50 | 1.014 |
| 32 | 68 | 1.032 |
| 64 | 81 | 1.070 |

The today column is computed from the file and matches the measured values.

**The input vector must move with the rows.** Ghost traffic from B's pattern, per rank and per
column, at 64 nodes (8 nodes in parentheses):

| layout | ghost entries received, max | entries sent, max |
|---|---|---|
| today | 26k (29k) | 18k (9k) |
| rows balanced, input left in ymir's layout | 25k (25k) | **147k** (93k) |
| rows and input balanced | 25k (25k) | 24k (27k) |

## 2. What the fit's row-balance work gives us (and what it does not)

- **Not reused: the split or the water-filling rule** (lgpsf `row_balance.hpp`).
  - The weights differ. The fit weighs the fitting window (coarse points x LM evaluations); the
    matvec weighs the row's support in B (the fitted ellipsoid, after symmetrization).
  - Moving selected rows to arbitrary light ranks is right for a fit: it ships a package once
    and gets a few doubles back. It is wrong for a matvec: the moved row needs its input
    entries at every apply.
  - Contiguous splitting already reaches 1.01-1.07, and it keeps locality.
- **Not reused: the coarsening.** It bounds fit work and never changed B's nonzeros. Its matvec
  analogue, compressing the far field of wide rows, changes B. That is a method decision, and
  is out of scope here.
- **Reused: the design principle of `balance_rows`.** The split is a pure, deterministic
  function that every rank computes identically from gathered data, with no broadcast. The
  predicted max/mean is reported next to the achieved one.
- **Reused: the D1/D2 separation.** B keeps its home layout for everything else; only the
  matvec runs in the balanced layout.
- **Reused: the fit's lessons.**
  - A time's max/mean hides waiting inside collectives, so we meter nonzeros, not time.
  - Compare with control pairs.
  - The granularity floor (section 7).

## 3. Where in the stack: at the GLR boundary, in lgpsf-hessian

| layer | role | changed? |
|---|---|---|
| ellipsoid_tree | row supports (dual descent: ellipsoid tree against point ball tree) | no |
| lgpsf `mpi` | the fit (and its own balance) | no |
| lgpsf-hessian `lgh_fit_get_mat` | B as MPIAIJ in ymir's layout | no |
| **lgpsf-hessian GLR build** | a balanced view of B, used only by F's matvec | **yes** |
| ymir | owns the layout (also used by the PDE solves); one option and one log line | flag only |

**Why here.**
- A row's nonzeros are known only after the fit and the symmetrization.
- The imbalance is a property of this one consumer.
- ymir's partition serves the PDE solves, which dominate the Newton loop.
- Any B works (a fitted one, a loaded one), and nothing downstream of the build changes: the
  preconditioner applies use U, not B.

## 4. The mechanism

**Once per build** (kept on the GLR object, so extensions reuse it):
1. **Weights.** `w_i = nnz_i + c` from B's local rows. `c` is a small per-row constant for the
   vector work; default 1.
2. **Gather.** Allgatherv the weights: 409,545 ints, 1.6 MB per rank.
3. **The split, a pure function.**
   - A binary search on the bottleneck cap, with greedy contiguous fill; integer arithmetic,
     deterministic, identical on every rank.
   - It returns every rank's new row count, the achieved max/mean, and whether the
     longest-row floor binds.
   - It gets its own serial unit test: optimal against brute force on small cases.
4. **The balanced view of B.** `B_bal = MatCreateSubMatrix(B, rows, cols)`, with stride index
   sets giving each rank its new range for both rows and columns (layout L_bal). This is one
   parallel copy of B per build (76M nonzeros; seconds).
5. **The block move between layouts.** A plan to move dense blocks between ymir's layout L and
   L_bal: contiguous-to-contiguous, so mostly between neighbouring ranks, done with Alltoallv
   and counts from interval overlaps.

**In each F apply** (`lgh_glr_apply_F_block`; only the middle changes):

    M^{1/2} scale -> Z^{-T} solve (L)
    for each column tile (width tile = max(256, 8P) columns or so, bounded memory):
        move the tile of Y: L -> L_bal
        W_bal = B_bal * Y_bal          (column loop, or one MatMatMult: decision 1)
        move W_bal: L_bal -> L
    Z^{-1} solve (L) -> M^{1/2} scale

- **Memory:** the tile bounds the scratch at about 2 x (n_loc x tile) per rank, plus, with
  blocking, PETSc's ghost buffer (ghost rows x tile). There are no extra full-width slabs.
- **Later optimization (phase 2, only if the moves show up in the timing):** give the CHOLMOD
  block solve separate input and output layouts. The Z^{-T} solve would then write straight
  into L_bal and the Z^{-1} solve would read from it, which removes both moves. The CHOLMOD
  solve already redistributes its block to whole columns, so the change is local to it.

**The memory rule: full-width ell blocks always stay in ymir's layout.** Only B_bal and
tile-width blocks ever live in L_bal.

**Why.** Balancing nonzeros unbalances rows: the interior ranks take many light rows. In the
best split of the continental B:
- at 8 nodes, a rank owns up to 6,577 rows, 6.2x today's 1,067;
- at 64 nodes, up to 1,072 rows, 8x the mean.

Any rows x ell array in L_bal inherits that 6-8x skew.

Per rank at ell = 30,000 (the adaptive ceiling), 8 nodes, one-shot:

| item | today | balanced, tiled (256) | balanced, untiled |
|---|---|---|---|
| baseline (ymir, PETSc, CHOLMOD factor; from DEV1) | ~1.2 GB | same | same |
| Q, Y, W slabs (ymir's layout, at most 1,202 rows) | 865 MB | same | same |
| CHOLMOD tiles, T, V, T column store, eigensolve workspace | ~200 MB | same | same |
| B_bal | -- | ~2.4 MB | ~2.4 MB |
| input and output blocks in L_bal | -- | 27 MB | 3.2 GB |
| move buffers | -- | ~27 MB | ~3 GB |
| PETSc ghost buffer if blocking (<= 25k ghost rows x tile) | -- | ~51 MB | ~6 GB |
| **total, heaviest rank** | **~2.3 GB** | **~2.4 GB** | **~6-12 GB: out of memory** |

- **Tiled:** the extra memory is set by the tile width, not by ell.
- **Untiled:** the heavy-memory ranks are contiguous, so they share nodes, and 48 of them
  exceed a 192 GB node.
- **At 64 nodes:** the tiled extra is about 4 MB plus the ghost buffer, which does not shrink
  with P.
- **Adaptive mode:** its extension peak stays entirely in ymir's layout, so it is unchanged.
- **Phase 2 (CHOLMOD folding)** must follow the same rule: F becomes one per-tile pipeline,
  Z^{-T} solve -> move -> B -> move -> Z^{-1} solve. The per-tile buffer in L_bal is then
  CHOLMOD's tile (max(2048, 8P) columns): about 160 MB on the heaviest interior rank at 8
  nodes.

**Off, or not applicable:** a shell B (not AIJ) or `balance = 0` keeps today's path exactly.
The report says which path ran.

## 5. Interfaces

**lgpsf-hessian:**
- `lgh_glr_opts_t.balance` (0 off, 1 on) and `.balance_row_cost` (c, default 1).
- `.matvec_block` (decision 1).
- **Timer rows:**
  - `bal_setup`: weights, gather, split, B_bal, move plan;
  - `bal_exch`: the two moves, with bytes and calls;
  - `matvec` then times the multiply only.
- **Report fields:** nnz max/mean in both layouts, the predicted max/mean, and whether the
  floor binds.

**ymir:**
- `--glr-balance 0|1`, `--glr-balance-row-cost` and `--glr-matvec-block` (decision 1).
- The `[CONFIG]` line gains `glr-balance`.
- A `[PENCIL-GLRD-BAL]` line: the nnz max/mean before and after, predicted and achieved.

**`flags.sh` (paper runs, after validation):** `--glr-balance 1 --glrd-grid2d 1`. Both
together with the pending `--glr-adapt 1` and 8 production nodes.

## 6. Tests and validation

1. **lgpsf-hessian unit tests, at n = 1, 2, 4:**
   - the split: optimal against brute force; deterministic; handles empty ranks and a row
     heavier than the mean;
   - the move: round trip bitwise;
   - on a synthetic B with deliberately skewed rows, balanced and unbalanced builds agree to
     1e-12. Not bitwise: the local/ghost split of each row's sum changes;
   - nnz max/mean after equals the predicted value;
   - a shell B falls back.
2. **Laptop:**
   - ninth mesh at n = 4: balanced and unbalanced spectra agree to rounding; the timers add up;
   - the continental B in the laptop microbenchmark (already run, section 8).
3. **TACC, DEV2 (a new folder next to DEV1):**
   - the same B (`DEV1_glr_scaling/fit/B.petsc`), the same ell 22000, 8, 16, 32 and 64 nodes,
     two passes, balance on, 2D grid on;
   - `skx-dev` for 8 and 16 nodes, `skx` for 32 and 64 (skx-dev takes at most 4 queued jobs
     per user);
   - to separate the effects, add balance-off / 2D-on runs at 8 and 64 nodes (4 more jobs);
   - read out with DEV1's `readout.py` and `plot_scaling.py`, extended with the new rows.

## 7. Limits, and what this does not fix

- **The granularity floor.** A contiguous split cannot beat the longest row (24.8k nonzeros).
  - From the pattern: 1.07 at 64 nodes, **about 2.0 at 128 nodes** (6,144 ranks).
  - The remedies are splitting heavy rows across ranks with reduced partial sums (engineering),
    or compressing the far field of wide rows (a method change). Neither is needed through 64
    nodes, but both matter for R10 at 128.
- **The ghost-exchange floor.** The heaviest ranks receive about 25k ghost entries per column
  in every layout: the longest rows' support. At 64 nodes that is about as large as each rank's
  share of nonzeros (26k), so the matvec there becomes about half communication.
  - Blocking amortizes the latency, not the volume.
  - DEV2 measures it.
- **The dense collectives (option C):** 7.9 GB per rank in the orthogonalization allreduces and
  3.9 GB in the projection allreduces, whatever P; the flat T scatter. Deferred until the matvec
  is fixed, per Nick. The 2D eigensolve grid is in scope now (flags only).

## 8. Decision 1: the block matvec

**Measured on the laptop** (continental B, 64 columns, `MatMatMult` MPIAIJ x MPIDense against
the column loop; results agree to 1e-16; tile 16 and 64 perform the same):

| layout, ranks | column loop | block product | speedup |
|---|---|---|---|
| 1 rank | 4.57 s (0.94 ns/nnz/col) | 1.92 s (0.39 ns) | 2.4x |
| equal rows, 4 ranks | 2.83 s | 1.13 s | 2.5x |
| balanced, 4 ranks | 1.91 s | 0.75 s | 2.5x |

On 4 laptop cores balancing gains only 1.48x against the ideal 2.08x: all 4 ranks share one
memory bus. On TACC, today's single heavy rank per node cannot use the node's bandwidth, so
balancing should gain closer to the full ratio there.

**Benefit after balancing:**
- At 8 nodes the balanced matvec should be about 25-30 s of a build of about 330 s. Blocking
  saves about 15 s (5%).
- At 64 nodes it saves a few seconds, and it cuts the ghost exchanges from 66,000 to
  66,000 / tile, which matters for latency.

**Cost:**
- PETSc supports it natively, and the tile loop exists anyway (section 4), so it is about
  5 lines plus a test.
- It adds a second code path (shell B keeps the loop) and one memory term (PETSc's ghost buffer
  for a tile).

**Options:**
- **(a) Include it, default on.**
- (b) Include it, default off, and compare in DEV2.
- (c) Defer it.

**Recommendation: (b).** It costs almost nothing given the tile loop, and DEV2 then measures
its benefit at scale directly instead of from a laptop extrapolation. We decide the default from
that.

## 9. Order of work (after approval)

1. lgpsf-hessian: the split and the move plan (pure functions, unit tests).
2. lgpsf-hessian: B_bal and the tiled matvec path in F, the options, timers and report; tests at
   n = 1, 2, 4.
3. ymir: the options, `[CONFIG]`, `[PENCIL-GLRD-BAL]`; laptop check on the ninth mesh.
4. Commit (ymir with Nick's OK), tag E, TACC build (environment scripts 46-48), DEV2.
5. Read-out, then decide: blocking default, phase 2 (CHOLMOD folding), the dense collectives.
