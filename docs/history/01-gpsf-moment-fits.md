# 1. The problem, and Gaussian PSF moment fits

<!-- nav -->
[Contents](README.md) · [2. Physical length scales →](02-physical-length-scales.md)
<!-- /nav -->

*June 21 to early July 2026.*

The question of this period: can the data-misfit Hessian of the basal friction inversion be approximated well enough,
from a handful of Hessian applies, by giving every impulse response a Gaussian shape fixed by its moments? The answer
was no, for a specific reason, and that reason shaped everything that followed.

## The problem

We invert surface velocity observations of an ice sheet for the basal friction field $\beta$ (a log-friction field on
the base of the ice), under a nonlinear Stokes model of the ice flow. The inversion minimizes a data misfit plus a
regularization by Newton's method. Each Newton step solves $H p = -g$, where $g$ is the gradient and

$$H = H_d + \alpha^2 R$$

is the reduced Hessian: $H_d$ is the (Gauss-Newton) data-misfit Hessian, $R$ the regularization Hessian and
$\alpha$ the regularization weight. In this period $R = A M_L^{-1} A$ was a bi-Laplacian, with $A = aK + bM$ a shifted
Laplacian ($K$ the stiffness matrix, $M$ the mass matrix) and $M_L$ the diagonal lumped mass matrix.

$H_d$ is dense, and it is available only through matrix-vector products: each product costs a pair of linearized
Stokes solves (a forward and an adjoint). Forming it is out of the question even for the test problem used here, the
grounded catchment of Pine Island Glacier with $N = 6557$ basal nodes: one apply took about 50 s in the debug build
of the time, so the dense $H_d$ would have cost $N$ applies, roughly days of computing. The currency of every
experiment in this history is therefore the number of Hessian applies.

A cheap surrogate $\widetilde H_d \approx H_d$ is useful twice: as a preconditioner, $\widetilde H_d + \alpha^2 R$
cuts the conjugate gradient iterations (one apply each) of every Newton step; for sampling the posterior, a surrogate
rebuilt cheaply as the chain moves gives a spatially varying proposal. The
prior-preconditioned alternative, a low-rank approximation of the prior-preconditioned $H_d$, needs a rank that
grows as $\alpha$ shrinks or the domain grows; approximating $H_d$ itself does not have that problem in principle.

## The method: moments, Gaussians, block low rank

The starting point was the point spread function (PSF) approach of Alger, Hartland, Petra and Ghattas, *Point spread
function approximation of high-rank Hessians with locally supported nonnegative integral kernels*, SIAM J. Sci.
Comput. 46 (2024), arXiv:2307.03349. Write $H_d = M_L \Phi M_L$, where $\Phi$ is the discrete integral
kernel; the impulse response at a point $x$ is the kernel column $\phi_x(y) = \Phi(y, x)$. If the kernel is
nonnegative, each $\phi_x$ is a scaled probability density with a volume $V(x)$, mean $\mu(x)$ and covariance
$\Sigma(x)$. All three moment fields come from six applies of $H_d$, to the polynomials $1, x, y, x^2, xy, y^2$:

$$V = M_L^{-1} H_d\, 1, \qquad \mu^i = (M_L^{-1} H_d\, x^i)/V, \qquad \Sigma^{ij} = (M_L^{-1} H_d\, x^i x^j)/V - \mu^i \mu^j,$$

with $/$ and products taken pointwise. The Gaussian PSF (GPSF) approximation replaces each $\phi_x$ by the Gaussian
with those moments, truncated to the ellipsoid of $\tau$ standard deviations around $\mu(x)$. Sources whose moments
were unusable (a covariance that is not positive definite, an aspect ratio above 10, or a tiny volume) were masked:
their columns were set to zero.

The kernel was then compressed as a block-row low-rank (BRLR) matrix: the sources were partitioned into spatial
blocks, and each block of kernel rows was factored by adaptive cross approximation (ACA). The symmetrized result,
$\widetilde H_d = M_L \Phi^{\mathrm{sym}}_{\mathrm{BRLR}} M_L$, fed a global low-rank (GLR) step: a randomized
symmetric eigensolver applied to the prior-preconditioned operator

$$F = M_L^{1/2} A^{-1} \widetilde H_d A^{-1} M_L^{1/2} \approx U \Lambda U^T,$$

