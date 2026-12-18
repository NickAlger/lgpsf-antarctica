# results_h1exp/ -- the H1EXP configuration's data tree

The configuration of `dev/H1EXP-PLAN.md`: ALBMAP heat flux in the right units (D1), -9999 fill (D2),
Laplacian (H1) regularization with delta = 1e-8 (D4, D5), the exp friction law (D6), the CHOLMOD
prior in the pencil (`--pencil-zsolve 4`, D7), built from **tag G since 2026-10-03** (`$WORK/ymir-uqice-G`,
`$WORK/lgpsf-G`, `$WORK/lgpsf-hessian-F`, which is unchanged at tag G; tag F 2026-09-30, tag E 2026-09-29,
tag C before, each in its own worktrees, D14).  Tag G = tag F + the simplified a-priori ellipsoids, the mode
ladder without the angular cap and lgpsf's one-sided Jacobi SVDs (`environment/README.md`).  Tag F = tag E
+ the adjoint-tolerance fix (a warm-started adjoint solve was loosened by ||b||/||r_warm||; every run
before tag F, A1 included, has it) + the panelled extension border (the first A4 ran out of memory
without it).  Same layout and rules as `results/` (see `results/README.md`);
`results/` and `results/common/` are frozen, because queued old-configuration jobs source
`results/common/env.sh` when they start.  Since 2026-10-11 the campaign runs on albmap_40 with the table
(`dev/CAMPAIGN-PLAN-2026-10-10.md`; tag H, then tag I from 2026-10-12: `dev/GLR-MEMORY-REDESIGN.md`); the paragraph
above describes the albmap_75 era, whose runs are kept under the `*_tagF` / `*_tagG` suffixes.

    results_h1exp/
      common/
        env.sh          modules (+ suitesparse/7.9.0), tag C paths, results root, lga_ini,
                        lga_require_flags, and the in-job checks lga_env_check / lga_check_config
        flags.sh        the shared flag block: the old one without --beta-type/--low-bound/
                        --up-bound/--scale-bound, with --pencil-zsolve 4 (header says why)
        newton_run.sh   newton_job <dir> <name> <wall> <gamma> "<extra flags>"
        manifest.sh     + configuration / law / gamma fields (tools/beta_law.py reads `law:`)
        submit.sh       + prints what it submits; DRY=1 writes everything but does not sbatch
        sync.sh         brings runs back from $WORK/lgpsf-antarctica/results_h1exp/ (logs and records;
                        --map adds each run's final bank, --big everything)
        oneshot.sh      oneshot_job: one build / dump / timing job (wave D's runs)
        readout_newton.py   the read-out of Newton runs (status by the solver's own gradient test)
        ini/            antarctica_options_real_h1exp_albmap75.ini (copy of the ymir ini) and the
                        PETSc options files; *_tacc.ini and *_memview are generated at submit
      retire_tagG.sh, retire_tagH.sh, retire_tagI.sh   move a superseded tag's runs (B1, and R3 / R2 or the R11 smokes) and the gate's
                        outputs to *_tag<X>, idempotent, to be run on the laptop AND on TACC so that the next tag's jobs find
                        fresh directories and sync.sh's names match on both sides (a re-synced identical twin is removed)
      waveA.sh          submits wave A (dev/archive/WAVES-PLAN.md): G0 + A1 + A2
      G0_gate/          the current tag's gate (gate.slurm, skx-dev; tag J since 2026-10-12 evening): golden + CHOLMOD, writes
                        verdict.txt; references golden_tag<X>_n4.fp and cholmod_laptop_n4.ref for the current tag; a retired
                        tag's verdict, logs, checks and references stay as *_tag<X>
      A1_smoke_lgpsf/   wave A smoke, LGPSF-GN-FN at gamma 1e-2 (was the P1 pilot)
      A2_smoke_reg/     wave A smoke, REG-GN-FN 5 iterations at gamma 1e-2 (was P2)
      waveB.sh          submits wave B (after read-out A): B1 + B2
      B1_sweep/         the gamma sweep, cold starts on the half-decade grid 1e0 ... 1e-3 (seven gammas since 2026-10-10;
                        to 1e-4 before), 24 nodes on albmap_40 since tag H (8 nodes on albmap_75 before): run.sh (GAMMAS= a
                        subset, WALL=, MAXITER=), g<gamma>/ the paper's run at each gamma ON THE CURRENT TAG; retire_cap60.sh
                        moves a capped run to g<gamma>_cap60 before a rerun; continue.sh continues a run from its bank as
                        g<gamma>_seg<n> (a warm restart; not used so far).  RETIRED runs keep their whole directory under a
                        suffix: g*_tagF (the first albmap_75 sweep, 2026-10-01), g*_tagG (albmap_75, 2026-10-03..06), g*_tagH
                        (albmap_40, 2026-10-11/12: five converged, 3.16e-3 out of memory at its second build, 1e-3 cancelled),
                        g1e-2_tagI and g1e-3_tagI (2026-10-12: aborted by tag I's state-solver guard on a line-search trial
                        with friction 1e30-1e34, at iterations 23 and 16; rerun on tag J, whose only change is that such a
                        trial is rejected -- THE SWEEP OF RECORD IS MIXED: 1e0 .. 3.16e-2 (and 3.16e-3 if it finishes) on
                        tag I, 1e-2 and 1e-3 on tag J; tag J follows tag I's path exactly wherever no trial fails),
                        g*_cap60 (capped at 60 iterations before a rerun), g*_ell64k (the 64000 ceiling, out of memory),
                        g1e-2_segv (the MKL segfault); readout_B_prelim.md is the read-out of 2026-10-05
      B2_memcheck_albmap40/  one N = 50 build at albmap_40, 12 nodes, -memory_view (before R9)
      B3_coords/        wave B: basal coordinates of albmap_150/50/40 (for the MAP transfer to R9 / I7)
      A3_glr_rank/ A4_adaptive_scale/ DEV1_glr_scaling/ DEV2_glr_balance/   the low-rank step's development
                        runs (rank, the adaptive sketch, scaling, balance); their READMEs say what they showed
      DIAG1_rung1_blowup/   one-shot builds with fit dumps at loaded sweep iterates (2026-10-04): run.sh,
                        readout.py (rows by their share of the QC error), levels.py (the LG level each
                        row's fit ends on)
      waveC.sh          wave C: `bash waveC.sh <adopted gamma>` = R2 x 6 + R3 (the T4 columns left it 2026-10-05)
      R2_newton_fn/     R2 (g<gamma>/rep1..6), 8 nodes, 12 h requested
      R3_reg_baseline/  R3, ONE 48 h run by default since 2026-10-05 (g<gamma>/seg1; SEGMENTS=n chains
                        further segments that decide their restart at run time)
      waveD.sh          wave D in PARTS (dump sweep discs table spectra pcg impulse mesh; scaling only on
                        request): `PARTS="..." bash waveD.sh`; a part's prerequisites are checked first, a
                        directory with a submitted job is skipped; memory is recorded in every job unless MEMLOG=0
                        (-memory_view in the log, head-node samples in mem_node0.txt)
      I3_dump/ R4_area/ R9_mesh/ R10_strong_scaling/ I7_impulse/   wave D (common/oneshot.sh jobs).
                        R9 runs on 3 / 16 / 24 nodes (ranks proportional to mesh size), B3's coordinate dumps at the same counts.
                        R4_area/inputs/ holds the anchor MAP restricted to the four discs (tracked in git as
                        a one-off exception to the *.petsc rule); R10 is on hold
      common/map.env    the ANCHOR of every run that needs "the MAP", set 2026-10-05: adopted gamma 1e-2,
                        the sweep's own run B1_sweep/g1e-2, its first full-Newton iteration (18), F5's
                        milestone iterates (0 6 13 20)
      R6_spectra/       the spectral study (F7 / T4; dev/SPECTRAL-PLAN.md v3): run.sh, one directory per
                        (gamma, pair, mode); table.sh, T4 at one MAP for four gammas; see below

## Wave A (dev/archive/WAVES-PLAN.md; run on the login node, Nick submits)

The P0 / P1 / P2 pilots were replaced on 2026-09-26 by wave A (albmap_150 dropped: production and
the L-curve on albmap_75 only).

| job | what | resources | walltime |
|---|---|---|---|
| `G0_gate/gate.slurm` | golden PIG run (old configuration) + CHOLMOD check (new configuration, ninth mesh, 3 its); writes `verdict.txt`: RUNNING, then PASS / FAIL (an early death leaves FAIL) | skx-dev, 1 node / 4 ranks | 2 h |
| `A1_smoke_lgpsf/run.sh` | LGPSF-GN-FN, R2 flags, seed 20260805, rtol 1e-5, gamma 1e-2, cold start, memory log (`mem_node0.txt`) | 4 nodes / 192 (as run 2026-09-26; newton_run.sh defaults to 8 / 384 since 2026-09-29) | 36 h |
| `A2_smoke_reg/run.sh` | REG-GN-FN, R3 flags, gamma 1e-2, 5 Newton iterations | 4 nodes / 192 (as run) | 24 h |

A1 and A2 are self-gated (`NEWTON_GATE`, common/newton_run.sh): at the start of the job they read
`G0_gate/verdict.txt`; FAIL -> exit 3 at once; PASS -> run; RUNNING / missing -> run and record
"gate pending" (`gate_status.txt`).

    DRY=1 bash waveA.sh      # look first: manifests + job scripts, no sbatch
    bash waveA.sh            # gate + A1 + A2

## Spectral runs (R6a / R6b / R7 / R8; `R6_spectra/run.sh`, header lists every mode)

    R6_spectra/g<gamma>/<h>_<p>_lanczos         R6b: loose (1e-4) kappa run, stops by the rule; EVERY T4 column
    R6_spectra/g<gamma>/<h>_<p>_lanczos_tight   R6a (pencil) / R7 (REG, full Hessian): INC_RTOL=tight, the type-2
                                                curves, a fixed 400 Lanczos steps; F7 draws every converged Ritz value
                                                (D7, revised 2026-10-28; was the 300 / 500 largest deviations, extendable)
    R6_spectra/g<gamma>/<h>_<p>_pcg_random      R8: plain PCG, 300 its, random b
    R6_spectra/g<gamma>/<h>_<p>_pcg_gradient    R8: physical right-hand side
      h = gn | full;  p = reg | lg10 | lg25 | lg50 | lg100

Each needs `GAMMA` and `BETA`.  Since 2026-10-05 (Nick) `BETA` is the ANCHOR MAP for every run, the T4
columns at the other gammas included: T4 is computed at one field with only the regularization weight
varied (`BETA=<anchor MAP> bash R6_spectra/table.sh`: gammas 1e0 1e-1 1e-2 1e-3 on the Gauss-Newton Hessian,
20 jobs), not each gamma at its own sweep MAP.  Condition numbers and PCG curves are GN only; the tight
spectra are run for both Hessians, REG included.  Nodes: an LGPSF pair at gamma <= 1e-2 runs on 8 (the adaptive sketch is ~23,000
columns at 1e-2 and at the 48,000 ceiling at 1e-3), everything else on 4; `NODES=` overrides.
`make CONFIG=h1exp spectral` (figures/locked/spectral/make_fig.py) reads this layout; the adopted
gamma and the T4 columns are the Makefile's `SPEC_ADOPTED` / `SPEC_GAMMAS` (1e-2; 1e0,1e-1,1e-2,1e-3).

## Checks

At submit time (login node): `lga_require_flags` refuses a binary without the tag C strings
(`[CONFIG]`, `delta_eff`, the heat-flux and fill options); gamma must be a positive number.

In the job (all written into the run folder):
- `env_check.txt` (before ibrun): the binary's sha256 at job start (the manifest's is from
  submit time), the SuiteSparse module from `module list`, the libcholmod and BLAS libraries
  `ldd` resolves.  The job fails unless there is exactly one libcholmod and exactly one BLAS
  family (mkl / openblas / reference / blis / flexiblas / atlas; GSL's `libgslcblas`, linked in
  every tag, is listed but not counted).
- `config_check.txt`: the `[CONFIG]` line must show beta-type=2, use-bilaplacian=0,
  stiff-mass=1.000000e-08, basal-heat-flux-scale=1.000000e-03, netcdf-fill-missing=1, the
  run's pencil-prec, pencil-zsolve=4 when pencil-prec=1, and reg-alpha equal to the run's
  gamma; with the pencil, `[LGH-PRIOR] delta_eff` must be 1e-8 (both rel 1e-6).  A watcher
  checks every 30 s while the run goes and `scancel`s the job at the first mismatch; the
  check is repeated on the whole log at the end and fails the job, as does a missing
  "Done optimizing".
- `mem_node0.txt`: `<unix time> <used MB>` on the head node, every 30 s (A1; any Newton run with
  `NEWTON_MEMLOG=1`; any one-shot or spectral job with `MEMLOG=1`, e.g. wave D's pilot).

## Figures

`make CONFIG=h1exp <target>` reads this tree and writes to `build/h1exp/` only.  The figure
scripts take the friction law from the run's manifest (`tools/beta_law.py`, plan V9); a bank
without a manifest needs `--law`.
