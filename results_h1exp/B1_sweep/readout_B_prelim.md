# read-out

## Tag K (`paper-det-K`), 2026-10-21 -- the campaign of record (newest first)

### The tag K L-curve (2026-10-26): all seven gammas converged; read-out A

gamma 3.16e-3 (job 3638609, after the launch failure of 3635009): CONVERGED, 37 Newton its, 413 CG, 4 builds, 8.9 h, switch at
23, every rebuild decision consistent, no INDEFINITE_PC; node-0 peak 106 GB.

`make CONFIG=h1exp lcurve_h1exp` (build/h1exp/fig_reg_sweep/lcurve_h1exp.pdf; J_r = the regularization term without gamma):

| gamma | Newton | CG | rel_g | J_d (km^2) | J_r | gamma J_r (in the cost) |
|---|---|---|---|---|---|---|
| 1 | 20 | 74 | 1.4e-06 | 4718.390 | 2.3305e15 | 2311.369 |
| 0.316 | 21 | 84 | 7.6e-06 | 3231.576 | 5.0045e15 | 1568.438 |
| 0.1 | 19 | 98 | 2.1e-07 | 2350.527 | 1.0006e16 | 992.424 |
| 0.0316 | 23 | 146 | 8.2e-07 | 1848.754 | 1.9048e16 | 596.966 |
| 0.01 | 35 | 275 | 7.2e-06 | 1571.452 | 3.4726e16 | 344.402 |
| 0.00316 | 37 | 413 | 2.1e-06 | 1423.594 | 6.1283e16 | 192.063 |
| 0.001 | 89 | 1387 | 6.9e-08 | 1340.470 | 1.0885e17 | 107.953 |

