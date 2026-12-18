# 2. Physical length scales

<!-- nav -->
[← 1. The problem, and Gaussian PSF moment fits](01-gpsf-moment-fits.md) · [Contents](README.md) · [3. From probing the Pine Island box to the LG split →](03-probing-to-lg-split.md)
<!-- /nav -->

Every row of the Hessian approximation is fitted inside a window around its node, and the fit starts from a guess of the
row's shape: an ellipse (in 2-D, the basal plane) that says roughly how wide the impulse response is and which way it
points. Probing tells us that shape only at a cost in Hessian applies. The question of this phase, July 2026, was whether
the shape could be predicted *a priori*, from fields the inversion already has (ice thickness, viscosity, friction,
velocity), with no Hessian applies at all, and how good such a prediction is.

The answer was yes, to within a calibration constant: the map from basal friction to surface velocity is a low-pass
filter with a physical length, and that length predicts the width of the point-spread function (PSF) of the data-misfit
Hessian. This chapter records where the formula comes from, two errors in our first derivation and how they were caught,
how the prediction compared with measured widths on Pine Island Glacier, and the one place it failed badly.

## The coupling length (early July)

Notation. $H$ is ice thickness, $\eta$ the depth-averaged effective viscosity, $\beta$ the basal drag coefficient in a
linear sliding law $\tau_b = \beta u$, and $(u, v)$ the horizontal velocity. The data-misfit Hessian is
$\mathcal{H}_d = J^\top S^{-1} J$, with $J$ the linearized parameter-to-observable map and $S$ the noise covariance. By
"PSF width" we mean the second-moment width of a row of $\mathcal{H}_d$ about its diagonal entry; $\Sigma(x)$ is the
$2\times2$ covariance of that normalized row, and $\bar\sigma = (\det\Sigma)^{1/4}$ its geometric-mean width. Here $\eta$ is the viscosity of the
sources ($\tau = 2\eta\dot\varepsilon$); ymir and the paper use $\tau = \eta\dot\varepsilon$, so the code's
$\ell = \sqrt{4H\eta/\beta}$ is $\sqrt2$ times this chapter's $\ell$: the along-flow standard deviation of the velocity
response.

Linearize the shallow-shelf (SSA) momentum balance about the current state with $\mu = H\eta$ held locally constant. A
point perturbation $\delta\beta$ forces it with $u_0\,\delta\beta$, where $u_0$ is the background velocity, and the
velocity response decays over the membrane coupling length

$$\ell = \sqrt{\frac{4H\eta}{\beta}} .$$

The friction field reaches the surface only through this smoothing, so $\ell$ should set the width of $J$'s kernel and
hence of $\mathcal{H}_d$'s rows. On the Pine Island Glacier (PIG) basal mesh (6557 basal nodes, the grounded catchment)
every ingredient was already available from a forward solve: $H$ from the geometry, $\eta$ from the solver's viscosity
field (averaged over depth and onto basal nodes by nearest neighbours), $\beta$ at a smooth MAP point, and the observed
surface velocity for direction. The median $\ell$ was 12.3 km, about 7 ice thicknesses.

## Where the formula comes from (mid-July)

A literature review on 2026-07-15 traced each piece and re-derived it independently (symbolic expansion, and an FFT
solve on a periodic grid assembled from the PDE).

- **The length itself is Hindmarsh's.** Hindmarsh (2006) gives $L = (4\eta u_*/(\rho g \epsilon))^{1/2}$ (p. 1756);
  with $\beta u = \rho g H \epsilon$ this is exactly $\sqrt{4H\eta/\beta}$. He also coined the term "membrane" stresses.
  Williams, Hindmarsh and Arthern (2014) restate it as their Eq. (28), and call it quantitatively different from Kamb
  and Echelmeyer's longitudinal coupling length. A trap for readers of Hindmarsh: his $\beta$ is a compliance, not a
  drag (drag is his $C_L$).