computed with the regularization weight absorbed into $A$, so that $\widetilde H_d + \alpha^2 R = A M_L^{-1/2}(I + F)
M_L^{-1/2} A$. Replacing $F$ by $U|\Lambda|U^T$ gives the GLR approximation $\widetilde H_{GLR}$, which is inverted by
the Woodbury formula. Taking $|\Lambda|$ rather than discarding negative eigenvalues makes the preconditioner positive definite by construction; $H_d$ is a Gauss-Newton
Hessian, so negative eigenvalues of the approximation are artifacts. The whole chain ran inside the inversion code
(ymir), built on a laptop for the first time for this purpose, on top of an earlier prototype library that provided
the Gaussian kernel and the ACA.

The first checks were encouraging: the BRLR matched its dense Gaussian kernel to $10^{-3}$, and on smooth random
inputs the approximation reproduced the true $H_d$ to about 38%.

## The mass-matrix lesson

The first GLR spectra scaled badly with $\alpha$, and the approximation was 15.5% non-symmetric. The first diagnosis
(a misplaced inner mass matrix, with the asymmetry as its fingerprint) was wrong, and a component-by-component audit a
day later replaced it. The Gaussian kernel already carried both lumped masses, so it approximated $H_d$ itself; the
asymmetry was ordinary approximation error of the per-column Gaussians, which symmetrization handles. The real defect
was in the new glue that formed $F$: it computed $A^{-1}\widetilde H_d A^{-1}$, missing the outer $M_L^{1/2}$ on each
side, and so measured the data-informed spectrum against $A^2$ instead of against the actual regularization
$A M_L^{-1} A$. The glue had been modelled on a reference function that was no longer on any live call path.
With the factor restored, the in-code randomized $F$ matched an independently formed dense $F$ to $10^{-3}$, and the spectrum changed materially (the largest
eigenvalue rose by about $7\times$, the count above 1% of it from 222 to 495).

The habit that came out of this: write down the domain and range of every operator in the chain before writing glue
code.

## Robust on paper, modest in practice

With the mass factor fixed, a Rayleigh-Ritz study on 100 smooth probes, with the GLR built at a smooth $\beta$ (the
MAP point at strong regularization, $\alpha = 10$), gave the generalized eigenvalues of $H u = \lambda \widetilde H_{GLR} u$
for free over a sweep of $\alpha$. They stayed in $[1.05, 12.6]$ and stopped moving below $\alpha \approx 10^{-4}$: the
preconditioned condition number $\kappa$ saturated at about 12 as $\alpha \to 0$, and $\lambda \ge 1$ throughout (the
approximation under-estimated the true misfit in every probed direction). This was a lower bound from a 100-dimensional
subspace, but it suggested the $\alpha$-independence the method was after.

The preconditioner inside the Newton loop told a different story. A fair comparison took care: the default baseline
was L-BFGS seeded by the prior, not the bare prior; per-Newton-step counts were confounded by diverging trajectories;
and with loose Stokes tolerances the FGMRES residual kept decreasing while the true residual floored near
$3 \times 10^{-3}$. With tight sub-solves, the bare prior as baseline and one linear system solved twice, two findings
stood:

- **The GLR degrades with the roughness of $\beta$.** Built at an early Newton iterate at $\alpha = 0.01$, the
  approximation had 28 negative eigenvalues in $F$, and the Krylov residual showed long plateaus ("shelves"); built
  at the smooth initial guess, it had none and converged geometrically. Across build points, the fraction of masked
  sources and the number of negative eigenvalues rose together, up to 87% masked and 225 negatives at
  $\alpha = 0.003$.
- **Even from a clean build, the advantage narrows as $\alpha$ shrinks.** Built at the smooth $\alpha = 10$ MAP point,
  the GLR needed 39 iterations against the prior's 77 at $\alpha = 0.01$ (to $10^{-6}$), but 147 against 183 at
  $\alpha = 0.003$, and the prior led for the first 60 iterations there. GLR iterations grew faster with $1/\alpha$
  than the prior's.

![Impulse responses of $H_d$ on the Pine Island catchment (full domain and zoom): compact, mostly a sharp peak at the source, and truncated where the source sits on the margin.](figures/ch01_impulse_responses.png)

![As the build point gets rougher, the share of masked sources (bars) and the number of negative eigenvalues of $F$ (line) rise together.](figures/ch01_roughness_vs_negatives.png)

![The same preconditioner recipe built at a smooth $\beta$ (green, no negative eigenvalues) and at a rough Newton iterate (red, 28 negatives): the rough build produces the convergence shelves.](figures/ch01_construction_point_shelves.png)

