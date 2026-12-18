# How the method got here

A record of how the LGPSF-GLR preconditioner and the Newton loop around it were developed, June to October 2026: what was
tried, what the experiments showed, and why each decision was made. It is written for two readers: someone who has read
the paper and wants to know why the method looks the way it does, and anyone (including us) who wants to revisit an idea
without repeating work that has already been done.

The chapters are distilled from the working records kept during development; the decision index below points into them.
The current method is described in `docs/` (written from the code); this folder explains how it came to be that way.

## Timeline

| period | phase | outcome |
|---|---|---|
| 2026-06-21 .. 07-06 | Gaussian PSF moment fits | Per-node moments of the impulse responses, a Gaussian kernel, block low-rank compression. Closed: moment extraction breaks down at rough friction. The lasting observation: the Hessian is a spike plus a smooth halo. |
| 07-15 | Physical length scales | The a-priori PSF width $\ell=\sqrt{4H\eta/\beta}$ traced to the literature; our anisotropy ratio corrected from $\sqrt2$ to 2. |
| 07-20 .. 07-30 | The method (Pine Island box, slices 0-40) | Comb probing, then the spike/smooth split, then random probing, then the Laguerre-Gaussian (LG) wedge, then a VarPro fit of each row's ellipsoid. |
| 08-05 .. 08-13 | Into the inversion code | GLR-Woodbury preconditioner, weighted symmetrization, the three-controller Newton strategy, the energy QC metric, the first MPI versions. |
| 08-14 .. 08-18 | Distribute and extract | Probe-covariance and T-matrix studies, the distributed GLR (ScaLAPACK), the cross-rank-count offset explained, the pipeline extracted into the public lgpsf-hessian library. |
| 08-30 .. 09-15 | The continent | Stampede3; CG instead of FGMRES, L-BFGS off; prior solves; the screened-Poisson surrogate for the a-priori ellipsoids; per-row work bound; row redistribution; the full Hessian found indefinite on the continent; area scalability. |
| 09-15 .. 09-30 | The paper's configuration | Saddle-free Newton tried and dropped; the H1 prior with an exponential friction law (H1EXP) and CHOLMOD prior solves; spectral estimators validated; tags A-F. |
| 10-02 .. 10-11 | The row fit, redone | A-priori ellipsoids simplified (tag G); the production mesh found too coarse for the fit, moved to albmap_40; THE TABLE adopted for the row search (tag H). |
| 10-12 .. 10-19 | Robustness at scale | GLR memory redesign (tag I), line-search failures made recoverable (tag J), the indefinite preconditioner at gamma 1e-3 traced to the dense eigensolver; ELPA adopted. |
| 10-16 .. 10-20 | The Newton loop, redesigned | The prior's mass shift raised to 2e-7; own outer CG, line-search fixes, the economic (ski-rental) rebuild rule (tag K). |

## Decision index

Status is at tag `paper-det-K`. "Ch." is the chapter of this folder that gives the evidence.