Continuous: a natural cubic spline in log10 gamma through the seven points (Hansen & O'Leary 1993); its maximum curvature is at
gamma 0.0075; leave-one-out over the interior points 0.0075, 0.0316, 0.0084, 0.011, 0.010.  Slope d log J_d / d log J_r between
neighbours -0.495, -0.459, -0.373, -0.271, -0.174, -0.105.

Discrete, on the log10-log10 curve at the interior sweep points:

| gamma | turning angle (deg) | turning per unit arc length (deg) | Menger curvature (1/R through the point and its neighbours) |
|---|---|---|---|
| 0.316 | 1.7 | 4.8 | 0.083 |
| 0.1 | 4.2 | 13.4 | 0.234 |
| 0.0316 | 5.3 | 18.7 | 0.326 |
| **0.01** | **5.3** | **20.3** | **0.353** |
| 0.00316 | 3.9 | 15.5 | 0.271 |

Both discrete measures peak at gamma 0.01 (0.0316 within ~8%); the spline's 0.0075 lies between 0.01 and 0.00316.  A bend, not
a sharp corner, as in the tag G and tag I/J sweeps.  The renders of the seven MAP betas (`make CONFIG=h1exp beta_maps_h1exp`:
continent, Amundsen, Siple, Lambert, each with the step from one gamma to the next) are in build/h1exp/fig_reg_sweep/.
**Adopted: gamma = 1e-2 (Nick, 2026-10-26, read-out A / D4)**; its sweep run B1_sweep/g1e-2 is the MAP of record.

### gamma 1e0, 3.16e-1, 1e-1, 3.16e-2 (jobs 3635005-3635008, 24 nodes): all CONVERGED

`common/readout_newton.py` (GN->full not parsed: the switches were at 10, 13, 12, 14; the anomalies, 8 DIVERGED_INDEFINITE_MAT
= the full Hessian's negative curvature at iterations 10-16, are omitted):

| run | gamma | mesh | N x ranks | tag | status | Newton | CG | Krylov | builds | GN->full | final misfit | reg | rel g | wall h | breakdowns | backtracks | state cap (accepted) | peak GB/node |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| B1_sweep/g1e0 | 1 | albmap_40_noshelves | 24x1152 | paper-det-K | converged | 20 | 74 | 56490 | 4 |  | 4.718390e+03 | 2.3114e+03 | 1.4e-06 | 1.7 | 4 | 7 | 3 of 38 (0) | 56 head / 96 PETSc mean |
| B1_sweep/g3.16e-1 | 0.316 | albmap_40_noshelves | 24x1152 | paper-det-K | converged | 21 | 84 | 67371 | 4 |  | 3.231576e+03 | 1.5684e+03 | 7.6e-06 | 1.9 | 2 | 5 | 1 of 31 (0) | 56 head / 95 PETSc mean |
| B1_sweep/g1e-1 | 0.1 | albmap_40_noshelves | 24x1152 | paper-det-K | converged | 19 | 98 | 76019 | 5 |  | 2.350527e+03 | 9.9242e+02 | 2.1e-07 | 2.4 | 0 | 6 | 0 of 35 (0) | 60 head / 101 PETSc mean |
| B1_sweep/g3.16e-2 | 0.0316 | albmap_40_noshelves | 24x1152 | paper-det-K | converged | 23 | 146 | 103314 | 4 |  | 1.848754e+03 | 5.9697e+02 | 8.2e-07 | 3.4 | 2 | 8 | 1 of 47 (0) | 76 head / 118 PETSc mean |

| run | build it | stage | rungs (k: qcE) | final k | hd | qcE | fit / fallback rows | fallback % | nnz | win/row | fit s max/mean | probes s | flagged | sigbar km | GLR ell / kept / status / steps | flips | t_F / t_dense s |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| B1_sweep/g1e0 | 0 | 2 | 10:0.323 25:0.223 | 25 | 30 | 0.2231 | 1091062 / 99341 | 8.3 | 375948477 | 864 | 43 / 43 | 80 | 68809 | 2.41 | 4000 / 268 / TOLERANCE / 1 | 0 | 44 / 10 |
| B1_sweep/g1e0 | 2 | 2 | 10:0.404 25:0.207 | 25 | 30 | 0.2068 | 1090092 / 100311 | 8.4 | 361043785 | 877 | 54 / 54 | 110 | 68356 | 2.36 | 4000 / 614 / TOLERANCE / 1 | 0 | 32 / 10 |
| B1_sweep/g1e0 | 5 | 2 | 10:0.369 25:0.178 | 25 | 30 | 0.1777 | 1069664 / 120736 | 10.1 | 389812696 | 1258 | 195 / 195 | 146 | 69519 | 2.05 | 4000 / 794 / TOLERANCE / 1 | 0 | 136 / 10 |
| B1_sweep/g1e0 | 17 | 3 | 10:0.356 25:0.213 | 25 | 30 | 0.2127 | 1040807 / 149572 | 12.6 | 410373735 | 1348 | 185 / 185 | 151 | 72973 | 1.88 | 4000 / 900 / TOLERANCE / 1 | 0 | 160 / 10 |
| B1_sweep/g3.16e-1 | 0 | 2 | 10:0.323 25:0.223 | 25 | 30 | 0.2231 | 1091060 / 99343 | 8.3 | 375948313 | 864 | 43 / 43 | 80 | 68809 | 2.41 | 4000 / 756 / TOLERANCE / 1 | 0 | 45 / 11 |
| B1_sweep/g3.16e-1 | 3 | 2 | 10:0.403 25:0.259 40:0.162 | 40 | 45 | 0.1623 | 1001185 / 189218 | 15.9 | 371024051 | 1322 | 114 / 114 | 232 | 68590 | 2.41 | 4000 / 1232 / TOLERANCE / 1 | 0 | 46 / 10 |
| B1_sweep/g3.16e-1 | 8 | 2 | 10:0.371 25:0.203 | 25 | 30 | 0.2035 | 1076887 / 113514 | 9.5 | 411059041 | 1374 | 194 / 194 | 154 | 69781 | 2.12 | 4000 / 1953 / TOLERANCE / 1 | 0 | 133 / 12 |
| B1_sweep/g3.16e-1 | 14 | 3 | 10:0.393 25:0.219 | 25 | 30 | 0.2193 | 1040648 / 149741 | 12.6 | 404383733 | 1361 | 182 / 182 | 155 | 75470 | 1.74 | 4000 / 1976 / TOLERANCE / 1 | 0 | 172 / 12 |
| B1_sweep/g1e-1 | 0 | 2 | 10:0.323 25:0.223 | 25 | 30 | 0.2231 | 1091062 / 99341 | 8.3 | 375949133 | 864 | 44 / 44 | 80 | 68809 | 2.41 | 4000 / 2093 / TOLERANCE / 1 | 0 | 45 / 11 |
| B1_sweep/g1e-1 | 2 | 2 | 10:0.438 25:0.242 | 25 | 30 | 0.2421 | 1091395 / 99006 | 8.3 | 369784305 | 887 | 52 / 52 | 166 | 68825 | 2.41 | 4000 / 2594 / TOLERANCE / 1 | 0 | 31 / 10 |
| B1_sweep/g1e-1 | 5 | 2 | 10:0.427 25:0.240 | 25 | 30 | 0.2398 | 1081709 / 108694 | 9.1 | 427411687 | 1483 | 181 / 181 | 160 | 70768 | 2.21 | 8000 / 4158 / TOLERANCE / 2 | 0 | 226 / 32 |
| B1_sweep/g1e-1 | 10 | 2 | 10:0.415 25:0.236 | 25 | 30 | 0.2365 | 1045241 / 145154 | 12.2 | 363378229 | 1446 | 198 / 198 | 159 | 74122 | 1.76 | 8000 / 4179 / TOLERANCE / 2 | 0 | 281 / 26 |
| B1_sweep/g1e-1 | 15 | 3 | 10:0.406 25:10.585 40:0.161 | 40 | 45 | 0.1614 | 974078 / 216317 | 18.2 | 359151615 | 2144 | 355 / 354 | 225 | 73297 | 1.66 | 8000 / 4172 / TOLERANCE / 2 | 0 | 274 / 26 |
| B1_sweep/g3.16e-2 | 0 | 2 | 10:0.323 25:0.223 | 25 | 30 | 0.2231 | 1091058 / 99345 | 8.3 | 375948793 | 864 | 43 / 43 | 79 | 68809 | 2.41 | 8000 / 5578 / TOLERANCE / 2 | 0 | 89 / 27 |
| B1_sweep/g3.16e-2 | 3 | 2 | 10:0.398 25:0.254 40:0.154 | 40 | 45 | 0.1542 | 1001592 / 188811 | 15.9 | 443876445 | 2054 | 300 / 300 | 270 | 69183 | 2.41 | 16000 / 6947 / TOLERANCE / 3 | 0 | 342 / 98 |
| B1_sweep/g3.16e-2 | 9 | 2 | 10:0.459 25:0.269 40:0.212 | 40 | 45 | 0.2125 | 994426 / 195976 | 16.5 | 393221706 | 2288 | 344 / 343 | 230 | 76649 | 1.93 | 16000 / 8677 / TOLERANCE / 3 | 0 | 553 / 89 |
| B1_sweep/g3.16e-2 | 19 | 3 | 10:0.401 25:0.259 40:0.181 | 40 | 45 | 0.1811 | 970483 / 219902 | 18.5 | 363744519 | 2191 | 348 / 347 | 236 | 79480 | 1.60 | 16000 / 8300 / TOLERANCE / 3 | 0 | 662 / 88 |

| gamma | tag K: Newton / CG / builds | wall (optimization) | build wall (C_b sum) | final cost | tag I (2026-10-14): Newton / CG / wall / cost |
|---|---|---|---|---|---|
| 1e0 | 20 / 74 / 4 | 5,957 s = 1.7 h | 1,453 s = 24% | 7029.759 | 24 / 113 / 2.0 h / 7023.709 |
| 3.16e-1 | 21 / 84 / 4 | 6,757 s = 1.9 h | 1,670 s = 25% | 4800.014 | 22 / 116 / 2.4 h / 4797.645 |
| 1e-1 | 19 / 98 / 5 | 8,641 s = 2.4 h | 2,703 s = 31% | 3342.950 | 18 / 112 / 2.8 h / 3342.048 |
| 3.16e-2 | 23 / 146 / 4 | 12,127 s = 3.4 h | 3,979 s = 33% | 2445.720 | 23 / 127 / 3.8 h / 2445.374 |

Every rebuild decision consistent (check_rebuild.py); no INDEFINITE_PC; no GN fallback; no reference solve with r0 0.00;
two failed state-solve trials (1e-1), rejected.  The costs differ from tag I's by 1e-4 to 9e-4 relative: tag K is a new
problem (delta 2e-7), so they are not expected to agree.  Node-0 peak 57-78 GB.

### gamma 3.16e-3: the first attempt (job 3635009) failed at launch; resubmitted as job 3638609

On one node (c492-044) 35 of 48 ranks could not load the binary's shared libraries from /work2 ("cannot read file data:
Input/output error", libymir 34x, libp4est 1x); the launcher exited 255 two minutes in, before any computation.  The env
check, the binary's sha256 and the gate status had passed.  The same class of /work2 failure as 2026-10-04.  The attempt is
kept as `B1_sweep/g3.16e-3_launchfail_3635009/` (TACC and laptop).

### gamma 1e-3 (job 3627420, 24 nodes): CONVERGED; the run tag J lost

`common/readout_newton.py B1_sweep/g1e-3` (GN->full not parsed: the switch was at 30; the anomalies list, 37
DIVERGED_INDEFINITE_MAT = the full Hessian's negative curvature at iterations 30-79, is omitted):

| run | gamma | mesh | N x ranks | tag | status | Newton | CG | Krylov | builds | GN->full | final misfit | reg | rel g | wall h | breakdowns | backtracks | state cap (accepted) | peak GB/node |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| B1_sweep/g1e-3 | 0.001 | albmap_40_noshelves | 24x1152 | paper-det-K | converged | 89 | 1387 | 910228 | 7 |  | 1.340470e+03 | 1.0795e+02 | 6.9e-08 | 26.3 | 37 | 50 | 29 of 230 (0) | 110 head / 155 PETSc mean |

| run | build it | stage | rungs (k: qcE) | final k | hd | qcE | fit / fallback rows | fallback % | nnz | win/row | fit s max/mean | probes s | flagged | sigbar km | GLR ell / kept / status / steps | flips | t_F / t_dense s |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| B1_sweep/g1e-3 | 0 | 2 | 10:0.323 25:0.223 | 25 | 30 | 0.2231 | 1091059 / 99344 | 8.3 | 375948071 | 864 | 44 / 44 | 76 | 68809 | 2.41 | 48000 / 48000 / RANK-CAPPED / 5 | 0 | 534 / 795 |
| B1_sweep/g1e-3 | 7 | 2 | 10:0.496 25:0.303 40:0.256 55:0.188 | 55 | 60 | 0.1883 | 990696 / 199707 | 16.8 | 415255181 | 2944 | 575 / 575 | 307 | 70877 | 2.45 | 48000 / 47814 / RANK-CAPPED / 5 | 0 | 809 / 746 |
| B1_sweep/g1e-3 | 22 | 2 | 10:0.508 25:0.344 40:0.277 55:0.240 | 55 | 60 | 0.2400 | 971204 / 219198 | 18.4 | 406397334 | 3052 | 600 / 600 | 332 | 89504 | 1.77 | 48000 / 46965 / RANK-CAPPED / 5 | 0 | 2246 / 747 |
| B1_sweep/g1e-3 | 71 | 3 | 10:0.545 25:0.379 40:0.313 55:0.283 70:0.243 | 70 | 75 | 0.2431 | 946168 / 244147 | 20.5 | 292753567 | 3464 | 829 / 828 | 410 | 145299 | 1.10 | 48000 / 43939 / RANK-CAPPED / 5 | 0 | 1564 / 737 |
| B1_sweep/g1e-3 | 75 | 3 | 10:0.539 25:0.384 40:0.332 55:0.288 70:0.263 85:0.226 | 85 | 90 | 0.2258 | 949511 / 240804 | 20.2 | 320533973 | 4152 | 1280 / 1279 | 761 | 145291 | 1.10 | 48000 / 43861 / RANK-CAPPED / 5 | 0 | 2063 / 769 |
| B1_sweep/g1e-3 | 79 | 3 | 10:0.521 25:0.366 40:0.323 55:0.285 70:0.246 | 70 | 75 | 0.2461 | 945386 / 244929 | 20.6 | 462740553 | 3460 | 911 / 910 | 414 | 145280 | 1.10 | 48000 / 43921 / RANK-CAPPED / 5 | 0 | 4931 / 742 |
| B1_sweep/g1e-3 | 87 | 3 | 10:0.525 25:0.391 40:0.333 55:0.279 70:0.256 85:0.236 | 85 | 90 | 0.2360 | 948855 / 241460 | 20.3 | 292808701 | 4152 | 1203 / 1202 | 498 | 145311 | 1.10 | 48000 / 43908 / RANK-CAPPED / 5 | 0 | 2210 / 740 |

| | tag K (job 3627420) | tag J (job 3594560) |
|---|---|---|
| status | CONVERGED after 89 Newton, exit 0, rel_g 6.9e-8 | stopped at Newton 80 (44.4 h) on the hard error: shipped fit qcE 1.84 >= cutoff 1; rel_g 3.6e-3 |
| INDEFINITE_PC | none | 21 solves ended on it (from iteration 31; rebuilt every iteration from 67) |
| builds | 7, all at the 48,000 ceiling; every decision consistent (check_rebuild.py: 47 counted solves, 6 in-solve stops) | 28 |
| build wall (C_b sum) | 29,142 s = 31% | -- |
| wall (optimization) | 94,701 s = 26.3 h | > 44.4 h, unconverged |
| CG its | 1,387 | -- |
| node-0 peak | 112.9 GB | 113 GB |
| final cost | 1.448424e+03 (misfit 1340.47, reg 107.95) | -- |

The trajectory: GN to iteration 29; switch at 30 (rel_g 0.072); over 30-70 negative curvature in 37 solves and short
line-search steps (230 trials in the run: 89 at alpha 1, 50 at 0.5, 30 at 0.25, 25 at 1/8, 36 below), rel_g 0.072 ->
2.5e-3; then 19 iterations to 6.9e-8.  No GN fallback (no solve met negative curvature at its first iteration).  Two
full-stage reference solves ended on negative curvature (builds 71 and 79, r0 0.00: rebuilt early, by design).  Failed
state solves ([STATE-FAIL]) at trials of iterations 22, 51, 59, 63, 64, 66, each rejected.  The fit climbed to 55 probes
in the GN stage and 70-85 in the full stage.

### gamma 1e-2 (job 3623136, 24 nodes): PASSES every guardrail fixed before the run

`common/readout_newton.py B1_sweep/g1e-2` (its GN->full column does not parse tag K's `[STAGE]` line: the switch was at 21):

| run | gamma | mesh | N x ranks | tag | status | Newton | CG | Krylov | builds | GN->full | final misfit | reg | rel g | wall h | breakdowns | backtracks | state cap (accepted) | peak GB/node |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| B1_sweep/g1e-2 | 0.01 | albmap_40_noshelves | 24x1152 | paper-det-K | converged | 35 | 275 | 182949 | 4 |  | 1.571452e+03 | 3.4440e+02 | 7.2e-06 | 5.7 | 4 | 17 | 4 of 77 (0) | 96 head / 142 PETSc mean |

| run | build it | stage | rungs (k: qcE) | final k | hd | qcE | fit / fallback rows | fallback % | nnz | win/row | fit s max/mean | probes s | flagged | sigbar km | GLR ell / kept / status / steps | flips | t_F / t_dense s |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| B1_sweep/g1e-2 | 0 | 2 | 10:0.323 25:0.223 | 25 | 30 | 0.2231 | 1091064 / 99339 | 8.3 | 375949111 | 864 | 44 / 44 | 130 | 68809 | 2.41 | 32000 / 15381 / TOLERANCE / 4 | 0 | 362 / 347 |
| B1_sweep/g1e-2 | 5 | 2 | 10:0.406 25:0.214 | 25 | 30 | 0.2136 | 1091703 / 98700 | 8.3 | 476901791 | 1420 | 189 / 189 | 211 | 69547 | 2.43 | 32000 / 17476 / TOLERANCE / 4 | 0 | 979 / 350 |
| B1_sweep/g1e-2 | 16 | 2 | 10:0.480 25:0.290 40:0.224 | 40 | 45 | 0.2237 | 991749 / 198654 | 16.7 | 403017805 | 2325 | 369 / 368 | 227 | 79425 | 1.79 | 32000 / 16583 / TOLERANCE / 4 | 0 | 1360 / 332 |
| B1_sweep/g1e-2 | 29 | 3 | 10:0.473 25:0.275 40:0.202 | 40 | 45 | 0.2016 | 965110 / 225242 | 18.9 | 336566282 | 2194 | 350 / 349 | 237 | 88234 | 1.44 | 32000 / 15721 / TOLERANCE / 4 | 0 | 1210 / 331 |

Anomalies:
- B1_sweep/g1e-2: CG DIVERGED_INDEFINITE_MAT at Newton iteration 23 after 30 its
- B1_sweep/g1e-2: CG DIVERGED_INDEFINITE_MAT at Newton iteration 25 after 4 its
- B1_sweep/g1e-2: CG DIVERGED_INDEFINITE_MAT at Newton iteration 29 after 17 its
- B1_sweep/g1e-2: CG DIVERGED_INDEFINITE_MAT at Newton iteration 31 after 12 its
(The four DIVERGED_INDEFINITE_MAT are the Hessian's negative curvature in the full stage; the step is the last
positive-curvature iterate; none at the first CG iteration, so no GN fallback.)

| guardrail | tag K | limit / tag J (job 3594559) |
|---|---|---|
| status, exit code | CONVERGED after 35, exit 0 | -- |
| FAILED / INDEFINITE_PC | none | none |
| `[REBUILD]` decisions | all consistent (`check_rebuild.py`: 4 builds, 28 counted solves, 4 in-solve stops) | consistent |
| Newton its | 35 | <= 45 (31) |
| builds | 4, at 0, 5, 16, 29 | <= 8 (8) |
| build wall (C_b sum) | 7,394 s = 36% | clearly < 65% (19,946 s = 65%) |
| total wall (optimization) | 20,675 s = 5.7 h | < 30,816 s (8.6 h) |
| CG its | 275 | (204) |
| node-0 peak | 98.2 GB | (98.8 GB) |

The trade is the rule's: 35% more CG iterations for half the builds, a third of the wall.  The MAP is a new problem
(delta 2e-7), not compared with tag J's.  First seen in production:
- a reference solve on negative curvature: the build at 29 (the first in the full stage) met it after 17 its, so r0 = 0
  (`r0 0.00`); the next three solves counted in full (56 its) and crossed C_b at 34; the run converged at 35 before that
  rebuild was carried out.  r0 = 0 errs on the side of rebuilding (Nick, 2026-10-21: as intended).
- the capped / failed state solve in the line search: `[STATE-FAIL]` at the alpha = 1 trial of iterations 23 and 29
  (and at 0.5 once); rejected (cost inf), the search halved on.  Tag I died on such trials.
- 76 line-search trials over 35 iterations (the first at alpha 1 every time, so 41 backtracks; 10 trials at alpha <= 1/16).

## Tag G (2026-10-04), history


| run | gamma | mesh | N x ranks | tag | status | Newton | CG | Krylov | builds | GN->full | final misfit | reg | rel g | wall h | breakdowns | backtracks | state cap (accepted) | peak GB/node |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| B1_sweep/g1e0 | 1 | albmap_75 (ini) | 8x384 | paper-det-G+DIRTY | converged | 34 | 135 | 103556 | 4 | 14 | 4.752830e+03 | 2.2843e+03 | 1.7e-07 | 2.7 | 14 | 9 | 0 of 48 (0) |  |
| B1_sweep/g3.16e-1 | 0.316 | albmap_75 (ini) | 8x384 | paper-det-G+DIRTY | converged | 23 | 106 | 87645 | 5 | 13 | 3.283589e+03 | 1.5504e+03 | 1.2e-06 | 2.2 | 5 | 5 | 0 of 30 (0) |  |
| B1_sweep/g1e-1 | 0.1 | albmap_75 (ini) | 8x384 | paper-det-G+DIRTY | converged | 17 | 100 | 85016 | 5 | 11 | 2.421057e+03 | 9.7499e+02 | 4.4e-06 | 2.3 | 1 | 6 | 1 of 29 (0) |  |
| B1_sweep/g3.16e-2 | 0.0316 | albmap_75 (ini) | 8x384 | paper-det-G+DIRTY | converged | 23 | 127 | 118475 | 6 | 15 | 1.936712e+03 | 5.8120e+02 | 2.5e-07 | 3.2 | 2 | 7 | 0 of 33 (0) |  |
| B1_sweep/g1e-2 | 0.01 | albmap_75 (ini) | 8x384 | paper-det-G+DIRTY | converged | 30 | 222 | 197732 | 6 | 18 | 1.673098e+03 | 3.3152e+02 | 2.5e-06 | 5.8 | 6 | 7 | 0 of 40 (0) |  |
| B1_sweep/g3.16e-3 | 0.00316 | albmap_75 (ini) | 8x384 | paper-det-G+DIRTY | converged | 50 | 489 | 457969 | 11 | 24 | 1.536413e+03 | 1.8138e+02 | 7.2e-08 | 16.9 | 13 | 15 | 1 of 73 (1) |  |
| B1_sweep/g1e-3 | 0.001 | albmap_75 (ini) | 8x384 | paper-det-G+DIRTY | ITERATION CAP | 60 | 541 | 538082 | 8 | 37 | 1.460902e+03 | 9.9799e+01 | 1.1e-02 | 19.9 | 19 | 23 | 9 of 99 (4) |  |
| B1_sweep/g3.16e-4 | 0.000316 | albmap_75 (ini) | 8x384 | paper-det-G+DIRTY | ITERATION CAP | 60 | 265 | 309489 | 7 |  | 1.433680e+03 | 5.3767e+01 | 1.6e-01 | 19.6 | 0 | 35 | 7 of 117 (2) |  |
| B1_sweep/g1e-4 | 0.0001 | albmap_75 (ini) | 8x384 | paper-det-G+DIRTY | RUNNING |  |  |  | 12 |  |  |  | 2.1e+00 | 22.2 | 0 | 0 | 23 of 49 (4) |  |

| run | build it | stage | rungs (k: qcE) | final k | hd | qcE | fit / fallback rows | fallback % | nnz | win/row | fit s max/mean | probes s | flagged | sigbar km | GLR ell / kept / status / steps | flips | t_F / t_dense s |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| B1_sweep/g1e0 | 0 | 2 | 10:0.285 15:0.222 | 15 | 20 | 0.2220 | 388488 / 21053 | 5.1 | 43084437 | 193 | 13 / 13 | 61 | 22243 | 2.52 | 4000 / 277 / TOLERANCE / 1 | 0 | 14 / 10 |
| B1_sweep/g1e0 | 10 | 2 | 10:0.334 15:0.225 | 15 | 20 | 0.2251 | 387802 / 21719 | 5.3 | 70209937 | 428 | 91 / 91 | 161 | 22334 | 2.35 | 4000 / 897 / TOLERANCE / 1 | 0 | 69 / 10 |
| B1_sweep/g1e0 | 14 | 3 | 10:0.341 15:0.236 | 15 | 20 | 0.2358 | 385358 / 23992 | 5.9 | 71602918 | 412 | 55 / 54 | 140 | 23423 | 2.10 | 4000 / 908 / TOLERANCE / 1 | 0 | 72 / 10 |
| B1_sweep/g1e0 | 29 | 3 | 10:0.388 15:0.223 | 15 | 20 | 0.2228 | 385005 / 24360 | 6.0 | 71018317 | 416 | 57 / 57 | 139 | 23471 | 2.10 | 4000 / 915 / TOLERANCE / 1 | 0 | 72 / 10 |
| B1_sweep/g3.16e-1 | 0 | 2 | 10:0.285 15:0.222 | 15 | 20 | 0.2221 | 388502 / 21039 | 5.1 | 43085709 | 193 | 13 / 13 | 61 | 22243 | 2.52 | 4000 / 774 / TOLERANCE / 1 | 0 | 14 / 10 |
| B1_sweep/g3.16e-1 | 6 | 2 | 10:0.336 15:0.230 | 15 | 20 | 0.2296 | 388174 / 21359 | 5.2 | 81013055 | 451 | 100 / 100 | 134 | 22379 | 2.48 | 4000 / 2041 / TOLERANCE / 1 | 0 | 76 / 10 |
| B1_sweep/g3.16e-1 | 12 | 2 | 10:0.361 15:0.266 20:0.231 | 20 | 25 | 0.2311 | 381845 / 27532 | 6.7 | 70427877 | 642 | 110 / 110 | 176 | 24617 | 1.96 | 4000 / 2018 / TOLERANCE / 1 | 0 | 66 / 10 |
| B1_sweep/g3.16e-1 | 13 | 3 | 10:0.369 15:0.248 | 15 | 20 | 0.2478 | 383961 / 25231 | 6.2 | 71139896 | 424 | 58 / 57 | 139 | 33877 | 1.93 | 4000 / 2021 / TOLERANCE / 1 | 0 | 70 / 9 |
| B1_sweep/g3.16e-1 | 20 | 3 | 10:0.378 15:0.269 20:0.234 | 20 | 25 | 0.2335 | 381017 / 28253 | 6.9 | 72788606 | 639 | 104 / 104 | 176 | 26678 | 1.92 | 4000 / 2021 / TOLERANCE / 1 | 0 | 74 / 9 |
| B1_sweep/g1e-1 | 0 | 2 | 10:0.285 15:0.222 | 15 | 20 | 0.2221 | 388493 / 21048 | 5.1 | 43086081 | 193 | 13 / 13 | 61 | 22243 | 2.52 | 4000 / 2143 / TOLERANCE / 1 | 0 | 14 / 10 |
| B1_sweep/g1e-1 | 4 | 2 | 10:0.418 15:0.259 20:0.202 | 20 | 25 | 0.2019 | 385845 / 23690 | 5.8 | 79755477 | 668 | 137 / 136 | 181 | 22623 | 2.55 | 6410 / 4143 / TOLERANCE / 3 | 0 | 117 / 19 |
| B1_sweep/g1e-1 | 6 | 2 | 10:0.386 15:0.275 20:0.249 | 20 | 25 | 0.2494 | 382977 / 26453 | 6.5 | 75500222 | 663 | 120 / 120 | 189 | 26718 | 2.05 | 6665 / 4303 / TOLERANCE / 2 | 0 | 129 / 29 |
| B1_sweep/g1e-1 | 11 | 3 | 10:231937154.398 15:0.254 20:0.243 | 20 | 25 | 0.2431 | 380364 / 28913 | 7.1 | 68981827 | 663 | 112 / 112 | 176 | 28512 | 1.86 | 6148 / 4155 / TOLERANCE / 1 | 0 | 92 / 20 |
| B1_sweep/g1e-1 | 15 | 3 | 10:0.367 15:0.260 20:0.229 | 20 | 25 | 0.2291 | 380272 / 29011 | 7.1 | 64317097 | 663 | 114 / 114 | 179 | 26071 | 1.85 | 5936 / 4137 / TOLERANCE / 1 | 0 | 78 / 19 |
| B1_sweep/g3.16e-2 | 0 | 2 | 10:0.285 15:0.222 | 15 | 20 | 0.2221 | 388487 / 21054 | 5.1 | 43085003 | 193 | 13 / 13 | 61 | 22243 | 2.52 | 8983 / 5850 / TOLERANCE / 3 | 0 | 33 / 34 |
| B1_sweep/g3.16e-2 | 5 | 2 | 10:0.433 15:0.247 | 15 | 20 | 0.2474 | 388467 / 21071 | 5.1 | 85169158 | 473 | 114 / 114 | 143 | 22794 | 2.55 | 10315 / 6873 / TOLERANCE / 2 | 0 | 240 / 49 |
| B1_sweep/g3.16e-2 | 9 | 2 | 10:0.397 15:0.309 20:0.266 25:0.240 | 25 | 30 | 0.2405 | 383736 / 25762 | 6.3 | 70732278 | 949 | 223 / 223 | 305 | 26348 | 2.21 | 13124 / 8839 / TOLERANCE / 2 | 0 | 166 / 76 |
| B1_sweep/g3.16e-2 | 15 | 3 | 10:0.388 15:0.277 20:0.249 | 20 | 25 | 0.2488 | 380022 / 29239 | 7.1 | 67516875 | 664 | 128 / 128 | 198 | 29983 | 1.80 | 12628 / 8264 / TOLERANCE / 1 | 0 | 169 / 79 |
| B1_sweep/g3.16e-2 | 19 | 3 | 10:0.393 15:0.292 20:0.262 25:0.245 | 25 | 30 | 0.2449 | 378903 / 30255 | 7.4 | 67058908 | 892 | 202 / 202 | 230 | 29239 | 1.77 | 11806 / 8155 / TOLERANCE / 1 | 0 | 153 / 70 |
| B1_sweep/g3.16e-2 | 21 | 3 | 10:0.420 15:0.284 20:0.258 25:0.242 | 25 | 30 | 0.2418 | 378924 / 30229 | 7.4 | 66680251 | 894 | 199 / 199 | 218 | 29248 | 1.77 | 11650 / 8139 / TOLERANCE / 1 | 0 | 153 / 68 |
| B1_sweep/g1e-2 | 0 | 2 | 10:0.285 15:0.222 | 15 | 20 | 0.2221 | 388481 / 21060 | 5.1 | 43086381 | 193 | 13 / 13 | 61 | 22243 | 2.52 | 21925 / 15143 / TOLERANCE / 4 | 0 | 83 / 171 |
| B1_sweep/g1e-2 | 3 | 2 | 10:0.387 15:0.310 20:0.253 25:0.201 | 25 | 30 | 0.2005 | 385378 / 24161 | 5.9 | 88704639 | 886 | 193 / 192 | 200 | 23106 | 2.56 | 25910 / 17024 / TOLERANCE / 2 | 0 | 526 / 325 |
| B1_sweep/g1e-2 | 8 | 2 | 10:0.440 15:0.307 20:0.296 25:0.254 30:0.240 | 30 | 35 | 0.2396 | 378700 / 30804 | 7.5 | 74728526 | 1136 | 273 / 273 | 257 | 28378 | 2.22 | 27013 / 17371 / TOLERANCE / 2 | 0 | 352 / 370 |
| B1_sweep/g1e-2 | 15 | 2 | 10:0.419 15:0.329 20:0.283 25:0.264 30:0.248 | 30 | 35 | 0.2479 | 372405 / 36802 | 9.0 | 67118967 | 1115 | 446 / 446 | 268 | 33881 | 1.61 | 24816 / 15039 / TOLERANCE / 1 | 0 | 304 / 319 |
| B1_sweep/g1e-2 | 18 | 3 | 10:0.426 15:0.311 20:0.301 25:0.260 30:0.253 35:0.240 | 35 | 40 | 0.2403 | 370921 / 38088 | 9.3 | 68889557 | 1345 | 763 / 763 | 304 | 37402 | 1.60 | 21485 / 14881 / TOLERANCE / 1 | 0 | 272 / 226 |
| B1_sweep/g1e-2 | 20 | 3 | 10:0.441 15:0.339 20:0.299 25:0.264 30:0.244 | 30 | 35 | 0.2445 | 371437 / 37585 | 9.2 | 71719164 | 1128 | 461 / 461 | 281 | 34859 | 1.59 | 23438 / 15017 / TOLERANCE / 2 | 0 | 314 / 279 |
| B1_sweep/g3.16e-3 | 0 | 2 | 10:0.285 15:0.222 | 15 | 20 | 0.2222 | 388490 / 21051 | 5.1 | 43084975 | 193 | 13 / 13 | 60 | 22243 | 2.52 | 48000 / 33421 / TOLERANCE / 6 | 0 | 178 / 1035 |
| B1_sweep/g3.16e-3 | 3 | 2 | 10:0.411 15:0.321 20:0.237 | 20 | 25 | 0.2373 | 385787 / 23753 | 5.8 | 78141170 | 589 | 129 / 128 | 208 | 23147 | 2.56 | 48000 / 35286 / RANK-CAPPED / 2 | 0 | 806 / 1386 |
| B1_sweep/g3.16e-3 | 8 | 2 | 10:0.467 15:0.354 20:0.339 25:0.312 30:0.270 35:0.255 40:0.224 | 40 | 45 | 0.2240 | 351968 / 57537 | 14.1 | 75570483 | 1597 | 799 / 798 | 324 | 30172 | 2.27 | 48000 / 32465 / TOLERANCE / 1 | 0 | 588 / 1204 |
| B1_sweep/g3.16e-3 | 18 | 2 | 10:0.440 15:0.338 20:0.346 25:0.313 30:0.280 35:0.271 40:0.233 | 40 | 45 | 0.2334 | 353874 / 55392 | 13.5 | 70090834 | 1519 | 1082 / 1082 | 346 | 40913 | 1.61 | 46379 / 25815 / TOLERANCE / 1 | 0 | 545 / 1124 |
| B1_sweep/g3.16e-3 | 24 | 3 | 10:0.439 15:0.379 20:0.351 25:0.305 30:0.280 35:0.283 40:0.233 | 40 | 45 | 0.2331 | 353518 / 55589 | 13.6 | 67425075 | 1562 | 1344 / 1344 | 364 | 43753 | 1.48 | 36879 / 25184 / TOLERANCE / 1 | 0 | 423 / 684 |
| B1_sweep/g3.16e-3 | 26 | 3 | 10:0.473 15:0.384 20:0.343 25:0.294 30:0.268 35:0.257 40:0.244 | 40 | 45 | 0.2441 | 353017 / 55985 | 13.7 | 64302832 | 1533 | 1241 / 1241 | 370 | 44059 | 1.42 | 35978 / 25015 / TOLERANCE / 1 | 0 | 397 / 657 |
| B1_sweep/g3.16e-3 | 29 | 3 | 10:0.484 15:0.362 20:0.342 25:0.307 30:0.287 35:0.273 40:0.246 | 40 | 45 | 0.2458 | 353305 / 55658 | 13.6 | 72669569 | 1538 | 1157 / 1157 | 352 | 43080 | 1.41 | 35736 / 24981 / TOLERANCE / 1 | 0 | 458 / 638 |
| B1_sweep/g3.16e-3 | 40 | 3 | 10:0.444 15:0.360 20:0.353 25:0.296 30:0.299 35:0.263 40:0.249 | 40 | 45 | 0.2489 | 352896 / 56035 | 13.7 | 55476739 | 1543 | 1361 / 1360 | 354 | 42622 | 1.40 | 35688 / 24954 / TOLERANCE / 1 | 0 | 301 / 637 |
| B1_sweep/g3.16e-3 | 43 | 3 | 10:0.473 15:0.371 20:0.356 25:0.307 30:0.306 35:0.253 40:0.234 | 40 | 45 | 0.2336 | 352956 / 55987 | 13.7 | 64664401 | 1543 | 1231 / 1231 | 356 | 44909 | 1.40 | 39228 / 25075 / TOLERANCE / 2 | 0 | 476 / 803 |
| B1_sweep/g3.16e-3 | 45 | 3 | 10:0.461 15:0.398 20:0.350 25:0.330 30:0.287 35:0.277 40:0.247 | 40 | 45 | 0.2468 | 353080 / 55864 | 13.7 | 63138174 | 1544 | 1260 / 1259 | 368 | 44953 | 1.40 | 35822 / 25000 / TOLERANCE / 1 | 0 | 470 / 636 |
| B1_sweep/g3.16e-3 | 48 | 3 | 10:0.466 15:0.375 20:0.357 25:0.312 30:0.282 35:0.284 40:0.232 | 40 | 45 | 0.2315 | 352751 / 56192 | 13.7 | 62241923 | 1544 | 1135 / 1135 | 363 | 44950 | 1.40 | 35715 / 24966 / TOLERANCE / 1 | 0 | 385 / 641 |
| B1_sweep/g1e-3 | 0 | 2 | 10:0.285 15:0.222 | 15 | 20 | 0.2221 | 388475 / 21066 | 5.1 | 43085359 | 193 | 13 / 13 | 61 | 22243 | 2.52 | 48000 / 48000 / RANK-CAPPED / 5 | 0 | 168 / 848 |
| B1_sweep/g1e-3 | 4 | 2 | 10:0.514 15:0.383 20:0.347 25:0.308 30:0.292 35:0.263 40:0.234 | 40 | 45 | 0.2337 | 347576 / 61964 | 15.1 | 66691398 | 1282 | 372 / 371 | 392 | 23486 | 2.56 | 48000 / 47861 / RANK-CAPPED / 1 | 0 | 468 / 1180 |
| B1_sweep/g1e-3 | 17 | 2 | 10:0.497 15:0.401 20:0.361 25:0.320 30:0.297 35:0.288 40:0.276 45:0.252 50:0.233 | 50 | 55 | 0.2334 | 340321 / 69181 | 16.9 | 65572946 | 1759 | 954 / 954 | 523 | 33017 | 2.22 | 48000 / 47051 / RANK-CAPPED / 1 | 0 | 412 / 1163 |
| B1_sweep/g1e-3 | 22 | 2 | 10:0.521 15:0.419 20:0.396 25:0.355 30:0.340 35:0.310 40:0.281 45:0.277 50:0.267 55:0.251 60:0.237 | 60 | 65 | 0.2372 | 338933 / 70439 | 17.2 | 66059764 | 2396 | 3775 / 3775 | 507 | 44622 | 1.94 | 48000 / 43529 / RANK-CAPPED / 1 | 0 | 469 / 1198 |
| B1_sweep/g1e-3 | 29 | 2 | 10:0.528 15:0.425 20:0.411 25:0.352 30:0.320 35:0.322 40:0.321 45:0.286 50:0.259 55:0.243 | 55 | 60 | 0.2429 | 343526 / 65628 | 16.0 | 67052240 | 2147 | 2480 / 2479 | 505 | 51264 | 1.56 | 48000 / 39690 / RANK-CAPPED / 1 | 0 | 566 / 1177 |
| B1_sweep/g1e-3 | 35 | 2 | 10:0.483 15:0.400 20:0.380 25:0.359 30:0.326 35:0.315 40:0.288 45:0.284 50:0.264 55:0.243 | 55 | 60 | 0.2426 | 344886 / 64081 | 15.7 | 56570599 | 2131 | 3110 / 3110 | 498 | 61080 | 1.33 | 48000 / 38194 / RANK-CAPPED / 1 | 0 | 435 / 1194 |
| B1_sweep/g1e-3 | 37 | 3 | 10:996065719.997 15:0.428 20:0.397 25:0.360 30:0.329 35:0.306 40:0.273 45:0.285 50:0.251 55:0.234 | 55 | 60 | 0.2339 | 344757 / 64135 | 15.7 | 67446622 | 2123 | 2874 / 2873 | 502 | 61692 | 1.29 | 48000 / 38040 / RANK-CAPPED / 1 | 0 | 571 / 1194 |
| B1_sweep/g1e-3 | 39 | 3 | 10:0.506 15:0.437 20:0.401 25:0.372 30:0.358 35:0.306 40:0.264 45:0.264 50:0.255 55:0.242 | 55 | 60 | 0.2421 | 344446 / 64411 | 15.8 | 54335187 | 2127 | 3367 / 3367 | 512 | 57352 | 1.27 | 48000 / 37962 / RANK-CAPPED / 1 | 0 | 424 / 1188 |
| B1_sweep/g3.16e-4 | 0 | 2 | 10:0.285 15:0.222 | 15 | 20 | 0.2222 | 388483 / 21058 | 5.1 | 43085085 | 193 | 13 / 13 | 61 | 22243 | 2.52 | 48000 / 48000 / RANK-CAPPED / 5 | 0 | 172 / 854 |
| B1_sweep/g3.16e-4 | 4 | 2 | 10:0.541 15:0.444 20:0.433 25:0.331 30:0.314 35:0.314 40:0.259 45:0.242 | 45 | 50 | 0.2424 | 344549 / 64990 | 15.9 | 66297113 | 1367 | 436 / 436 | 430 | 23833 | 2.56 | 48000 / 47962 / RANK-CAPPED / 1 | 0 | 556 / 1202 |
| B1_sweep/g3.16e-4 | 14 | 2 | 10:0.451 15:0.411 20:0.375 25:0.343 30:0.297 35:0.287 40:0.253 45:0.249 | 45 | 50 | 0.2486 | 350266 / 59234 | 14.5 | 65730460 | 1334 | 425 / 425 | 473 | 32491 | 2.39 | 48000 / 47936 / RANK-CAPPED / 1 | 0 | 448 / 1202 |
| B1_sweep/g3.16e-4 | 20 | 2 | 10:0.523 15:0.455 20:0.405 25:0.363 30:0.330 35:0.321 40:0.296 45:0.287 50:0.266 55:0.241 | 55 | 60 | 0.2412 | 339089 / 70377 | 17.2 | 64665376 | 1924 | 1339 / 1339 | 650 | 37797 | 2.27 | 48000 / 47919 / RANK-CAPPED / 1 | 0 | 460 / 1211 |
| B1_sweep/g3.16e-4 | 28 | 2 | 10:0.555 15:0.495 20:0.425 25:0.370 30:0.376 35:0.349 40:0.325 45:0.322 50:0.293 55:0.278 60:0.255 65:0.269 70:0.258 75:0.258 80:0.241 | 80 | 85 | 0.2414 | 316255 / 93136 | 22.7 | 61053697 | 3145 | 6999 / 6999 | 751 | 46369 | 2.07 | 48000 / 47880 / RANK-CAPPED / 1 | 0 | 375 / 1212 |
| B1_sweep/g3.16e-4 | 44 | 2 | 10:0.500 15:0.458 20:0.422 25:0.397 30:0.399 35:0.368 40:0.340 45:0.335 50:0.304 55:0.303 60:0.290 65:0.296 70:0.287 75:0.266 80:0.272 85:0.261 90:0.261 95:0.230 | 95 | 100 | 0.2296 | 319737 / 89465 | 21.9 | 55386136 | 3813 | 13303 / 13303 | 861 | 57866 | 1.72 | 48000 / 47774 / RANK-CAPPED / 1 | 0 | 378 / 1196 |
| B1_sweep/g3.16e-4 | 57 | 2 | 10:0.543 15:0.473 20:0.445 25:0.382 30:0.369 35:0.377 40:0.335 45:0.310 50:0.300 55:0.298 60:0.276 65:0.262 70:0.277 75:0.271 80:0.264 85:0.241 | 85 | 90 | 0.2412 | 328275 / 80694 | 19.7 | 63929599 | 3354 | 9772 / 9771 | 803 | 65609 | 1.36 | 48000 / 47619 / RANK-CAPPED / 1 | 0 | 469 / 1185 |
| B1_sweep/g1e-4 | 0 | 2 | 10:0.285 15:0.221 | 15 | 20 | 0.2209 | 388493 / 21048 | 5.1 | 43085505 | 193 | 13 / 13 | 61 | 22243 | 2.52 | 48000 / 48000 / RANK-CAPPED / 5 | 0 | 171 / 859 |
| B1_sweep/g1e-4 | 2 | 2 | 10:0.543 15:0.410 20:0.332 25:0.345 30:0.326 35:0.293 40:0.280 45:0.311 50:0.248 | 50 | 55 | 0.2478 | 333418 / 76120 | 18.6 | 59703330 | 1375 | 529 / 529 | 595 | 23930 | 2.56 | 48000 / 47991 / RANK-CAPPED / 1 | 0 | 419 / 1209 |
| B1_sweep/g1e-4 | 5 | 2 | 10:0.578 15:0.445 20:0.396 25:0.396 30:0.334 35:0.327 40:0.293 45:0.247 | 45 | 50 | 0.2468 | 349704 / 59810 | 14.6 | 63976986 | 1382 | 449 / 449 | 415 | 29502 | 2.51 | 48000 / 47995 / RANK-CAPPED / 1 | 0 | 414 / 1206 |
| B1_sweep/g1e-4 | 7 | 2 | 10:0.452 15:0.379 20:0.352 25:0.320 30:0.301 35:0.285 40:0.244 | 40 | 45 | 0.2444 | 355044 / 54430 | 13.3 | 58453018 | 1141 | 335 / 335 | 402 | 35346 | 2.43 | 48000 / 47990 / RANK-CAPPED / 1 | 0 | 350 / 1218 |
| B1_sweep/g1e-4 | 9 | 2 | 10:0.454 15:0.388 20:0.354 25:0.321 30:0.289 35:0.274 40:0.237 | 40 | 45 | 0.2369 | 355950 / 53463 | 13.1 | 54689191 | 1040 | 304 / 304 | 388 | 42560 | 2.36 | 48000 / 47987 / RANK-CAPPED / 1 | 0 | 260 / 1219 |
| B1_sweep/g1e-4 | 12 | 2 | 10:0.512 15:0.403 20:0.398 25:0.341 30:0.333 35:0.319 40:0.289 45:0.262 50:0.255 55:0.237 | 55 | 60 | 0.2369 | 342271 / 67066 | 16.4 | 61457413 | 1893 | 1376 / 1376 | 601 | 53370 | 2.25 | 48000 / 47991 / RANK-CAPPED / 1 | 0 | 411 / 1190 |
| B1_sweep/g1e-4 | 14 | 2 | 10:0.524 15:0.461 20:0.420 25:0.384 30:0.359 35:0.319 40:0.322 45:0.307 50:0.279 55:0.284 60:0.269 65:0.251 70:0.236 | 70 | 75 | 0.2363 | 328288 / 80982 | 19.8 | 57992734 | 2432 | 2677 / 2676 | 911 | 59384 | 2.20 | 48000 / 47987 / RANK-CAPPED / 1 | 0 | 340 / 1210 |
| B1_sweep/g1e-4 | 16 | 2 | 10:0.551 15:0.481 20:0.447 25:0.450 30:0.393 35:0.379 40:0.356 45:0.359 50:0.388 55:0.305 60:0.359 65:0.290 70:0.300 75:0.277 80:0.305 85:0.271 90:0.272 95:0.290 100:0.315 | 100 | 105 | 0.3146 | 303475 / 105752 | 25.8 | 56978917 | 3673 | 8710 / 8710 | 1336 | 65010 | 2.13 | 48000 / 47990 / RANK-CAPPED / 1 | 0 | 365 / 1208 |
| B1_sweep/g1e-4 | 18 | 2 | 10:0.575 15:0.520 20:0.445 25:0.410 30:0.406 35:0.372 40:0.372 45:0.372 50:0.367 55:0.346 60:0.317 65:0.319 70:0.311 75:0.283 80:0.256 85:0.277 90:0.248 | 90 | 95 | 0.2476 | 317240 / 91941 | 22.5 | 57276247 | 3348 | 7962 / 7962 | 1165 | 70068 | 2.07 | 48000 / 47988 / RANK-CAPPED / 1 | 0 | 397 / 1209 |
| B1_sweep/g1e-4 | 20 | 2 | 10:0.606 15:0.520 20:0.482 25:0.430 30:0.401 35:0.383 40:0.344 45:0.344 50:0.331 55:0.334 60:0.335 65:0.295 70:0.295 75:0.301 80:0.279 85:0.280 90:0.267 95:0.272 100:0.243 | 100 | 105 | 0.2433 | 305916 / 103219 | 25.2 | 57410277 | 3757 | 9908 / 9908 | 1261 | 73358 | 2.01 | 48000 / 47983 / RANK-CAPPED / 1 | 0 | 388 / 1213 |
| B1_sweep/g1e-4 | 22 | 2 | 10:0.628 15:0.542 20:0.495 25:0.485 30:0.449 35:0.423 40:0.410 45:0.389 50:0.353 55:0.358 60:0.349 65:0.330 70:0.333 75:0.314 80:0.309 85:0.304 90:0.312 95:0.307 100:0.291 | 100 | 105 | 0.2906 | 307565 / 101534 | 24.8 | 70655785 | 3784 | 10068 / 10068 | 1070 | 76554 | 1.94 | 48000 / 47972 / RANK-CAPPED / 1 | 0 | 598 / 1298 |
| B1_sweep/g1e-4 | 24 | 2 | 10:0.570 15:0.548 20:0.496 25:0.493 30:0.429 35:0.410 40:0.366 45:0.366 50:0.352 55:0.322 60:0.316 65:0.290 70:0.280 |  |  |  |  /  |  |  |  |  /  |  | 79541 | 1.86 |  /  /  /  |  |  /  |

Anomalies:
- B1_sweep/g1e0: CG DIVERGED_INDEFINITE_MAT at Newton iteration 14 after 5 its
- B1_sweep/g1e0: CG DIVERGED_INDEFINITE_MAT at Newton iteration 15 after 3 its
- B1_sweep/g1e0: CG DIVERGED_INDEFINITE_MAT at Newton iteration 16 after 3 its
- B1_sweep/g1e0: CG DIVERGED_INDEFINITE_MAT at Newton iteration 17 after 2 its
- B1_sweep/g1e0: CG DIVERGED_INDEFINITE_MAT at Newton iteration 18 after 2 its
- B1_sweep/g1e0: CG DIVERGED_INDEFINITE_MAT at Newton iteration 19 after 3 its
- B1_sweep/g1e0: CG DIVERGED_INDEFINITE_MAT at Newton iteration 20 after 3 its
- B1_sweep/g1e0: CG DIVERGED_INDEFINITE_MAT at Newton iteration 21 after 2 its
- B1_sweep/g1e0: CG DIVERGED_INDEFINITE_MAT at Newton iteration 22 after 2 its
- B1_sweep/g1e0: CG DIVERGED_INDEFINITE_MAT at Newton iteration 23 after 2 its
- B1_sweep/g1e0: CG DIVERGED_INDEFINITE_MAT at Newton iteration 24 after 2 its
- B1_sweep/g1e0: CG DIVERGED_INDEFINITE_MAT at Newton iteration 25 after 2 its
- B1_sweep/g1e0: CG DIVERGED_INDEFINITE_MAT at Newton iteration 26 after 2 its
- B1_sweep/g1e0: CG DIVERGED_INDEFINITE_MAT at Newton iteration 27 after 7 its
- B1_sweep/g1e0: the manifest marks ymir-uqice +DIRTY (manifests before 2026-10-05 do not say whether a tracked file changed or the checkout only holds untracked files)
- B1_sweep/g3.16e-1: CG DIVERGED_INDEFINITE_MAT at Newton iteration 14 after 4 its
- B1_sweep/g3.16e-1: CG DIVERGED_INDEFINITE_MAT at Newton iteration 15 after 2 its
- B1_sweep/g3.16e-1: CG DIVERGED_INDEFINITE_MAT at Newton iteration 16 after 2 its
- B1_sweep/g3.16e-1: CG DIVERGED_INDEFINITE_MAT at Newton iteration 17 after 2 its
- B1_sweep/g3.16e-1: CG DIVERGED_INDEFINITE_MAT at Newton iteration 18 after 2 its
- B1_sweep/g3.16e-1: the manifest marks ymir-uqice +DIRTY (manifests before 2026-10-05 do not say whether a tracked file changed or the checkout only holds untracked files)
- B1_sweep/g1e-1: CG DIVERGED_INDEFINITE_MAT at Newton iteration 13 after 7 its
- B1_sweep/g1e-1: the manifest marks ymir-uqice +DIRTY (manifests before 2026-10-05 do not say whether a tracked file changed or the checkout only holds untracked files)
- B1_sweep/g3.16e-2: CG DIVERGED_INDEFINITE_MAT at Newton iteration 15 after 6 its
- B1_sweep/g3.16e-2: CG DIVERGED_INDEFINITE_MAT at Newton iteration 16 after 8 its
- B1_sweep/g3.16e-2: the manifest marks ymir-uqice +DIRTY (manifests before 2026-10-05 do not say whether a tracked file changed or the checkout only holds untracked files)
- B1_sweep/g1e-2: CG DIVERGED_INDEFINITE_MAT at Newton iteration 21 after 9 its
- B1_sweep/g1e-2: CG DIVERGED_INDEFINITE_MAT at Newton iteration 22 after 5 its
- B1_sweep/g1e-2: CG DIVERGED_INDEFINITE_MAT at Newton iteration 23 after 5 its
- B1_sweep/g1e-2: CG DIVERGED_INDEFINITE_MAT at Newton iteration 24 after 3 its
- B1_sweep/g1e-2: CG DIVERGED_INDEFINITE_MAT at Newton iteration 25 after 3 its
- B1_sweep/g1e-2: CG DIVERGED_INDEFINITE_MAT at Newton iteration 26 after 2 its
- B1_sweep/g1e-2: the manifest marks ymir-uqice +DIRTY (manifests before 2026-10-05 do not say whether a tracked file changed or the checkout only holds untracked files)
- B1_sweep/g3.16e-3: 1 accepted iterates rest on a state solve that hit the nonlinear iteration cap (worst relative residual 5.4e-04, want 1e-10)
- B1_sweep/g3.16e-3: CG DIVERGED_INDEFINITE_MAT at Newton iteration 26 after 3 its
- B1_sweep/g3.16e-3: CG DIVERGED_INDEFINITE_MAT at Newton iteration 27 after 5 its
- B1_sweep/g3.16e-3: CG DIVERGED_INDEFINITE_MAT at Newton iteration 29 after 9 its
- B1_sweep/g3.16e-3: CG DIVERGED_INDEFINITE_MAT at Newton iteration 30 after 6 its
- B1_sweep/g3.16e-3: CG DIVERGED_INDEFINITE_MAT at Newton iteration 31 after 5 its
- B1_sweep/g3.16e-3: CG DIVERGED_INDEFINITE_MAT at Newton iteration 32 after 4 its
- B1_sweep/g3.16e-3: CG DIVERGED_INDEFINITE_MAT at Newton iteration 33 after 7 its
- B1_sweep/g3.16e-3: CG DIVERGED_INDEFINITE_MAT at Newton iteration 34 after 5 its
- B1_sweep/g3.16e-3: CG DIVERGED_INDEFINITE_MAT at Newton iteration 35 after 5 its
- B1_sweep/g3.16e-3: CG DIVERGED_INDEFINITE_MAT at Newton iteration 36 after 4 its
- B1_sweep/g3.16e-3: CG DIVERGED_INDEFINITE_MAT at Newton iteration 37 after 5 its
- B1_sweep/g3.16e-3: CG DIVERGED_INDEFINITE_MAT at Newton iteration 38 after 8 its
- B1_sweep/g3.16e-3: CG DIVERGED_INDEFINITE_MAT at Newton iteration 40 after 39 its
- B1_sweep/g3.16e-3: build 3 GLR RANK-CAPPED (ell 48000, kept 35286)
- B1_sweep/g3.16e-3: the manifest marks ymir-uqice +DIRTY (manifests before 2026-10-05 do not say whether a tracked file changed or the checkout only holds untracked files)
- B1_sweep/g1e-3: status ITERATION CAP
- B1_sweep/g1e-3: 4 accepted iterates rest on a state solve that hit the nonlinear iteration cap (worst relative residual 1.2e-02, want 1e-10)
- B1_sweep/g1e-3: CG DIVERGED_INDEFINITE_MAT at Newton iteration 40 after 10 its
- B1_sweep/g1e-3: CG DIVERGED_INDEFINITE_MAT at Newton iteration 41 after 8 its
- B1_sweep/g1e-3: CG DIVERGED_INDEFINITE_MAT at Newton iteration 42 after 6 its
- B1_sweep/g1e-3: CG DIVERGED_INDEFINITE_MAT at Newton iteration 43 after 5 its
- B1_sweep/g1e-3: CG DIVERGED_INDEFINITE_MAT at Newton iteration 45 after 6 its
- B1_sweep/g1e-3: CG DIVERGED_INDEFINITE_MAT at Newton iteration 46 after 5 its
- B1_sweep/g1e-3: CG DIVERGED_INDEFINITE_MAT at Newton iteration 47 after 4 its
- B1_sweep/g1e-3: CG DIVERGED_INDEFINITE_MAT at Newton iteration 48 after 4 its
- B1_sweep/g1e-3: CG DIVERGED_INDEFINITE_MAT at Newton iteration 49 after 2 its
- B1_sweep/g1e-3: CG DIVERGED_INDEFINITE_MAT at Newton iteration 50 after 3 its
- B1_sweep/g1e-3: CG DIVERGED_INDEFINITE_MAT at Newton iteration 51 after 4 its
- B1_sweep/g1e-3: CG DIVERGED_INDEFINITE_MAT at Newton iteration 52 after 5 its
- B1_sweep/g1e-3: CG DIVERGED_INDEFINITE_MAT at Newton iteration 53 after 5 its
- B1_sweep/g1e-3: CG DIVERGED_INDEFINITE_MAT at Newton iteration 54 after 3 its
- B1_sweep/g1e-3: CG DIVERGED_INDEFINITE_MAT at Newton iteration 55 after 6 its
- B1_sweep/g1e-3: CG DIVERGED_INDEFINITE_MAT at Newton iteration 56 after 5 its
- B1_sweep/g1e-3: CG DIVERGED_INDEFINITE_MAT at Newton iteration 57 after 3 its
- B1_sweep/g1e-3: CG DIVERGED_INDEFINITE_MAT at Newton iteration 58 after 9 its
- B1_sweep/g1e-3: CG DIVERGED_INDEFINITE_MAT at Newton iteration 59 after 5 its
- B1_sweep/g1e-3: build 0 GLR RANK-CAPPED (ell 48000, kept 48000)
- B1_sweep/g1e-3: build 4 GLR RANK-CAPPED (ell 48000, kept 47861)
- B1_sweep/g1e-3: build 17 GLR RANK-CAPPED (ell 48000, kept 47051)
- B1_sweep/g1e-3: build 22 GLR RANK-CAPPED (ell 48000, kept 43529)
- B1_sweep/g1e-3: build 29 GLR RANK-CAPPED (ell 48000, kept 39690)
- B1_sweep/g1e-3: build 35 GLR RANK-CAPPED (ell 48000, kept 38194)
- B1_sweep/g1e-3: build 37 GLR RANK-CAPPED (ell 48000, kept 38040)
- B1_sweep/g1e-3: build 39 GLR RANK-CAPPED (ell 48000, kept 37962)
- B1_sweep/g1e-3: the manifest marks ymir-uqice +DIRTY (manifests before 2026-10-05 do not say whether a tracked file changed or the checkout only holds untracked files)
- B1_sweep/g3.16e-4: status ITERATION CAP
- B1_sweep/g3.16e-4: 2 accepted iterates rest on a state solve that hit the nonlinear iteration cap (worst relative residual 5.9e-04, want 1e-10)
- B1_sweep/g3.16e-4: build 0 GLR RANK-CAPPED (ell 48000, kept 48000)
- B1_sweep/g3.16e-4: build 4 GLR RANK-CAPPED (ell 48000, kept 47962)
- B1_sweep/g3.16e-4: build 14 GLR RANK-CAPPED (ell 48000, kept 47936)
- B1_sweep/g3.16e-4: build 20 GLR RANK-CAPPED (ell 48000, kept 47919)
- B1_sweep/g3.16e-4: build 28 GLR RANK-CAPPED (ell 48000, kept 47880)
- B1_sweep/g3.16e-4: build 44 GLR RANK-CAPPED (ell 48000, kept 47774)
- B1_sweep/g3.16e-4: build 57 GLR RANK-CAPPED (ell 48000, kept 47619)
- B1_sweep/g3.16e-4: the manifest marks ymir-uqice +DIRTY (manifests before 2026-10-05 do not say whether a tracked file changed or the checkout only holds untracked files)
- B1_sweep/g1e-4: status RUNNING
- B1_sweep/g1e-4: 4 accepted iterates rest on a state solve that hit the nonlinear iteration cap (worst relative residual 1.3e-03, want 1e-10)
- B1_sweep/g1e-4: build 0 GLR RANK-CAPPED (ell 48000, kept 48000)
- B1_sweep/g1e-4: build 2 GLR RANK-CAPPED (ell 48000, kept 47991)
- B1_sweep/g1e-4: build 5 GLR RANK-CAPPED (ell 48000, kept 47995)
- B1_sweep/g1e-4: build 7 GLR RANK-CAPPED (ell 48000, kept 47990)
- B1_sweep/g1e-4: build 9 GLR RANK-CAPPED (ell 48000, kept 47987)
- B1_sweep/g1e-4: build 12 GLR RANK-CAPPED (ell 48000, kept 47991)
- B1_sweep/g1e-4: build 14 GLR RANK-CAPPED (ell 48000, kept 47987)
- B1_sweep/g1e-4: build 16 GLR RANK-CAPPED (ell 48000, kept 47990)
- B1_sweep/g1e-4: build 16 ended above the qcE target (0.315 at k=100)
- B1_sweep/g1e-4: build 18 GLR RANK-CAPPED (ell 48000, kept 47988)
- B1_sweep/g1e-4: build 20 GLR RANK-CAPPED (ell 48000, kept 47983)
- B1_sweep/g1e-4: build 22 GLR RANK-CAPPED (ell 48000, kept 47972)
- B1_sweep/g1e-4: build 22 ended above the qcE target (0.291 at k=100)
- B1_sweep/g1e-4: the manifest marks ymir-uqice +DIRTY (manifests before 2026-10-05 do not say whether a tracked file changed or the checkout only holds untracked files)
