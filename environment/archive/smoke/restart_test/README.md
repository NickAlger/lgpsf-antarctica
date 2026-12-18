# The restart-mechanism test (2026-09-17)

R3 runs in chained 48 h segments, so a stopped-and-restarted run must report the same
results as an unbroken one.  Test on the PIG smoke problem in the REG configuration
(`--pencil-prec 0 --strategy-cg-budget 0 --sfn 0`, GN -> full at rel_g 1e-1), one rank:

- `unbroken.log.gz`: 6 Newton iterations from the standard initial guess, bank saved.
- `restart_nooffset.log.gz`: restart from the bank at iteration 3 with `--load-beta` and
  `--forcing-g0` only.  The Newton solve is identical to 9 digits, but the line search
  started at alpha 0.5 instead of 1: ymir starts the line search at 0.5 for the first three
  iterations of a RUN, keyed on the run-local index.
- `restart_offset3.log.gz`: the same restart with `--iter-offset 3` (ymir c52a569f).
  Costs, gradient norms, accepted alphas and per-iteration solve counts match the unbroken
  run's iterations 3-5 to every printed digit.  The restart's only extra work is its
  initial state + adjoint solve before iteration 0, which the accounting subtracts.

`run.sh` / `rerun.sh`: the exact commands (laptop paths).  Rerun this after any change to
the restart flags or the line search.
