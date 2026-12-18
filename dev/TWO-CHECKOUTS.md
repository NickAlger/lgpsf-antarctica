# The two-checkout scheme on Stampede3 (lgpsf-antarctica campaign, set up 2026-09-22)

*Why.* Slurm jobs read the ymir binary when they start, not when they are submitted. Wave 1
and its follow-ons (R2 reps, R3 segments, R5 rungs) were queued against the tag A binary, and
the paper needs those runs to stay at tag A. Meanwhile new instrumentation (the `--spectral`
drivers: Lanczos, PCG, SLQ, timing, dump, impulse; plus the fit-dump v6 fix in lgpsf-hessian)
had to be compiled and run. Rebuilding in place would have silently changed the binary under
the queued jobs. So tag B lives in a second checkout with its own build, and the tag A checkout
is never touched again.

*The two trees.*

| | tag A (paper-det-A) | tag B (paper-det-B) |
|---|---|---|
| ymir | `$WORK/ymir-uqice` (branch psf-hessian, c52a569f) | `$WORK/ymir-uqice-B` (git worktree, 640c264f) |
| lgpsf-hessian (header-only, compiled in) | `$WORK/lgpsf-hessian` (904439b) | `$WORK/lgpsf-hessian-B` (worktree, f5c575c) |
| lgpsf, ellipsoid_tree | `$WORK/lgpsf` 9be5af7, `$WORK/ellipsoid_tree` b96414c | same checkouts, same commits (both tags point at them) |
| binary | `$WORK/ymir-uqice/arch-selfbuilt-petsc/example/antarctica/.libs/ant_map_solve` | same path under `ymir-uqice-B` |

Tag A binary = Newton runs (R1, R2, R3, R5, I5, R0). Tag B binary = everything in wave 2b
(I3, I7, R4c `albmap75_B`, R6/R7/R8 spectra, R10 strong scaling). Tag B is a superset: the
golden PIG smoke gate is bitwise identical between the two binaries, so the Newton path did
not change, only new drivers were added.

*How scripts pick a tree.* `results/common/env.sh` sets
`YMIR_REPO="${LGA_YMIR_REPO:-$WORK/ymir-uqice}"` and
`LGH_REPO="${LGA_LGH_REPO:-$WORK/lgpsf-hessian}"`. `BIN`, `ANT`, `BUILD_DIR` follow
`YMIR_REPO`, and env.sh exits if `BIN` does not exist. The tag-B run scripts (I3, I7, R4, R6,
R10) export `LGA_YMIR_REPO` and `LGA_LGH_REPO` with the `-B` defaults before sourcing env.sh,
and re-export them inside the sbatch body so the compute node resolves the same tree. The
tag-A scripts export nothing and get the defaults. Overriding is done by setting the two
variables in the environment before running any script. `manifest.sh` records the ymir and
lgpsf-hessian commits from whatever `YMIR_REPO`/`LGH_REPO` resolved to, so each run's manifest
says which tree built it. The rebuild helper
`environment/archive/25_pull_rebuild_fitwall_and_threads_ab_IDEV.sh` honours the same two variables.

*Gotchas already hit.*
- The paper-det-B tag on lgpsf-hessian moved once (fit dump v6), so the worktree was made
  after `git fetch --tags --force`.
- The ymir worktree needs `git submodule update --init --recursive` (sc, p4est) before
  bootstrap.
- Do not source env.sh in a fresh worktree before the build exists. It exits.
- `git pull` in ellipsoid_tree prints a detached-HEAD message because it sits on a tag.
  Harmless.
- Run outputs are not tracked in git. The laptop pulls them with `results/common/sync.sh`.
  Data policy (outputs outside the TACC clone) is decided but not yet implemented.
- Nothing runs on Stampede3 from an AI session. Nick runs the commands and pastes output.

*The full checklist with exact commands* is in `dev/archive/PLAN-history.md`, "TAG B
CHECKLIST (2026-09-22)", and the job ids of wave 2b are just below it.
