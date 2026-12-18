# The bad row at 100 probes and its guard (2026-10-28)

Status (2026-10-28, evening): IMPLEMENTED AND TAGGED -- `paper-det-M` (ymir h1exp 5f5c01ab, lgpsf ab835f5, lgpsf-hessian 20fa369,
ellipsoid_tree b96414c); c = 1e4 calibrated (below); laptop gates passed; the TACC block and the reruns are in the handoff (START
HERE 2026-10-28, evening) and the campaign plan (D19).  To be documented for
readers: `docs/` (the assembly rule, once the guard is in) and `docs/history` (chapter 10 or 11: the finding and the fix).

## The finding

With probe seed 20260805 at the gamma 1e-2 MAP, the 100-probe fit is worse than the 55-probe fit: held-out qcE 0.42
against 0.17 (R4c, FR a / b); the other seed (FR c) gives 0.126.  The same build gives LGPSF100 an isolated smallest
eigenvalue 0.0027 and kappa_0 2303 in T4.  Production builds are not affected (at most 45 probes; qcE = qcM to 0.3%).

ONE ROW does it (R4c's per-row qc sidecars): row 274477 holds 91.3% of the k = 100 error energy; without it qcE = 0.1246
(the other seed's value).  Row quantiles at k = 100 without it are better than at k = 55 everywhere (median 0.101 vs
0.138, 99.9% 1.10 vs 1.19).  The row lies in a dead zone at (-1228, -892) km: its true response rms is 2.9e-10 against
4.3e-6 for a typical row; the deployed operator puts ~1 there (rms 1.05), 4x the strongest true response on the continent.

## The mechanism (fit dump, rank 265)

1. The k = 100 fit makes a cancelling pair at the row's own node: spike / m = -0.2225, kernel(x_i) = +0.2225, sum
   -3.5e-12 (truth ~1e-10).  The fitted MODEL is right at every window node, so cross-validation, which scores the model,
   passes it.
2. The kernel's centre is 4.6 km from the node; in the kernel's coordinates the node is at |u| = 4.16, beyond the
   assembly cut tau = 4.
3. lgpsf's `assemble_sparse` trims the kernel at tau at the row's OWN column too (`deployed_smooth`), so only the spike
   half of the pair ships: a diagonal of ~ -0.22 where the truth is ~1e-10 -- a negative diagonal.

lgpsf means to prevent exactly this ("the smooth part and the spike ship TOGETHER ... at the row's own column they are one
entry, and a fit can make them a cancelling pair of any size"), but the guarantee covers the own column's membership in
the support, not the tau trim of its value.  Fit and deployment disagree at one entry per row whose node lies beyond tau
(8 of 1016 rows on rank 265, at k = 55 and k = 100).  Usually harmless (the dropped value is a Gaussian tail, 1e-13..1e-10
in absolute terms; the same row's dropped value at k = 55 is 1.9e-10); harmful only when the fit has made a large pair.

## The decision (Nick, 2026-10-28)

Constraint: the completed runs cannot be redone, so the change must not alter them, and they have no fit dumps.

- A (rejected for this paper): never trim the own column -- the cleaner rule, but it changes every row whose node lies
  beyond tau (~0.8% of rows) by tiny amounts, so no completed run would be bit-identical.  Kept as a future-paper note in
  the working record.
- **B (adopted): repair only when it matters.**  At assembly, if the kernel value the tau trim drops at a row's own
  column exceeds c x (the median |diagonal| over all rows), ship the untrimmed value (the pair ships whole); otherwise
  nothing changes, bit for bit.  An ABSOLUTE scale: relative to the row's own diagonal the k = 55 case is already 146x,
  harmless.  c is calibrated on the R4c / FR fit dumps (k = 10 / 25 / 55 / 100 at the MAP, 1.19 M rows each): B should fire
  on no row at 10-55 probes and on the 274477-type rows at 100.

Evidence that B would not have fired in the completed runs: the scan above (production builds use 25-45 probes), and the
failure's fingerprint (qcE and qcM split, 0.42 vs 0.36) absent from every production build.  Supporting, not proof.

## Next

1. Sync the R4c and FR dumps; scan every row at every k: |u_node|, the dropped own-column value, the median |diagonal|.
2. Choose c; implement B in lgpsf (with a count of repaired rows in the build log), plumb it through lgpsf-hessian and
   ymir, test (laptop gates bit-identical; a replay of rank 265's row repaired).
3. Rerun the k = 100 runs on the new tag (~450-500 SU; full_lg100 tight 3652229 is on hold for this).
4. Document: docs/ (the assembly rule) and docs/history (the finding).

## Calibration (2026-10-28)

All 20 dumps (R4c x 2, FR a / b / c at 10 / 25 / 55 / 100 probes, the gamma 1e-2 MAP; 1.19 M rows each): rows with the own
node beyond tau 0.13-0.17%; the largest dropped value / median |own-column entry| (1.60-1.63e-6) is <= 441 everywhere except
row 274477 at 100 probes with seed 20260805 (2.8e6, the only cancelling pair).  The 441 row (FR c, 25 probes) is harmless (row
error 0.48, 0.00% of the error energy).  c = 1e4: 23x above the largest harmless value, 280x below the failure; it fires on
that one row only.  Scale: the exact global lower median (lgpsf global_lower_median), the same over all rows or the modelled
rows (51 unmodelled rows have zero entries).
