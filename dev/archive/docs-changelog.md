# Changelog of the docs/ series (archived 2026-10-22)

The dated update notes, review passes and the cold-read test of `docs/pencil/README.md` and the tag history of `docs/README.md`, as they stood at tag I / tag K.  The documents themselves are in `docs/`.

## docs/pencil/README.md

**2026-10-12: updated to tag I** (the GLR memory redesign, `GLR-MEMORY-REDESIGN.md`: `glr.tex` Algorithm 2 is the fixed
sketch ladder with no warm start and the extension's and one-shot build's memory as implemented; `prior_solves.tex`'s sparse
direct provider is the factor shared per socket).  **2026-10-11: updated to tag H** (THE TABLE, adopted by Nick after the R11 validation run and the 531-impulse gallery;
`CAMPAIGN-PLAN-2026-10-10.md`): `mode_ladder.tex` is rewritten for lgpsf's `LadderScope::Table` (four guesses: the a-priori
ellipsoid at the SURROGATE MEAN and circles h / sigma_max / 3 sigma_max at the node; every admissible guess climbs its own
cold ladder and contributes a fixed-frame entry at every level; the two-column counting rule; the best CV entry ships, ties
to fewer fitted parameters; admissibility = containment counting the centre's displacement + the frame floor 0.3
quadrature spacings at the entry's own centre; no certificate, no warm start, no separate baseline, NO full-window re-score;
tag G's shared ladder kept as a marked section).  The other documents carry the new constants: window 4 sigma, assembly cut
4 fitted sigma, coarsening above 250 points at ratio 0.3, probe rungs in steps of 15 (10, 25, 40, ... to 100), the surrogate
mean handed to the fit, albmap_40 on 24 nodes / 1152 ranks.  glr.tex, prior_solves.tex and hpc_overview.tex are unchanged
(the GLR, the prior solves and the parallel design did not change; their rank tables still quote the albmap_75 campaign).

**2026-10-03: updated to tag G** (Nick's simplifications after the ninth-mesh A/B):
the a-priori covariance is the surrogate's second moment as is,
with a = 2 H eta (the area match in the uniform case), no calibration (ymir's `--apriori-calib` is a
plain c^2 since 2026-10-03; tags C-F = 0.5), no flow stretch (`--apriori-ratio 1`), the isotropic
fallback 2 ell^2 I for flagged rows (`--apriori-fallback isotropic`), window 3.5 sigma (4 since tag H)
(`--pencil-tau-window 3.5`, the same radius as before), the wedge ladder without the angular cap
(`--pencil-wedge-ellmax 10`; mode_ladder.tex has both counting tables), and lgpsf 72d1c3b's one-sided
Jacobi SVD everywhere (Eigen 3.4.0's BDCSVD aborted on the uncapped ladder's rank-deficient folds).
Twelve surrogate solves per build (the selected kernel only).

**2026-09-30: updated to tag F** (ymir `paper-det-E` 750e22d6 + the adjoint-tolerance fix, lgpsf-hessian
cc7930e + the panelled extension border), after a three-agent audit of every document against the tag E
code.  Changes: the adaptive sketch (glr.tex Algorithm 2 and the extension paragraph: the loop, the warm
start across rebuilds, the extension mechanics and its memory, `--pencil-cache 8000` inert; overview
item 7, the parameters and cost tables); the blocked sparse matvec (256-column MatMatMult tiles) and the
balance option (off); the tiled CHOLMOD block solves (max(2048, 8P) columns; prior_solves.tex);
384 ranks on 8 nodes with a per-run-family rank table (glr.tex); the determinism statements (the a-priori
covariances and qcE are partition-dependent, the final sketch width is history-dependent, an extended
sketch equals a one-shot build to rounding); windows and batches are rebuilt every rung, not once per
build; the recipe's floor is a fixed 0.25, not `--apriori-floor`; the log-drag smoothing has its own halo
plan; the migrated-row package carries masses, not the index set; exact symmetry by two-term commutativity;
Algorithm 4's divisor is P; ellipsoid_tree is 0.3.0; "library defaults" are lgpsf-hessian's configuration;
two more failure paths; the LM initial radius; three cross-references.

**2026-09-26: updated to the H1EXP configuration** (ymir `paper-det-C`): R = alpha K (Laplacian), the
CHOLMOD square root Z = Pi^T L Pi with M' = I/alpha (glr, prior_solves; CHOLMOD is now the primary
provider), shift gamma = (a0 + mu)/a0 with a0 = alpha, qcE target 0.25 in both phases (operator_fit,
overview), b' = b under the exp law (apriori_ellipsoids); the isaac2015 values kept as marked variants.
Also fixed: the overview's cost table said 12 surrogate solves per build (eighteen).

