# DEV2: the balanced and blocked sparse matvec (a development cycle)

This is not a paper run. It measures dev/archive/GLR-BALANCE-DESIGN.md against DEV1, using the same state
(A1's MAP), the same B (DEV1's fitted B, loaded, so no fit) and the same one-shot sketch
(ell = 22000).

**Variants, run back to back in the same job (so on the same nodes):**

| variant | flags | node counts |
|---|---|---|
| main | balance on, blocking on, 2D grid | every count |
| noblk | balance on, blocking off, 2D grid | 8 and 64 |
| nobal | balance off, blocking on, 2D grid | 8 and 64 |

**Nodes:** 4, 8, 16, 32, 64 and 128, two passes each (Nick, 2026-09-28). Jobs of up to 16 nodes
go on skx-dev (at most 4 queued jobs per user), the rest on skx.

**Expected, from the design note:**
- **Balance:** nnz max/mean per rank drops from 27-96 to 1.01-1.07 at 8-64 nodes, and to about
  2 at 128 (the longest-row floor).
- **Blocking:** 2.3-2.5x on the matvec (laptop).
- **2D grid:** the eigensolve should scale (it was flat on the 1D grid).
- **Memory at 4 nodes:** about 125 GB per node (140 GB on the heaviest node) against 192 GB.

**Binary:** tag E (environment/46-48).

**Run (Nick):** `DRY=1 bash run.sh`, then `bash run.sh`. Later, `SKIP_SUBMITTED=1 bash run.sh`
submits the jobs skx-dev refused.

**Sync:** `results_h1exp/common/sync.sh DEV2_glr_balance`.

## Read-out (2026-09-29; `python3 readout.py` -> readout.txt, dev2_scaling.pdf/png)

All 20 variant runs finished and passed the config check. Every run keeps 14,977; B's fingerprint
equals DEV1's.

**Build time (s, max over ranks, mean of 2 passes):**

| nodes | 4 | 8 | 16 | 32 | 64 | 128 |
|---|---|---|---|---|---|---|
| DEV1 | - | 902 | 697 | 478 | 384 | - |
| DEV2 main | 489 | 363 | 227 | 151 | 148 | 162 |
| noblk | - | 364 | - | - | **1485** | - |
| nobal | - | 524 | - | - | 163 | - |

**Findings:**
1. **Balance works as designed.**
   - nnz max/mean is 1.01-1.08 at 4-64 nodes, as predicted.
   - At 128 nodes it is 2.01, the predicted longest-row floor.
   - DEV2 is 2.5x (8 nodes) to 3.2x (32 nodes) faster than DEV1.
2. **Blocking is essential WITH balance at scale.** Without it, 64 nodes take 1485 s. Balancing
   spreads the coastal rows over many small patches, so every column's matvec exchanges with many
   ranks, and 66,000 per-column exchanges become latency-bound. Blocking sends one message per
   rank pair per 256-column tile. At 8 nodes the two are equal.
   **Decision 1 is settled: blocking on.**
3. **Balance without blocking** helps less: 524 s against 363 at 8 nodes, 163 against 148 at 64.
4. **Scaling of DEV2 main.**
   - Good to 32 nodes: 363 -> 227 -> 151 s (efficiency 0.60 at 32).
   - Flat beyond: 148 s at 64, 162 at 128.
   - At 64 nodes the non-scaling parts are:

     | part | seconds (max) |
     |---|---|
     | matvec phase | ~72 |
     | orth allreduce | 26 |
     | eigensolve | 17 |
     | T allreduce | 10 |
     | **together** | **~125 of 148** |

   - The matvec is limited by ghost exchange: 1.1 TB at 8 nodes, 6.7 TB at 64, 96% of it within
     nodes.
5. **The 2D grid did not make pdsyevd scale.** At ell 22000 it is 18 s at 8 nodes (as the 1D
   grid), smallest at 32 (11 s), then 17 s at 64 and 27 s at 128.
6. **The local orthogonalization** is the largest part at 4-16 nodes (57-45% of the build), and it
   scales well.
7. **Memory at 4 nodes:** 125.3 GB/node, max rank 2.9 GB. The a-priori estimate was about 125 GB;
   no out-of-memory.

**What limits scaling now**, all flat beyond 32 nodes:
- the matvec's ghost exchange (options: node-level sharing, or midpoint assignment; the treecode
  is parked);
- the orthogonalization and T allreduces, whose volume does not shrink with P;
- pdsyevd.