![Built at the smooth point, the GLR beats the prior by about $2\times$ at $\alpha = 0.01$ (solid), but only by $1.24\times$ at $\alpha = 0.003$ (dashed), where the prior leads until a crossover near iteration 60.](figures/ch01_alpha_narrowing.png)

The eigenvectors explained the gap between the bound and the solves. At $\alpha = 0.01$ the GLR-preconditioned
spectrum was a band $\theta \in [0.98, 7.8]$ ($\kappa \approx 8$, against about 116 for the prior), with no
over-correction at the low end, but 152 modes above 2. The worst of them lay inside the span of $U$: they were
captured and mis-corrected (the approximation overestimated the top eigenvalue by about 7%), and they were localized
at the outflow margin and the Pine Island Bay embayment, where the impulse responses are cut off by the boundary.
A dense, non-clustered band of that kind costs far more Krylov iterations than its condition number suggests.

![The twelve worst modes of the GLR-preconditioned operator at $\alpha = 0.01$: localized near the outflow margin, with a clean interior.](figures/ch01_outlier_modes.png)

## Diagnosis: the moments, not the code

The underperformance was not a bug. The $\alpha$ bookkeeping, the mass factors, the ACA (after pivoting on magnitude
and raising the rank cap, the spectrum did not change) and the low-rank path were each ruled out. What remained was the moment extraction itself. The moment formulas divide by $V$ and weight the kernel
by $x^2$, so they are dominated by the tails. Where $\beta$ is rough the kernel has negative lobes, $V$ approaches
zero or changes sign, and the covariance stops being positive definite; near the boundary the kernel is a truncated
Gaussian, whose moments are biased (volume lost, mean pushed inward, normal variance shrunk). Roughness made the misfit
informative, which is when a preconditioner is needed, and at the same time corrupted the moments it was built from.
Building at a smooth $\beta$ decoupled the two, but only as a rescue: the Newton iterates that need the preconditioner
are the rough ones.

## Repairing the moments

Three repairs were derived, prototyped in Python against impulse responses computed at chosen nodes, and then
implemented in the inversion code as switchable options:

- **Sinusoid probing.** Apply $H_d$ to $\cos(k\cdot x)$ and $\sin(k\cdot x)$. For a Gaussian row,
  $\log|\hat g(k)| = \log V - \tfrac12 k^T \Sigma k$ and $\arg \hat g(k) = -k\cdot\mu$, so $V$ and $\Sigma$ come from a
  linear least-squares fit of the log-magnitude and $\mu$ from the phase. The probes are bounded, $V > 0$ by
  construction, and nothing is divided by a small volume. Seven applies (one wavelength of about five PSF widths, three
  directions) did as well as 33.
- **Mills-ratio de-truncation.** Model a near-boundary response as a Gaussian truncated by a half-plane at distance
  $d$ and invert the truncated-normal moments in closed form, with $z = d/\sigma_\perp$ and the inverse Mills ratio
  $\lambda(z)$. Sinusoids cannot remove this bias: to leading order they return the same truncated moments as the
  polynomials. Taking $z$ from the mesh geometry worked; inferring it from the response to a boundary-strip probe did
  not (the ratio is noise wherever $H_d$ is weak).
- **A mesh-size floor on the eigenvalues of $\Sigma$**, at a fraction of the local node spacing, against sub-mesh slivers on the coarse interior
  mesh. It over-rounds genuinely elongated responses, so it is not free.

The repairs addressed different failures and composed. At the smooth $\beta$, the number of non-positive-definite
covariances fell from 301 to 206 with sinusoids and to 129 with sinusoids and de-truncation (of 5075 active rows), and
the median per-column error fell from about 0.62 to 0.35. The clearest gain was coverage: polynomial moments masked
every high-flux source at the discharge inlet as a sliver (aspect 12 to 15, true aspect about 6), leaving a hole in
the operator exactly where most ice leaves the catchment.

![Three sources at the discharge inlet: the true response and the Gaussians from each moment variant (ellipse = 1 sigma). Polynomial moments give slivers that the mask drops; sinusoid and de-truncated moments keep them.](figures/ch01_inlet_reconstructions.png)