- **Kamb and Echelmeyer (1986)** have the same algebra (their Eq. (11), $\ell = \sqrt{4 n \bar u_0 h \bar\eta/\tau_0}$)
  for a different object: their $\tau_0/\bar u_0$ lumps internal deformation with sliding, and their no-sliding limit
  is $\ell/h = 2/\sqrt3 \approx 1.15$. SSA is plug flow, so ours is their all-sliding limit. They remain a useful check
  on magnitude: their §6 gives $\ell/h \sim 7$ for $n = 3$ ice sheets, against our PIG median of 7.07.
- **Gudmundsson (2008)** never writes the length, but it is in his Fourier abbreviations
  $\xi = \gamma + 4\bar h j^2 \eta$ and $\nu = \gamma + \bar h j^2 \eta$ (Eqs. 18, 25), whose $\gamma$ is our $\beta$ for
  a linear sliding law. Gudmundsson and Raymond (2008) found empirically that basal slipperiness is resolvable from
  surface data only above about 50 ice thicknesses along flow, and noted qualitatively that transverse resolution may be
  finer.
- **Robinson, Goldberg and Lipscomb (2022)** give a depth-integrated (DIVA) generalization,
  $L_m = \sqrt{4\mu H_0/\beta + \tfrac43 H_0^2}$ in our symbols (their Eq. (39); their $\eta \equiv \beta H/\mu$ is
  dimensionless, not a viscosity), and their Appendix A reads $L_m$ as a measure of the averaging kernel of the forward
  operator. Its floor $(2/\sqrt3)H$ coincides with Kamb and Echelmeyer's no-sliding limit. Pure SSA has no floor
  ($\ell \to 0$ as $\beta \to \infty$); at $\ell/H \approx 7$ on PIG this did not matter.

What the review left as ours: the anisotropy ratio below, and the step from the forward operator to $\mathcal{H}_d$.
For constant coefficients and white noise, $\mathcal{H}_d$ is convolution by the autocorrelation of the forward kernel,
and its geometric-mean width is exactly $\sqrt2\,\ell$ with no free parameter, whether one or both velocity components
are observed.

The review also corrected a framing in our first notes, which called the "a few ice thicknesses" result robust across
the model hierarchy. That merges two mechanisms acting on different basal fields: bed *topography* reaches the surface
by vertical transfer over about 1-20 $H$, while basal *drag* reaches it by horizontal membrane coupling over $\ell$,
which can be tens of $H$ or more. The short length is a topography result; the drag length is the one that matters here.

## The anisotropy: $\sqrt2$, then 2

Our first notes wrote the linearized operator as $4H\eta\,\partial_{\parallel\parallel} + 2H\eta\,\partial_{\perp\parallel} - \beta$
and concluded that the response is longer along flow by $\sqrt2$. Both the operator and the ratio were wrong.

Expanding the standard SSA balance (MacAyeal 1989, Eq. (1)) at constant $\mu$ gives, for the $x$-momentum equation,

$$4\mu\,u_{xx} + \mu\,u_{yy} + 3\mu\,v_{xy} - \beta u .$$

The transverse coefficient on $u$ is $1\cdot\mu$, not $2\mu$: the $2H\eta$ we had used belongs to the cross term
$\partial_x(2H\eta\,v_y)$, which acts on the other velocity component. The Fourier symbol has eigenvalues
$\beta + 4\mu|k|^2$ (longitudinal mode) and $\beta + \mu|k|^2$ (shear mode), so the two decay lengths are $\ell$ and
$\ell/2$. The second moments of the forward Green's function are $\sigma_\parallel = \sqrt2\,\ell$ and
$\sigma_\perp = \ell/\sqrt2$: **a ratio of 2**. The ratio survives the passage to $\mathcal{H}_d$ exactly
($\sigma_\parallel = 2\ell$, $\sigma_\perp = \ell$).

