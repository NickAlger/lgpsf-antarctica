# results/ -- the data tree

**ARCHIVED (2026-10-22): the isaac2015 configuration of 2026-09, superseded by H1EXP (`results_h1exp/`).  Frozen as the
record; nothing here is rerun.  `results_h1exp/R4_area/run.sh` still reads its disc meshes from `results/R4_area/inputs`.**

One folder per run, named by the run id in `PLAN.md` and a short purpose, with one
sub-folder per repeat / regularization value / mesh / node count where a run is a family:

    results/
      common/                       shared inputs, one copy
        mesh/albmap75_basal.npz     plotting mesh: basal node coordinates (--save-beta order)
                                    + the exact triangulation (see tools/basalmesh.py)
        <ini>, <petsc options>      the configuration every run reads
        flags.sh                    the shared flag block every run.sh sources
        smoke/                      the golden smoke test and its expected numbers
      R1_newton_sfn/rep1/           an example run folder:
        run.sh                      THE submit script: sources ../../common/flags.sh, sets only
                                    the flags that define this run, writes manifest.md, sbatch's
        manifest.md                 commits of ymir-uqice / lgpsf / lgpsf-hessian / ellipsoid_tree,
                                    sha256 of the binary, job id, node count, date, the
                                    [INVOCATION] line, checksums of the inputs and of the
                                    archived outputs
        run.log / slurm_*.out/.err  brought back verbatim by common/sync.sh; NOT committed
                                    (2026-09-20: nothing a run writes on the cluster is
                                    tracked -- body.sh, job.slurm, manifest.md, logs -- a
                                    commit from the laptop collides with the untracked
                                    copies on TACC at the next pull; the logs ship as an
                                    archive at publication)
        derived/                    small extracted data the figure scripts read
                                    (per-iteration CSV from tools/diag_tables.py, timings, qcE)
        beta/ fitdump/ apriori/     big binaries: ARCHIVED on the cluster, not committed;
                                    listed with checksums in manifest.md.  Exception: the final
                                    MAP beta of a run and the iterates a figure uses are
                                    committed (a few MB each).

Rules.
1. Every flag explicit; the shared part literally shared (`common/flags.sh`).  A run's script
   adds only what defines it.
2. No result without its manifest, written by `run.sh` at submit time.
3. Commit what a figure script reads (laptop-derived tables under `derived/`, and a run's
   final MAP or the iterates a figure needs, added explicitly with `git add -f`); archive
   the rest with checksums.  Everything a run writes on the cluster is gitignored (logs,
   manifests, job scripts, and the big dumps: `fitdump*/`, `apriori/`, `beta/`, `*.petsc`
   outside `common/`).  Bring runs back with `common/sync.sh`, never a raw rsync of the
   tree, and never commit what it brings.
4. Figure scripts read only paths inside this repository.
5. The cluster mirror is `$WORK/lgpsf-antarctica/results/`, same tree; jobs are submitted from
   inside their folder and write there.  Bring a run back with `common/sync.sh <run>`
   (`--big` also brings the bank and dumps).
   (drop the excludes to fetch the archived binaries).

The run ids, what each produces and which figures read it: see `PLAN.md`, sections
"Run plan" and the per-item "Runs needed".
