# docs/pencil -- the pencil preconditioner, equations as implemented

Terse "equations as implemented" summaries of the LGPSF-GLR Hessian approximation pipeline,
one document per component, in the style of `../model/continental_model.tex`.
Written from the code (lgpsf, lgpsf-hessian, ymir-uqice `example/antarctica`), not from the
method writeups.
All seven are current for tag `paper-det-K` (2026-10-22).

- `overview.tex` — start here: the pipeline's stages, inputs/outputs, the approximation stack,
  the objects exchanged, the paper's parameters, the cost per build in the expensive primitives,
  determinism, and the document map. Defers all details to the five documents below. The outer
  Newton loop and the rebuild schedule are out of scope for the series (Nick, 2026-09-25).
- `single_row_fit.tex` — one row, fixed mode set, fixed start, given batch (the innermost fit):
  LG modes (N-dim, spherical harmonics, oscillator eigen-equation), spike, ellipsoid
  parameterization, the (whitened) least-squares problem, VarPro + Levenberg-Marquardt (Kaufman)
  with parameters. Started 2026-09-25.
- `mode_ladder.tex` — the loop around that fit for one row (tag H, 2026-10-11: THE TABLE): wedge mode
  family and proposal sequence, the two-column counting rule, the four guesses (a-priori at the surrogate
  mean, circles h / sigma_max / 3 sigma_max), CV score and admissibility (containment with the displacement,
  the floor in quadrature spacings), the table (algorithm box: per-guess cold climbs, fixed and fitted
  entries, patience per guess, selection with the fitted-parameter tie-break), what ships (no re-score, no
  guard; diagnostics), and tag G's shared ladder for the record (warm start, certificate, baseline guard,
  and what it shipped when no candidate was admissible). 2026-09-25; tag G 2026-10-04; tag H 2026-10-11.
- `operator_fit.tex` — one build of the sparse B ~ H: the probed operator (GN misfit Hessian,
  probe tolerance), hashed whitened probes (algorithm box), windows by dual-tree descent
  (ellipsoid_tree cited), the fit batch (window coarsening above 3000 points -- 250 since tag H -- algorithm box;
  moved here from single_row_fit 2026-09-25), per-row dispatch, sparse assembly on the tau=6 support (and,
  since 2026-10-04, what tag G assembles for a row whose fitted covariance is not finite), weighted
  symmetrization, held-out QC metrics (qcE, qcM, per-row split), the probe ladder (algorithm
  box), then the MPI/thread implementation (layout, halo plan, row redistribution with the
  water-filling box, distributed symmetrization, QC reductions, determinism). 2026-09-25.
- `glr.tex` — sparse B to the global low-rank preconditioner, traced from the Newton-CG solve
  in ant_map_solve: the regularization square root factored out (F = S^-1 B S^-T, H(c) = S(F+cI)S^T),
  the randomized subspace-iteration build (algorithm box; NOT Lanczos), FLIP treatment and
  truncation, the master formula and every downstream operation (solve, apply, factor / sample,
  pow, filter, logdet) with which the paper's runs call, the correction stage (kept for the MCMC
  work), then the distributed-memory section (row
  slabs, BCGS2, near-square BLACS grid, block-cyclic T, ELPA two-stage eigensolve, implicit U). 2026-09-25; tag K 2026-10-22.
- `apriori_ellipsoids.tex` — the per-node covariance handed to the fit, traced from the pencil
  rebuild: the coupling length sqrt(4 H eta / b) with the 50 km cap (the along-flow membrane
  length; across the flow ell/2), the screened-Poisson surrogate operator (a = 2 H eta in tag G, the
  geometric mean of the two membrane coefficients; lumped screening, absorbing velocity-fixed nodes,
  CG+GAMG), the surrogate Hessian M A^-1 M W A^-1 M F, the moments from the six centred polynomial
  matvecs (V, mu, Sigma_s; flags), the covariance as is (tags C-F: calibration /4 and flow stretch
  1.67), the 0.25-mass eigenvalue floor and the isotropic fallback (tags C-F: the drag-smoothed
  local recipe).  2026-09-25; tag G 2026-10-03.
- `prior_solves.tex` — the regularization solvers the GLR stage assumes (split out of glr.tex
  2026-09-25): GAMG-preconditioned GMRES for single vectors, blocked Chebyshev (fixed count from
  Lanczos bounds) around a hypre block V-cycle with constant deflation, CHOLMOD for H1EXP;
  parameters and distributed implementation.
- `build_cost.tex` — asymptotic serial / parallel flops, memory and communication of one build's three stages
  (row fits; sketch basis: B applies, Z solves, BCGS2; reduced eigensolve), derived from the documents above, not
  measured; inferences marked. 2026-10-23.

The series' update history (tags C..I), the 2026-09-25 review pass and cold-read test: `dev/archive/docs-changelog.md`.