The inlet study also taught a lesson about metrics: aspect ratio, per-column $L^2$ error and the operator's action on
random vectors gave three different verdicts on de-truncation at a corner source (a win; $0.45 \to 1.49$; $-19\%$).
The per-column metric punished a peak displaced by $0.8\sigma$ with the total mass right; the operator action, which
is what a preconditioner sees, barely noticed.

Every number in this section is from one problem at one smooth $\beta$, and every repair keeps a Gaussian shape, which
cannot represent a negative lobe. The two tests that would have decided the line, the repairs at a rough $\beta$ and an
end-to-end Krylov comparison with repaired moments, were planned but not run: the repairs were prototyped and tried in
preliminary experiments, then dropped quickly when fitting replaced moment extraction. There are no plans to revisit them.

## Why the line was closed

Two observations made at the start of the next thread (the slice record, July 20) settled it. In slice 3, impulse
columns of $H_d$ at the MAP point carried 31% to 97% of their $L^2$ norm on the source node itself: the Hessian is a
**spike plus a smooth halo**, interior columns being nearly discrete deltas, narrower than the mesh. On held-out white
noise the diagonal accounted for 77.9% of the squared error of a smooth interpolated kernel, and correcting only the
diagonal halved the operator error (0.427 to 0.203). No smooth Gaussian kernel carries a sub-mesh spike. The same slice found that ACA could
under-converge silently on the weakly connected Pine Island blocks: 0.53 against 0.445 for a dense SVD at the same
tolerance, with the solver reporting convergence. Dense SVDs were used from then on.

So the problem was the estimator, not its implementation. The method that replaced it fits each row instead of
matching moments: random probes, a per-row least-squares fit of a diagonal spike plus a smooth part in a
Laguerre-Gaussian basis, with the ellipsoid supplied a priori from physics (chapter 2) and later fitted (chapters 3
and 4). The GLR-Woodbury stage survived nearly unchanged.

## What we kept

- The function-space bookkeeping: $H_d = M_L \Phi M_L$, the prior-preconditioned operator
  $F = M_L^{1/2} A^{-1} \widetilde H_d A^{-1} M_L^{1/2}$, and the Euclidean-symmetric eigenproblem it gives.
- The GLR-Woodbury preconditioner built from a randomized eigendecomposition of $F$, with $|\Lambda|$ to make it
  positive definite.
- The founding observation that the Hessian is a spike plus a smooth halo, and that the diagonal must be measured, not
  modelled.
- Measuring a preconditioner by true residuals with tight inner solves, against the bare prior.
- Judging an approximation by its action as an operator, not by per-column error or conditioning.
- Dense SVDs instead of ACA for block compression.

## What we dropped, and why

- **Moment extraction (polynomial or sinusoid).** It breaks down where $\beta$ is rough (negative lobes, $V \to 0$),
  which is where the preconditioner is needed; repairs helped at a smooth $\beta$ but cannot model a spike or a
  negative lobe.
- **The Gaussian kernel shape.** It cannot carry the sub-mesh spike on the diagonal.
- **The good-source mask.** It removes bad sources rather than repairing them, leaving holes at the discharge inlet.
- **Building at a smooth $\beta$** (the large-$\alpha$ MAP point) as a fix. It rescued the build but is not available
  during a Newton solve at small $\alpha$; building after one prior-preconditioned step made $\beta$ rougher, not
  smoother.
- **ACA.** It under-converged silently on these blocks.

## Sources

- The GPSF integration records, 2026-06-24/25, and the running summary note (through 2026-07-22).
- The mass-matrix audit and fix plan with its validation, 2026-06-25/26.
- The function-space framework note (GPSF and BRLR chain, sinusoid probing, truncation correction) and the GPSF
  algorithm notes, June to July 2026.
- The GLR robustness studies, 2026-06-26; the frozen-preconditioner record, 2026-07-01/02.
- The smooth-$\beta$ diagnosis and outlier-eigenvector study, 2026-07-02/03.
- The boundary-moment, inlet de-truncation, failure-mode, moment-module and probe-choice notes, 2026-07-03/04.
- The slice record, slices 0-3, 2026-07-20, and the project summary of 2026-08-24 (problem statement and its section
  on this era).
- Published: N. Alger, T. Hartland, N. Petra, O. Ghattas, *Point spread function approximation of high-rank Hessians
  with locally supported nonnegative integral kernels*, SIAM J. Sci. Comput. 46 (2024), arXiv:2307.03349.

<!-- nav -->
[Contents](README.md) · [2. Physical length scales →](02-physical-length-scales.md)
<!-- /nav -->