The $\sqrt2$ came from mixing conventions: $\sqrt{2H\eta/\beta} = \ell/\sqrt2$ is the correct *second-moment* width
across flow, but we had compared it with $\ell$, the *decay length* along flow. Held to either convention, the ratio is 2.
This was confirmed four ways: the symbolic expansion, the FFT solve (measured ratio 2.0000, along-flow decay length
$1.006\,\ell$), the primary text of Gudmundsson (2008) Eqs. (1), (4) and (41), and an independent symbolic re-derivation
of his full system. The coefficients 4 and 1 also appear in Bueler and Brown (2009) Eqs. (15)-(17) and Williams et al.
(2014) Eq. (10).

The mechanism changed too. Both eigenvalues depend only on $|k|$, so the operator is rotationally equivariant; nothing
is "stiffer along flow". The anisotropy comes from the forcing $u_0\,\delta\beta$, which points along flow and so selects
the longitudinal mode with weight $\cos\varphi$ and the shear mode with weight $\sin\varphi$ ($\varphi$ the angle of $k$).
A consequence: the true kernel is a two-pole object, not a stretched isotropic one, so an elliptical model recovers the
axis ratio roughly but not the tails.

None of the papers we surveyed states the ratio. Gudmundsson (2008) has every ingredient, including the anisotropic
numerator $\gamma + \bar h\eta(k^2 + 4l^2)$ on his p. 93. Our symbolic re-derivation reproduced most of his derivation
exactly; at his Eqs. (20), (42), (B4) and (B5) our results differed from the printed expressions (a sign, a parenthesis
and two denominators). We may have misread his notation or missed an assumption, and we have not tried to settle it; our
own derivation and the experiments below are what the ratio of 2 rests on.

## How the prediction compared with measured PSFs on Pine Island

The width model was tested on 2026-07-06, before the review, against two references: a dense width field built from
the moment estimates of the Gaussian-PSF era (chapter 1; 4792 nodes with valid moments), and six impulse responses, the
only widths taken directly from Hessian columns.

**Width.** Four predictors, each scaled by a fitted constant, were compared by relative $L^2$ error over the field:

| predictor | fitted constant | rel. $L^2$ |
|---|---|---|
| $c\sqrt{H}$ | 6.02 | 0.18 |
| $c\,\ell$ | 0.627 | 0.21 |
| $c\,H$ | 3.85 | 0.24 |
| $c\sqrt{\ell^2 + h^2}$ ($h$ = mesh spacing) | 0.545 | 0.28 |

![The measured width field (left) and three a-priori predictors on the PIG basal mesh; circles mark the six impulse locations.](figures/ch02_width_maps.png)

