# Development notes

<!-- nav -->
[← Future directions](../future-directions.md) · [Contents](../README.md)
<!-- /nav -->

LaTeX method notes written during development (July to September 2026), archived with working-record details removed. Each has its `.tex` source
and the built `.pdf`. They record the reasoning at the time; some details were later changed, and the chapters of
`docs/history/` say what was kept. Edits for archiving only removed internal paths, file and script names, and run
identifiers. The mathematics and the results are unchanged.

| file | date | summary | chapter |
|---|---|---|---|
| `lengthscale-notes.tex` | 2026-07-15 | Candidate formulas for the a-priori PSF width of the basal-friction Hessian, traced to the literature. Derives the anisotropy ratio 2 (not $\sqrt2$) and the constant-coefficient width $\sqrt2\,\ell$. | 2 |
| `random-split-notes.tex` | 2026-07-21 | The smooth-plus-spike model, fitted from a few random matvecs by a two-unknown least squares at every node. Also a deflation identity in the regularization-whitened space that did not pay as a preconditioner correction. | 3 |
| `lg-split-method-notes.tex` | 2026-07-22 | The full one-knob method: random probing, diagonal spike plus Laguerre-Gaussian wedge features, cross-validated depth, and the accuracy ladder. Validated against 500 real Hessian applies on the Pine Island box. | 3 |
| `varpro-ellipsoid-notes.tex` | 2026-07-23 | Fitting each row's ellipsoid by variable projection (Levenberg-Marquardt over the ellipsoid, linear LG coefficients eliminated). This repairs the inflated a-priori widths at rough friction. | 4 |
| `sym-weighting-note.tex` | 2026-07-29 | Why the plain average $\frac12(A+A^T)$ corrupts weak rows next to strong ones, and the row-norm-weighted symmetrization that fixes it (slice 40). Includes one figure. | 5 |
| `deflation-notes.tex` | 2026-07-30 | Low-rank deflation of the fitted operator's error from free probe residuals and from a few extra applies: Rayleigh-Ritz, multisecant/Nyström, Riemannian fits, and a value pass, with what each did to CG. | 5 |
| `glr-woodbury-formulas.tex` | 2026-08-14 | The GLR preconditioner's formulas as first implemented: randomized eigendecomposition of the prior-whitened misfit Hessian, the apply, the Woodbury solve, and the memory layout with a replicated $T$. | 5 |
| `glr-distributed-design.tex` | 2026-08-16 | The distributed GLR design: BCGS2 orthogonalization, $T$ and $V$ in 2D block-cyclic layout, implicit $U=QV$, incremental rank growth, and spectral functions for solves, sampling and log-determinants. | 7 |
| `surrogate-notes.tex` | 2026-09-06 | The screened-Poisson surrogate for the a-priori ellipsoids, set against the local formula and the recipe then in use. Covers how a prior is compared with a fitted ellipsoid and what lgpsf does with the prior. | 7 |

`figures/` holds the one figure the notes include (`sym-weighting-note.tex`).