| decision | when | ch. | status |
|---|---|---|---|
| Probe with random vectors and fit each row by least squares in the probe index, instead of comb probing and interpolation | 07-21 | 3 | in force |
| Each row = a spike on the diagonal + a smooth part; the spike owns the whole diagonal | 07-21 | 3 | in force |
| The smooth part in the Laguerre-Gaussian wedge basis (no tuned width) | 07-21 | 3 | in force |
| The fit window is the deployed support | 07-22 .. 25 | 3, 4 | in force (the assembly cut, 4 fitted sigma, is inside it) |
| Fit each row's ellipsoid by VarPro (3 nonlinear parameters, centre pinned) | 07-22 | 4 | in force |
| Weighted symmetrization of the fitted operator | 07-29 | 5 | in force |
| Feed the sparse fit to a global low-rank (GLR) correction; compression is not the bottleneck, fit quality is | 07-29 | 5 | in force |
| Energy QC ratio (qcE) decides how many probes a build uses | 08-13 | 5 | in force |
| Gauss-Newton until rel_g 1e-1, then the full Hessian; the preconditioner always built from the GN Hessian | 08-09 .. 09-15 | 6 | in force |
| Ratio-based (Eisenstat-Walker) forcing rejected; forcing anchored on rel_g | 08-10 | 6 | in force ($\eta=\min(0.5, \mathrm{rel}_g^{1/2})$ on the continent since September) |
| Distributed GLR: dense eigensolve on the projected matrix, no compression of it (the T-matrix is dense) | 08-14 .. 08-16 | 7 | in force |
| White-noise probes (the coarse-mesh disadvantage vanishes under refinement) | 08-14 | 7 | in force |
| CG, not FGMRES, for the outer solve; L-BFGS off | 09-03 | 7 | in force |
| A-priori ellipsoids from a screened-Poisson surrogate | 09-06 | 7 | in force (simplified in tag G) |
| Saddle-free Newton tried (09-15) and dropped from the paper (09-20): within the spread of full Newton | 09-15 .. 09-20 | 6 | dropped (a later paper) |
| H1 prior, exponential friction law, CHOLMOD prior solves (H1EXP) | 09-26 | 8 | in force |
| No flow stretch; the surrogate's second moment used as is | 10-03 | 8 | in force |
| Production mesh albmap_75 -> albmap_40 (the fit needs resolved impulses) | 10-07 | 8 | in force |
| THE TABLE: every admissible guess climbs its own ladder; the best cross-validated entry ships | 10-11 | 8 | in force |
| Fixed doubling sketch ladder; prior factor shared per socket; a failed build is a hard error | 10-12 | 9 | in force |
| A failed state solve rejects the line-search trial instead of aborting | 10-13 | 9 | in force |
| ELPA replaces ScaLAPACK pdsyevd for the GLR eigensolve | 10-19 | 9 | in force |
| Prior mass shift delta 1e-8 -> 2e-7 | 10-16 | 10 | in force |
| Own outer CG: stop in the $M_L^{-1}$ norm, return the last positive-curvature iterate | 10-20 | 10 | in force |
| Rebuild the preconditioner when the CG time lost to staleness reaches the cost of a build (ski rental) | 10-20 | 10 | in force |
| REG's preconditioner by the exact CHOLMOD factor, like every other regularization solve (tag L) | 10-26 | 10 | in force |

## Chapters

[Start with chapter 1 →](01-gpsf-moment-fits.md)

1. [The problem, and Gaussian PSF moment fits](01-gpsf-moment-fits.md)
2. [Physical length scales](02-physical-length-scales.md)
3. [From probing the Pine Island box to the LG split](03-probing-to-lg-split.md) (slices 0-32)
4. [VarPro and the lgpsf library](04-varpro-and-lgpsf.md) (slices 33-39)
5. [Into the inversion code: GLR-Woodbury and symmetrization](05-glr-woodbury-and-symmetrization.md) (slices 40-42)
6. [The Newton strategy, from three controllers to GN-then-full](06-newton-strategy.md)
7. [Scaling to the continent](07-scaling-to-the-continent.md)
8. [The paper's configuration and the row fit on albmap_40](08-paper-configuration-and-row-fit.md)
9. [Robustness at scale: memory, failed trials, the indefinite preconditioner](09-robustness-at-scale.md)
10. [The tag K Newton loop](10-tag-k-newton-loop.md)

Also:
- [Tried and abandoned](tried-and-abandoned.md): every dropped idea, by topic, with the reason and the chapter.
- [Future directions](future-directions.md): parked ideas, each with a place to start.
- [Method notes](notes/README.md): the development-era write-ups (July-September), archived with working-record details
  removed.

"Slice $N$" refers to the numbered experiments of the working record, June-August; later work is cited by date.

The development records were kept with AI assistance (Claude, Anthropic); the chapters were drafted from them the same way
and checked against the original records.