Correlation was useless for ranking: $\sqrt H$, $H$ and $\ell$ are about 0.9 correlated with each other, so all sat near
0.83 against the reference despite visibly different maps. Relative $L^2$ and the residual maps told them apart. The
reference scaled as $H^{0.52}$, which independently supports $\ell \propto \sqrt H$, and linear $H$ was rejected for its
too-steep exponent. $c\sqrt H$ had the lowest error; $c\,\ell$ had the flattest residual (its $\eta/\beta$ removed
$\sqrt H$'s over-prediction in the central trunk) and is the only form that extends to anisotropy. That the spatial
variation of $\eta/\beta$ did not lower the error was recorded as a negative result. The mesh floor was worst: the true
PSF in the coarse interior is narrower than the node spacing.

![Residuals of three predictors: linear $H$ leaves a strong over-prediction in the centre, $\sqrt H$ less, and $\ell$ the flattest.](figures/ch02_width_residuals.png)

The absolute constant depended on the reference: $0.627\,\ell$ against the moment field, but about $1.3\,\ell$ against
the six impulse second moments (widths 11.7-19.3 km). The theory above pins it at $\sqrt2\,\ell = 1.41\,\ell$, within
8% of the impulse value, which was never fitted to the theory. The factor-of-two disagreement with the moment field was
not resolved. One candidate the review identified: the coupling length wants a tangent (linearized) viscosity, while we
fed the solver's secant viscosity; for Glen's law with $n = 3$ these differ by a factor $n$, i.e. up to
$\sqrt3 \approx 1.73$ in $\ell$. This was not tested.

**Anisotropy.** The covariance was modelled as
$\Sigma = R(\theta)\,\mathrm{diag}(\bar\sigma^2 r,\ \bar\sigma^2/r)\,R(\theta)^\top$, with $\theta$ the observed flow
direction, $\bar\sigma = c\,\ell$, and the ratio $r = \sigma_\parallel/\sigma_\perp$ blended to 1 where the ice is too
slow to give a direction. Against the measured tensor field, the PSF's major axis lay within a median 7° of the flow
direction at flowing nodes (96% within 30°), and the measured ratio had median 1.67, flat in speed. We adopted
$r = 1.67$.

![Left and centre: the measured PSF axis follows the flow direction. Right: the measured axis ratio is about 1.67 at every speed; the dotted line is the $\sqrt2$ we then believed to be the theoretical value, since corrected to 2.](figures/ch02_aniso_validation.png)

![Measured (grey) and predicted (red) covariance ellipses over the flowing part of PIG, and a zoom on the fast trunk where they follow the streamlines.](figures/ch02_aniso_ellipses.png)

The correction from $\sqrt2$ to 2 reversed the reading of 1.67. It had been described as modestly above a membrane
floor of $\sqrt2$, with the excess attributed to advective elongation. After the review it sits *below* the prediction of
2: the measured responses are less anisotropic than the constant-coefficient operator predicts. Candidate reasons were
variable coefficients, a Gaussian fit to a two-pole kernel (which biases a fitted ratio towards 1), and error in the
reference field. The code used the measured 1.67 throughout, so no shipped result changed.

The same model was ported into the inversion code (ymir) as a per-node computation from the current state, and matched
the prototype to machine precision on identical inputs. Using the basal trace of the viscosity instead of a depth average
scaled $\ell$ by a constant 0.73 (basal viscosity was 0.53 of the depth average), which is absorbed by the calibration.

## Where the local formula failed: rough friction (slice 34)

The formula uses $\beta$ at the node itself. At a smooth MAP point that was fine. At a rough one (regularization weight
$\alpha = 0.01$, log-friction ranging over $[-3.6, 1.1]$) the row fits degraded sharply, and slice 34 (2026-07-23) found
why. The eight worst rows all sat in one low-drag channel, where $\beta$ was small and $\ell \propto \beta^{-1/2}$ grew
to 17-25 km against a domain median of 7.7 km. Impulse responses at those nodes were *not* wide (4-15 km): the a-priori
widths were 3-6 times too large, while control nodes elsewhere matched within 0.84-1.27. The membrane response is
anchored by the high-drag ice around the channel, which a pointwise formula cannot see.

![Impulse responses at the eight worst-fitting channel nodes and two controls: the pointwise a-priori ellipse (dashed red) is far too large in the channel; the one from smoothed friction (green) matches the measured second moments (black).](figures/ch02_rough_beta_impulses.png)

The fix needed no new applies: smooth $\log\beta$ with a 15 km mass-weighted Gaussian before computing $\ell$. The
smoothed widths matched the measured ones at all eight nodes, and the operator QC error at 20 probes fell from 0.667 to
0.303 (0.414 to 0.106 at 100 probes). By slice 40 the recipe the fit received used smoothed friction (15 km), the
impulse-based scale $c = 1.3$ and $r = 1.67$. Chapter 4 picks up the consequences for the row fit.

## Forward pointer

The smoothing was a hand repair of the formula's real weakness: it assumes the coefficients are homogeneous around the
node. On the continent this failed in a new way. With the bounded sliding law used there, $\beta$ becomes small enough
in the ice streams that $\ell$ reached thousands of kilometres, and a cap was needed as a stopgap. In September the
local formula was replaced by a screened-Poisson surrogate: solve $-\nabla\cdot(4H\eta\,\nabla u) + \beta u = f$ on the
basal mesh and take the ellipse from the response's moments, so that each node's width is set by the friction *field*
around it rather than by $\beta(x)$ (chapter 7). In October the surrogate was simplified: its second moment is used as
is, with no calibration constant and no flow stretch (chapter 8).

## What we kept

- The coupling length $\ell = \sqrt{4H\eta/\beta}$ (Hindmarsh 2006) as the physics behind the a-priori PSF width; its
  operator, $-\nabla\cdot(4H\eta\,\nabla\cdot) + \beta$, lives on in the screened-Poisson surrogate.
- Flow-aligned anisotropic ellipses, with the major axis along the observed flow direction.
- Relative $L^2$ error and residual maps, not correlation, to compare width predictors.
- The lesson of slice 34: the width at a node depends on the friction around it, not at it.

## What we dropped, and why

- The $\sqrt2$ anisotropy ratio and the operator it came from: a transcription error; the correct ratio is 2.
- "Advective elongation" as the explanation of the measured 1.67: there was no excess to explain.
- Linear-$H$ and mesh-floored width predictors: wrong exponent, and the mesh sets no physical width.
- The pointwise-$\beta$ formula: 3-6 times too wide in low-drag channels at rough friction (slice 34); first smoothed,
  then replaced by the surrogate (chapter 7).
- The calibration constants $c$ and $r = 1.67$: removed in October together with the flow stretch (chapter 8).

## References

- E. Bueler and J. Brown (2009). Shallow shelf approximation as a "sliding law" in a thermomechanically coupled ice
  sheet model. *J. Geophys. Res.* 114, F03008. doi:10.1029/2008JF001179
- G. H. Gudmundsson (2008). Analytical solutions for the surface response to small amplitude perturbations in boundary
  data in the shallow-ice-stream approximation. *The Cryosphere* 2, 77-93. doi:10.5194/tc-2-77-2008
- G. H. Gudmundsson and M. Raymond (2008). On the limit to resolution and information on basal properties obtainable
  from surface data on ice streams. *The Cryosphere* 2, 167-178. doi:10.5194/tc-2-167-2008
- R. C. A. Hindmarsh (2006). The role of membrane-like stresses in determining the stability and sensitivity of the
  Antarctic ice sheets: back pressure and grounding line motion. *Phil. Trans. R. Soc. A* 364, 1733-1767.
  doi:10.1098/rsta.2006.1797
- B. Kamb and K. A. Echelmeyer (1986). Stress-gradient coupling in glacier flow: I. Longitudinal averaging of the
  influence of ice thickness and surface slope. *J. Glaciol.* 32(111), 267-284. doi:10.3189/S0022143000015604
- D. R. MacAyeal (1989). Large-scale ice flow over a viscous basal sediment: theory and application to Ice Stream B,
  Antarctica. *J. Geophys. Res.* 94(B4), 4071-4087. doi:10.1029/JB094iB04p04071
- A. Robinson, D. Goldberg and W. H. Lipscomb (2022). A comparison of the stability and performance of depth-integrated
  ice-dynamics solvers. *The Cryosphere* 16, 689-709. doi:10.5194/tc-16-689-2022
- C. R. Williams, R. C. A. Hindmarsh and R. J. Arthern (2014). Calculating balance velocities with a membrane stress
  correction. *J. Glaciol.* 60(220), 294-304. doi:10.3189/2014JoG13J092

## Sources

- The a-priori PSF width record (predictor comparison, anisotropy validation, port to the inversion code), 2026-07-06.
- The PIG basal mesh record and its figures, 2026-07-06.
- The length-scale provenance review, its annotated bibliography and the symbolic/FFT re-derivations, 2026-07-15.
- The length-scale method note ("A-priori PSF width for the basal-friction Hessian: candidate length-scale formulas and
  their provenance"), 2026-07-15.
- The slice record, slices 33-34 (rough friction), 2026-07-22/23.
- The surrogate formula sheet (the shipped recipe and the screened-Poisson surrogate), 2026-09-06, for the forward
  pointer only.

<!-- nav -->
[← 1. The problem, and Gaussian PSF moment fits](01-gpsf-moment-fits.md) · [Contents](README.md) · [3. From probing the Pine Island box to the LG split →](03-probing-to-lg-split.md)
<!-- /nav -->
