# R5 alpha = 3.16 rung cancelled 2026-09-24

Job 3519855 (`R5-a3.16`, pending on priority, never started) was cancelled by Nick on
2026-09-24; the remaining rung (alpha = 1) was not submitted.

Reason: the paper's problem setup changed (heat-flux units fix, Laplacian regularization,
exp friction law; see `../../H1EXP-PLAN.md`). The regularization study is redone as a
cold-start L-curve sweep under `results_h1exp/`, which replaces this continuation chain.
Completed rungs of this chain stay as the record of the old configuration.