Review pass 2026-09-25 (Nick's decisions): notation made collision-free within every document
(spike matrix D_s, spike column b, masses m_j, parameter beta with b = B(beta), sketch width k_s,
kept rank r, shift gamma, seeds varsigma, harmonic index h, protected positions named, MPI rank
index p in glr.tex); LM and Chebyshev details cut to citations plus parameters; regularization
solvers split into prior_solves.tex; the surrogate Hessian's symmetry explained; lineage and
library citations added; overview has a notation section. continental_model.tex (outside this
folder) still uses m for the parameter and beta for the friction coefficient.

Cold-read test 2026-09-25: an agent with no project context read the seven documents (plus
continental_model.tex) and reported back. Its end-to-end account and its answers to twenty
probing questions were correct on every point (operator and role, Hessian-application count,
whitening, spike, batch vs window, mode ladder and fallback, probes and ladder, qcE, weighted
symmetrization, F and the subspace iteration, GLR operations used, surrogate and its symmetry,
recipe vs surrogate, solvers, gamma and beta, determinism, parameter values). Its list of
confusions led to these fixes, each checked against the code: assembly symbol A -> B_0 in the
overview; "projection onto the positive cone" -> matrix absolute value; apply cost O(n k_s), not
O(n r) (U is implicit); steps 4-5 repeat on the ladder, windows are built once; logdet constant
c = gamma; M = diag(m) leftovers; spike deployed as m_rho s; b-tilde split into the smoothed drag
and the screening coefficient (check-b); the Gauss-Newton blocks in the Hessian application
defined (r, A = d_u r, J_uu); "Sec. 2(i)/(ii)" references replaced by the two instances by name;
eighteen surrogate solves per build, not twelve (both kernels run; only the selected one feeds the
covariance); the cap precedes the drag rescaling; stretch-all applies only to the surrogate
covariance, the recipe keeps the blend; failed rows are effectively removed from B with their
columns; harmonic index h, not m; circle "rungs" -> radii; N^ev unified with the redistribution
weight; theta held fixed across CV folds stated; spectrum determinism softened (blocked hypre
solves and allreduced Gram matrices are partition-dependent; B stays bitwise for identical
responses); build-vs-apply solve accuracy stated; outer CG type and the no-convergence-check
behaviour of stiff_face_ stated; delta -> Delta for box diagonals, ranks P/p in operator_fit;
coordinate frame (polar-stereographic km) and the viscosity nodal projection defined; H1EXP's
R = alpha K (one factor of K) explained; prior_solves details (last tile, level numbering,
n0 <= 2000 abort, Lanczos rhs hash seed 0xB0BD5, GAMG sub-options, epsilon_ch meaning).

## docs/README.md (configuration and tag history)

Configuration: since 2026-09-26 every document describes the H1EXP configuration of the paper
(Laplacian / H1 regularization with delta = 2e-7 (1e-8 before 2026-10-16), exp friction law, heat flux in the right units,
-9999 fill, CHOLMOD regularization solves), with the earlier isaac2015 configuration (bilaplacian,
arctan law, iterative regularization solves) in paragraphs marked *isaac2015* wherever it differs.
Since 2026-10-12 the documents are at **tag paper-det-I** (tag H + the GLR memory redesign: the fixed sketch ladder
4000 -> 8000 -> 16000 -> 32000 -> 48000 at every build, the prior's CHOLMOD factor shared per socket, a failed build a
hard error; `GLR-MEMORY-REDESIGN.md`, `pencil/glr.tex`, `pencil/prior_solves.tex`).  Before that, since 2026-10-11, **tag paper-det-H** (the table as the row fit, window 4 sigma, cut 4 sigma,
coarsening 250 / 0.3, probe steps of 15, albmap_40; `pencil/README.md`).  Before that, since 2026-10-03, **tag paper-det-G**: tag F plus the simplified a-priori
ellipsoids (the screened-Poisson surrogate with a = 2 H eta, its second moment used as is, no
calibration, no flow stretch, isotropic fallback, window 3.5 sigma), the LG mode ladder without its
angular cap, and lgpsf's one-sided Jacobi SVD (pencil/apriori_ellipsoids.tex Secs. 3-6,
mode_ladder.tex Sec. 2, operator_fit.tex Sec. 3; tags C-F are noted where they differ).  Tag F
(2026-09-30; ymir 750e22d6 + the adjoint-tolerance fix;
lgpsf-hessian cc7930e + the panelled extension border): the adaptive GLR sketch, the blocked sparse
matvec, the tiled CHOLMOD block solves, 8 nodes / 384 ranks, and the solver tolerances as the code
enforces them (model/continental_model.tex, Sec. 9: the adjoint solve's warm start loosened its
tolerance before tag F).  Every document was checked against the code by three independent agents on
2026-09-30; the discrepancies they found are all resolved in this version.
Notation: the H1 weight is gamma in model/ and alpha in pencil/, where gamma is the GLR shift
(pencil/overview.tex, Notation).  The PDFs are built by hand: `pdflatex <file>.tex` in each folder.
