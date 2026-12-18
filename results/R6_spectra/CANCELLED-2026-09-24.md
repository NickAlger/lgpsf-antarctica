# R7 (REG Lanczos, K = 8000) cancelled 2026-09-24

Cancelled by Nick on 2026-09-24, together with their queued follow-on segments:

| job | pair | state at cancel |
|---|---|---|
| 3528194 | `a10/gn_reg_lanczos_K8000` | running ~16.7 h (segment 1 of 3) |
| 3528195, 3528196 | same, segments 2-3 | pending (dependency) |
| 3528198 | `a10/full_reg_lanczos_K8000` | running ~14.6 h (segment 1 of 3) |
| 3528199, 3528200 | same, segments 2-3 | pending (dependency) |

Reason: the paper's problem setup changed (heat-flux units fix, Laplacian regularization,
exp friction law; see `../../H1EXP-PLAN.md`), so every paper result is rerun under
`results_h1exp/`. The old-configuration REG spectra are no longer needed for the paper, and
R7 was the most expensive item still running (~2000 node-hours remaining).

Resumable: both directories keep their Lanczos checkpoints (`state.txt` last written
2026-09-24 16:42 for gn_reg and 16:27 for full_reg, TACC clock; `--spectral-ckpt 100`).
`RESTART=1 PAIR=<gn_reg|full_reg> MODE=lanczos K=8000 NODES=8 bash run.sh` continues from them.
Keep the directories.

Not cancelled, allowed to finish: the R6 jobs 3528176-3528180 (LGPSF Lanczos, K = 500) and
3528201 (`gn_reg_slq_K80`, the SLQ count check, now the only REG spectral number for this
configuration).
