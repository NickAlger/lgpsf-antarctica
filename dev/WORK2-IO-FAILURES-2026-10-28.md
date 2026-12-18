# /work2 read failures killed or hung waves B-C jobs at launch (2026-10-27/28)

Status (2026-10-28): every job of the 50-job block is accounted for -- 37 good, 6 still running at the sync, 6 failed at
launch and to be resubmitted.  The launch watchdog `lga_launch` (common/env.sh, a50ea1f) is in, so a repeat costs at most
20 min of the job's nodes and needs no one watching.

## What happened

The 50 jobs of the 2026-10-27 block (H1EXP-HANDOFF.md, START HERE 2026-10-27; tag L) were submitted together.  Six of them
failed while `ibrun` was starting the 1152 ranks: the dynamic loader could not read a library from /work2
(`ant_map_solve: error while loading shared libraries: <lib>: cannot read file data: Input/output error`, a few `Error 108`),
usually next to TACC's node-health message `/work2 is mounted not "FULL" nor "IDLE"!`.  Not one solver line ran in any of
them.  Times are CDT, from each job's mem_node0.txt; durations from it or sacct.

| job | run | started | outcome | failed loads (library) |
|---|---|---|---|---|
| 3644047 | `g1e-1/gn_lg10_lanczos` (T4) | 10-27 | the job script could not read `common/env.sh` (Input/output error); died at once | -- |
| 3644070 | `g1e-2/full_lg100_lanczos_tight` | 10-27 18:30 | every rank failed, ibrun exited 255 after ~2 min | 48 (libpetsc) |
| 3644059 | `g1e-3/gn_lg25_lanczos` (T4) | 10-27 16:46 | **hung**; TIMEOUT at its 5 h wall (sacct) | 47 (libmangll) |
| 3644066 | `g1e-2/full_lg10_lanczos_tight` | 10-27 18:18 | **hung** 7.6 h; cancelled by Nick | 187 (libymir 94, libpetsc 46, libHYPRE 47) |
| 3644073 | `g1e-2/gn_reg_pcg_random` | 10-27 22:56 | **hung** 3.0 h; cancelled by Nick | 31 (libymir) |
| 3644080 | `g1e-2/gn_reg_pcg_gradient` | 10-27 23:55 | **hung** 2.1 h; cancelled by Nick | 93 (libpetsc) |

**Why the hangs.**  When only SOME ranks failed to load, the rest waited in MPI start-up forever, so the binary never exited.
The job's watcher only stopped on a `[CONFIG]` match or mismatch; "line missing" meant "check again in 30 s", so it waited until
the wall or a `scancel`.  env.sh's retries (ldd for up to 10 min, the module chain's five attempts and snapshot fallback) run on
the head node BEFORE the launch and passed in every one of these jobs (`env check OK`); nothing retried the launch itself.
Cost of the four hangs: ~17.6 h x 24 nodes = ~420 node-hours.

## Diagnosis

A transient fault of /work2 on some compute nodes at the moment the libraries were read; not the method and not the tag L build:

- **The files are intact.**  Jobs with the same binary and libraries started cleanly in the same minutes as failed ones
  (full_lg25_tight at 18:19 beside full_lg10_tight at 18:18; gn_lg10_pcg_random at 22:56 beside gn_reg_pcg_random) and ran to
  completion or are still running.
- **Node-shaped.**  The failed-load counts are close to multiples of one node's 48 ranks (47, 48, 93, 187 ~ 4 x 47), which points
  at individual nodes' /work2 clients, consistent with the node-health message.  The node lists are not in our logs; sacct has
  them (below), for a report to TACC.  TACC policy: no `--exclude`.
- Different libraries in different jobs (libpetsc, libymir, libHYPRE, libmangll), so no single file.
- Same family as the earlier launch failures (the Lmod tree, 2026-10-09/13; the `0:53` deaths on a stalled `$WORK`, 2026-10-01).

The detection string (`error while loading shared libraries` or `Input/output error` before `[CONFIG]`) matches exactly the five
failed logs of this block and none of the good ones.

## The fix: lga_launch (common/env.sh, a50ea1f)

Used by R6_spectra/run.sh, common/newton_run.sh and common/oneshot.sh (every job type of the campaign) instead of the bare
`ibrun ... &` and watcher:

