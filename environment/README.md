# environment/ -- building and running on TACC Stampede3

The scripts used on Stampede3 (SKX nodes: 48 cores, 192 GB; queue `skx`, 48 h, 256 nodes max).  They are TACC-specific
(module names, `$WORK`, `idev`) and are the record of how the binary was built; a re-runner on another machine adapts them.
Scripts named `*_LOGIN_NODE.sh` do git work only; `*_IDEV.sh` run inside an `idev` session on a compute node.

**The binary of record is tag `paper-det-L` (2026-10-26)** on all four repositories: ymir-uqice `7deedebc` (branch `h1exp`),
lgpsf-hessian `7b81e91`, lgpsf `fef583e`, ellipsoid_tree `b96414c`.  Tag L is tag K (2026-10-20; ymir `ea17c718`) plus REG
preconditioning by the exact CHOLMOD factor; the libraries did not change.  Every run's `manifest.md` records the commits it ran from;
the production flags are `results_h1exp/common/flags.sh`, and `results_h1exp/common/env.sh` refuses a binary or a `[CONFIG]`
line that does not match the tag.

A fresh machine, in order:

    01_clone_ymir_LOGIN_NODE.sh          clone ymir-uqice (not publicly available); lgpsf, lgpsf-hessian and
                                         ellipsoid_tree are cloned from GitHub into $WORK the same way
    02_check_system_petsc_IDEV.sh        what the system PETSc modules offer (informational)
    03_clone_petsc_LOGIN_NODE.sh         PETSc 3.21 source
    04_build_petsc_IDEV.sh               PETSc configure + build (Intel MPI, MKL)
    31_petsc_reconfigure_hypre_IDEV.sh   + hypre (lgpsf-hessian's prior multigrid)
    59_env_snapshot_LOGIN_NODE.sh        the job environment as a file, the fallback when a node's module tree fails
    74_elpa_build_IDEV.sh                ELPA 2026.02.002, the GLR's eigensolver (`fetch` on the login node, then `build`)
    77_tagK_worktrees_LOGIN_NODE.sh      git worktrees of the four repositories at paper-det-K (`*-tagK`; refuses a tree at another commit)
    78_build_tagK_IDEV.sh                ymir + example/antarctica with lgpsf-hessian, CHOLMOD and ELPA; refuses a binary without the tag's strings
    79_ctest_tagK_IDEV.sh                lgpsf-hessian's tests (fit, CHOLMOD prior, GLR with ELPA, balance) at n = 1, 2, 4
    80_tagL_worktrees_LOGIN_NODE.sh      tag L: the ymir worktree ymir-uqice-tagL (the libraries' tag K trees reused, verified)
    81_build_tagL_IDEV.sh                the tag L build (script 78 with ymir-uqice-tagL); 79's tests stand (the library is unchanged)

Then the gate `results_h1exp/G0_gate/gate.slurm` (the production configuration end to end on a small mesh, judged by
`verdict.sh`), and the runs.  Why one worktree per tag: `dev/TWO-CHECKOUTS.md`.

`archive/` holds the build scripts of the earlier tags (C..J, 40-67), the diagnostic builds of the indefinite-preconditioner
investigation (68-73, 75-76: `diagK` there is unrelated to tag K), the first ymir builds (05, 25) and the n = 1 PIG smoke test
of tags A..G (`archive/smoke/`, superseded by the gate).  The tag list A..J with what each changed: `dev/archive/environment-README-history.md`
and the handoff history `dev/archive/H1EXP-HANDOFF-history.md`.
