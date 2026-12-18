# The n = 1 smoke test and its expected numbers

The PIG-box golden run (2457 elements, alpha^2 = 1e-2, pre-2026-09-15 schedule pinned
with `--sfn 0 --pencil-build-gn 0`) at one rank is bitwise reproducible on a given build,
so it is the gate a re-runner passes before spending allocation.  Command (laptop paths;
on TACC use `08_golden_smoke_test.slurm`):

    mpiexec -n 1 ant_map_solve -o antarctica_options_a001_tight_2457.ini \
      --PETSc:file petsc.neumann_opt_local_tightface_ro --forcing quadratic \
      --pencil-prec 1 --pencil-engine 1 --strategy 1 --strategy-qc2 0.3 --strategy-qc3 0.2 \
      --strategy-stage2-iter 2 --strategy-refit-iters 4 --strategy-stage3-iter 7 \
      --strategy-drift 1e9 --pencil-cache 2000 --pencil-zsolve 3 --optim-rtol 1e-5 \
      --sfn 0 --pencil-build-gn 0

    ./check_repro.sh compare n1_reference_<date>.fp run.log    # the semantic gate
    ./check_repro.sh strict  n1_reference_<date>.log run.log   # full-log diff (timings excluded)

Reference since 2026-10-03: `n1_reference_2026-10-03.{log,fp}` (tag G: ymir `7d48212c` on `h1exp`,
lgpsf `72d1c3b` (JacobiSVD everywhere), lgpsf-hessian `ac89624`, ellipsoid_tree `b96414c`; laptop
arch-opt).  The golden command carries no tag G flags (its a-priori path is the old local recipe), so this
run exercises tag G's binary on tag F's configuration: the FINGERPRINT IS IDENTICAL to the 09-30
reference (`check_repro.sh compare` says REPRO OK: same cost 7.695867, 12 Newton / 117 CG, kept
739 / 1806 / 2158, Krylov totals 22707); the SVD change is invisible at this level.  The strict log diff
shows only wall-clock lines and the new `[CONFIG]` fields.

Earlier: `n1_reference_2026-09-30.{log,fp}` (tag F: ymir `1a789a93` on `h1exp`,
lgpsf-hessian `ac89624`, lgpsf `9be5af7`, ellipsoid_tree `b96414c`; laptop arch-opt).  Same converged
cost 7.695867 (misfit 1.057346, regularization 6.638520), 12 Newton iterations, 117 CG iterations,
same build schedule and kept modes as the 09-22 reference; the fingerprint differs ONLY in the Krylov
iteration counts (totals 22643 -> 22707): the nine warm-started adjoint solves now run to 1e-10 ||b||
instead of the loosened tolerance (H1EXP-HANDOFF.md, 2026-09-30), 4 to 12 more iterations each.  The
strict log diff additionally shows the new adjoint log line and the tag D/E instrumentation lines
([PENCIL-GLRD-TIME], [PENCIL-GLRD-BAL]).  So a tag F binary matches this reference bitwise apart from
wall-clock lines, and matches the 09-22 fingerprint apart from those Krylov counts.

Earlier: `n1_reference_2026-09-22.{log,fp}` (the tag B candidate: ymir psf-hessian with the
I3 / I4 / I6 / I7 drivers, laptop opt build; identical to the 09-17 reference apart from wall
lines), previously `n1_reference_2026-09-17.{log,fp}`, ymir `bbb4bc3a` (psf-hessian), lgpsf
`9be5af7`, lgpsf-hessian `904439b`.  Converged cost 7.695867 (misfit
1.057346, regularization 6.638520) in 12 Newton iterations, 117 CG iterations.
The earlier archive (2026-08-25 / 09-02) reaches the same cost by a slightly different path
(kept rank 737 vs 739 at the iteration-2 build): the library defaults changed in between
(window coarsening on, row balance).  A same-libraries A/B of ymir `3c171c70` vs `bbb4bc3a`
(the I2 edit) is bitwise identical apart from wall-clock lines.  Refresh this reference at
tag A and again at tag B.
