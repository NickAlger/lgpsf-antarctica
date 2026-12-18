# Ground truth for ellipsoid widths: the open question (2026-09-23)

A record of the discussion, NOT a decision.  Nick is thinking it over; nothing here is
binding.  Context: M1 (PLAN.md) compares three ellipsoid sources and treats the VarPro fit as
the reference.  The quick looks of 2026-09-23 (`make_fig.py`, real_yolo_gnprec) showed the
formula > 1 decade too narrow across slow ice, the surrogate a third of a decade narrow, the
fits widest.  That raised the question below.

## Four ellipsoid types, not three

1. **Physics formula** -- pointwise, ell = sqrt(4 H eta / b) with the flow-aligned anisotropy
   (a-priori dump `Sxx Sxy Syy`).
2. **Surrogate** -- the screened-Poisson operator's second moments, calibrated, floored
   (fit dump `Sp`, as shipped to the fit).
3. **VarPro fit** -- the LG model's Gaussian envelope Sigma_f per row, from N probes
   (fit dump `Sf`).
4. **True width of the actual impulse response** -- of phi_i = M^-1 H_d M^-1 e_i, the row of
   the misfit Hessian as a function.

(4) is what (1)-(3) are all trying to approximate, and it is intractable everywhere (one
Hessian apply per row).  It is also not one thing: phi_i is signed and has tails, so "width"
needs a functional, and the choice is not innocent (next section).

## The width of a signed, tailed response is definition-dependent

Measured on the three PIG impulse responses from the I7 tests (2457-node mesh, 20-probe fit
a laptop scratch directory (`pigfit`), truths a laptop scratch directory (`imp_2457`); sigma pairs in km,
smallest / largest):

| row | fit Sigma_f (Gaussian envelope) | 2nd moment of the fitted kernel | 2nd moment of the truth, 3 sigma window | 2nd moment of the truth, whole domain | energy (phi^2) moment of the truth |
|---|---|---|---|---|---|
| k=0 | 3.1 / 4.9 | 3.1 / 4.3 | 3.6 / 4.9 | 4.2 / 6.3 | 2.5 / 3.3 |
| k=1 | 4.2 / 8.7 | 3.8 / 7.0 | 4.4 / 7.3 | 4.6 / 7.7 | 2.7 / 4.8 |
| k=2 | 6.6 / 7.8 | 5.0 / 9.2 | 6.3 / 9.5 | 5.9 / 13.2 | 5.0 / 7.0 |

Notes.
- The negative lobes on these three rows are tiny (min/max of phi between -0.004 and -0.017);
  signed and positive-part moments agree here.  That is NOT the general case: the polynomial
  probes of the GPSF era (moment matching via H applied to 1, x, y, x^2, xy, y^2) failed on
  most rows because of the negative values, and that failure is what led to the LG-PSF fit.
  Moment matching is not a candidate for (4).
- Even where signs are benign, second moments are tail-dominated: k=2 goes from 9.5 to 13.2 km
  as the integration window widens, with under 3% of the |phi| mass outside the 5-sigma window.
- Three reasonable functionals of the SAME response differ by up to 1.7x, which is the size of
  the effects M1 displays.  So "(3) vs (4)" is not defined until the functional is.
- The fit's own Sigma_f (the Gaussian envelope) and the second moment of the fitted kernel
  also differ (k=2: 7.8 vs 9.2 km), because the polynomial modes reshape the envelope.

## Candidate ground truths that came up

**(a) The app's accurate surrogate** (Nick's proposal: many probes + a value-pass low-rank
correction; maintainer's notes, not public).  Claude's assessment, for Nick to
weigh: it is the right ground truth for VALUES (what the app needs) and a poor one for WIDTHS.
Its sparse part is the VarPro model itself, so at every row it carries (3)'s width bias, and it
has no row on the fallback rows (25-30% at the continent).  A rank-~200 correction repairs the
operator's action on a 200-dimensional subspace -- values, spectrum -- not the local shape of
409k individual rows.  Comparing (1) and (2) against it would compare them against (3) plus a
global patch, on (3)'s support.  Counter-consideration: with MANY probes (hundreds) the fit's
own probing error shrinks, so the surrogate's widths approach whatever the LG model can
represent; the bias that remains is model mismatch, which may be what one wants to measure.

**(b) Exact impulse responses at a sample of nodes** (the I7 driver, one Hessian apply per
node).  A stratified sample of a few hundred nodes (speed regime, sliding / frozen bed,
distance to coast, and the fallback rows on purpose) costs about a handful of pencil builds and
gives (4) on the sample under whatever functional is chosen, with error bars, including on rows
where (3) does not exist.  Comb probing (several far-apart impulses per apply) would cut the
apply count but contaminates the tails, which are the thing under measurement; single impulses
are cleaner.  Cost on the continent: not yet measured; one apply is one Hessian apply at the
MAP.

**(c) Candidate width functionals** for (4), to be applied identically to whatever is compared:
- the same LG VarPro fit applied to the exact response, so (4) is the infinite-probe limit of
  (3) and the (3)-(4) gap isolates probing error from model mismatch;
- a model-free measure insensitive to signs and tails, e.g. the area inside the half-maximum
  contour of the dominant lobe, expressed as an equivalent sigma (or an equivalent ellipse from
  that contour's second moments);
- energy (phi^2) moments -- sign-proof, but systematically narrower than the others (table);
- second moments of the positive part -- fails on rows with large negative lobes, tail-sensitive.
If two functionals agree on the sample, the width story is definition-independent; if they
disagree, that disagreement is itself the finding.

## What would need to happen if (b) were pursued

- Choose the sample after the wave-2b data land (the I3 dump fields on the tag-B mesh are what
  a stratification would use).
- `results/I7_impulse/points.txt` takes the points (mesh frame, not the map frame -- PLAN.md
  "two coordinate frames").
- Compute the chosen functional(s) on the truths and on (1)-(3) at the same nodes; M1 could
  gain a fourth reference or an inset.
- No ymir change needed; the driver stores phi per point already.

## Status

Open.  Nick to decide whether M1 keeps the fit as its reference (the current design), adds a
sampled truth, or reframes.  Related open item: the M1 error statistic (PLAN.md M1, "OPEN").