- a start-up I/O error before `[CONFIG]`: kill the attempt, keep its log as `<log>.launchN`, wait 60 s, launch again;
- no `[CONFIG]` 20 min (`LGA_LAUNCH_BUDGET`, 1200 s) after the FIRST attempt began: `[LAUNCH] LAUNCH FAILURE`, the job cancels
  itself (exit 4) -- this covers both repeated errors and a silent hang;
- the run exits before `[CONFIG]` with no such error (a genuine early crash): not retried, its exit code returned;
- after `[CONFIG]`: the configuration watcher as before (a mismatch cancels the job).

Nothing a run keeps is written before `[CONFIG]`, so an attempt is a clean restart.  Laptop test with a stub ibrun: start
normally / I/O error and hang then start / always fail / hang silently / early crash / config mismatch -- all six as intended.
Not exercised on TACC yet: that killing an attempt takes its remote ranks down with it (if not, they idle until the job ends,
which matters only when a later attempt starts).  The six jobs that were running at the sync were launched before the fix.

## Runs to redo (nothing finished in them; none wrote a checkpoint)

On TACC, after `git pull` in `$WORK/lgpsf-antarctica`:

```bash
cd $WORK/lgpsf-antarctica/results_h1exp && source common/map.env && LGA_RES=$PWD lga_map
FN_BETA="$MAP_BANK.it$(printf %02d $((10#$LGA_FN_ITER)))"; echo "$MAP_BETA | $FN_BETA"   # .../beta.petsc | .../beta.petsc.it21
R=R6_spectra/run.sh
# T4 entries (table.sh settings)
PAIR=gn_lg10 GAMMA=1e-1 BETA=$MAP_BETA MODE=lanczos INC_RTOL=1e-4 K=200 RHS=random SEGMENTS=1 RESTART=0 WALL=05:00:00 FORCE=1 bash $R
PAIR=gn_lg25 GAMMA=1e-3 BETA=$MAP_BETA MODE=lanczos INC_RTOL=1e-4 K=200 RHS=random SEGMENTS=1 RESTART=0 WALL=05:00:00 FORCE=1 bash $R
# full-Hessian tight spectra (waveD settings)
PAIR=full_lg10  GAMMA=1e-2 BETA=$MAP_BETA MODE=lanczos INC_RTOL=tight K=400 RHS=random SEGMENTS=1 RESTART=0 WALL=12:00:00 FORCE=1 bash $R
PAIR=full_lg100 GAMMA=1e-2 BETA=$MAP_BETA MODE=lanczos INC_RTOL=tight K=400 RHS=random SEGMENTS=1 RESTART=0 WALL=12:00:00 FORCE=1 bash $R
# REG PCG (waveD settings)
PAIR=gn_reg GAMMA=1e-2 BETA=$MAP_BETA MODE=pcg K=300 RHS=random   SEGMENTS=1 RESTART=0 WALL=12:00:00 FORCE=1 bash $R
PAIR=gn_reg GAMMA=1e-2 BETA=$FN_BETA  MODE=pcg K=300 RHS=gradient SEGMENTS=1 RESTART=0 WALL=12:00:00 FORCE=1 bash $R
```

`FORCE=1` because each directory's manifest records a submitted job.

Submitted 2026-10-28 at 7c0bf79: 3652223, 3652225, 3652226, 3652229, 3652230, 3652231 (in the order above).

## The rest of the block (synced 2026-10-28)

| status | runs |
|---|---|
| good (37) | R2 rep3 (converged, 30 its, 6.2 h), rep4 (40 its, 6.6 h); FR a/b/c; I3 map/it00/it07/it19/it27; R4c both; T4 1e0 (5), 1e-1 (4), 1e-3 (4); 1e-2: T4 column (5), GN tight (5), full lg25 / lg55 tight |
| running at the sync, progressing (6) | full_reg tight (3644072); PCG random lg10/25/55/100 (3644074/75/76/78); PCG gradient lg55 (3644082) |
| R3 (3643997) | running, healthy (in the indefinite -> positive-definite transition) |

## For a report to TACC (optional)

```bash
sacct -j 3644047,3644059,3644066,3644070,3644073,3644080 -X --format=JobID,State,Start,End,Elapsed,NodeList%120
```
