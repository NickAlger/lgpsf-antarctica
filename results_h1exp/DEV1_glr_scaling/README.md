# DEV1: strong scaling of the GLR build (a development cycle)

This is not a paper run. R10 (F2) stays in wave D, which is on hold. When it runs it keeps its
planned problem configuration, gains this instrumentation and new plots, and may use different
node counts (4 and 128 are candidates).

**Why.** Some curves in the old configuration's strong-scaling plot did not scale as hoped. This
cycle measures the GLR build alone, broken into its parts, so that if a curve flattens we can see
which part is responsible.

**Setup (decided by Nick, 2026-09-28)**
- **State:** A1's converged MAP (gamma 1e-2, albmap_75).
- **B:** fitted once with 50 probes, ladder off. The `fit/` job on 8 nodes saves it with
  `--pencil-save-B`, and every timing job loads it with `--pencil-load-B`, so there are no
  probes or re-fits. The parameter numbering is partition-independent: on the laptop a B saved at
  4 ranks loads at 4, 2 and 1, and the spectra agree to 5e-12 of |lambda|max.
- **Sketch:** one-shot, ell = 22000, q = 1, 1D eigensolve grid, paper pencil flags otherwise.
- **Nodes:** 8, 16, 32 and 64, two passes each. Jobs of up to 16 nodes go on skx-dev (its node
  limit), larger ones on skx.
- **Binary:** tag D worktrees (`$WORK/ymir-uqice-D`, `$WORK/lgpsf-hessian-D`).

**Run (Nick, on TACC):** `DRY=1 bash run.sh` to look, then `bash run.sh`. Afterwards, on the
laptop, `results_h1exp/common/sync.sh DEV1_glr_scaling`. B.petsc is excluded by sync's `*.petsc`
rule.

**What each timing job records.** Per build (`step 1`):
- a `[PENCIL-GLRD-TIME]` header: total max/mean, peak RSS after the range finder, T and the
  eigensolve, rows and nnz(B) per rank;
- one line per region, each with max and mean over ranks, bytes, and calls:
  - `setup`, `omega`, `f_scale`;
  - the solves: `zt_solve` and `z_solve`, split into `zs_exch` / `zs_copy` / `zs_local`;
  - `matvec`;
  - orthogonalization: `orth_local`, `orth_red`;
  - `copy`;
  - projection: `t_gemm`, `t_red`, `t_scatter`;
  - eigensolve: `eig_work`, `eig`;
  - `select`, `check`.

The top-level rows partition the build. Each region is also a PETSc event (`LghGlr*`) in
`logview.txt`, which adds message counts. Also recorded: `-memory_view` and `mem_node0.txt`.

## Read-out (2026-09-28; `python3 readout.py`)

All 9 jobs finished.
- **Same B everywhere:** N 409,545, nnz 75,969,372, |B|_F equal to 13 digits.
- **Same result everywhere:** kept 14,977 of ell 22,000, next 0.9999.
- **Pass-to-pass spread:** under 4%.

**Build time, max over ranks (s):**

| nodes | 8 | 16 | 32 | 64 |
|---|---|---|---|---|
| build | 902 | 697 | 478 | 384 |

That is a 2.35x speedup for 8x the nodes (efficiency 0.29).

**Finding 1: the sparse matvec is the wall, from an nnz imbalance of B.**
- **Share of the build:** matvec is 605 of 902 s at 8 nodes (67%) and 311 of 384 s at 64 (81%).
  Its speedup from 8 to 64 nodes is 1.95x.
- **The imbalance:** rows per rank are balanced (max/mean 1.13), but nonzeros are not.
  - nnz(B) max/mean per rank: 27 at 8 nodes, 43 at 16, 65 at 32, 96 at 64.
  - The heaviest rank holds 5.39M nnz at 8 nodes, 7% of all of B.
- **Matvec time tracks that rank's nnz:** about 112-131 s per M nnz, i.e. 66,000 SpMVs at about
  1.7-2 ns per nonzero, memory-bound.
- **The time meter hid it.** The per-region time max/mean is 1.00, because the other ranks wait
  inside MatMult's ghost exchange for the heavy rank.
- **PETSc agrees:** in the LghGlrMatvec event the flop max/min over ranks is 201 at 8 nodes and
  909 at 64.

**Finding 2: the dense collectives do not shrink with P.** Each rank's traffic is the same at
every node count:
- orth_red: 7.9 GB and 2,060 allreduces per rank; 79 -> 26 s.
- t_red: 3.9 GB per rank; 14 -> 10 s.
- t_scatter: 3.0 s at every P (every rank walks all ell^2 entries).
- eig: pdsyevd on the 1D grid, 18 -> 16 s (no scaling).

Together these are about 55 s at 64 nodes. They are the next wall once the matvec scales.

**Scales well:**
- the CHOLMOD solves (superlinear, 12-13x; exchange 14x);
- orth_local (8.3x), omega, f_scale, copy.

**Memory:** 2.0 GB/rank at most at 8 nodes (about 98 GB/node); ample headroom.

**The fit (the fit job, 8 nodes; context only):** probes 425 s and fit 823 s, against a GLR build
at ell 2000 of 64 s. qcE 0.175.
