# Reproducibility for the paper's release (plan, 2026-11-07)

The goal: when the paper comes out, anyone can regenerate every figure and table from the published data, and anyone with
access to ymir-uqice and a cluster can redo the runs.  The decisions below were agreed with Nick on 2026-11-07.

**Level 1, figures from data (anyone).**  Clone this repository, `make data` (download the archive, verify its checksums,
unpack it into `results_h1exp/`), `make` (the locked items).  `make locked-check` confirms them bit for bit against
`locked/SHA256SUMS` in the pinned Python environment.

**Level 2, reruns (ymir-uqice access and a cluster).**  Build `ant_map_solve` at tag `paper-det-M`, run the gate as a smoke
test, run the runs of record from their run cards in stage order (or start at stage 2 from the archived anchor MAP), then
`make` on the new data.  The reproducer judges whether the result agrees with ours (D6).

## State on 2026-11-07

- `make locked-check` passes on the maintainer's laptop: all 73 Overleaf files identical to `locked/SHA256SUMS`.
- What the locked items read (traced with strace during that check): 10,006 files, 2.66 GB, all under `results_h1exp/`:

  | | size | files |
  |---|---|---|
  | logs, manifests, slurm output, the spectral runs' text files | 16 MB | 180 |
  | R4c's fit dump (M1, M3) | 2.05 GB | 9,220 |
  | I3's field dump (F4) | 293 MB | 576 |
  | I8's a-priori dump (M1, M3) | 143 MB | 15 |
  | I7's seven impulses (M3) | 67 MB | 8 |
  | the plotting meshes `common/mesh/*.npz` | 54 MB | 4 |
  | the final banks of B1 at gamma 1, 1e-1, 1e-2, 1e-3 | 38 MB | 4 |

- None of it is tracked: `.gitignore` excludes everything a run writes, an interim rule from 2026-09-20 whose replacement
  (records in git, binaries in an archive) was decided the same day and never carried out.  Only the laptop can run `make`.
- The runs of record: `reproduce/INVENTORY.md` (generated from `reproduce/runs.tsv` and the manifests by `tools/inventory.py`):
  99 runs of record, 4 runs kept for F5's data and 1 prep run; the runs of record took 5,408 node-hours on SKX (stage 1, the
  cold starts: 2,672; stage 2, at the anchor MAP: 2,666; stage 3, the MAP on other meshes: 70).  Tags: K for the B1 sweep, L for R2, R3, I3 and the spectral runs below 100 probes, M for
  the 100-probe runs, R11, R4, R9, R12, I7, I8; one binary per tag; every log comes from the job and binary its manifest names
  (checked).  The prep run (B3's coordinates) ran on tag G and contributes geometry only; so did the 500 random impulse responses of M6 (2026-12-16), at an
  earlier solve of the same MAP (the note in `reproduce/runs.tsv`), whose run also made the plotting mesh.
- Private information in the record: the TACC username and the `$WORK` path in 170 of the 180 text files the figures read
  (~2,000 occurrences each); the allocation name in every `job.slurm`.  Neither may be published (they are scrubbed, slice 2).
- Inputs that come from ymir-uqice: the data file `ymir_albmap.nc` (145 MB) and the shipped meshes.  The disc meshes and C150
  were cut by the recipe now in `reproduce/meshes/` (`make_region_mesh.py` and a Makefile, with ymir's
  `ymir_meshsheet`; it regenerates all five byte for byte); their `.p8c` files are untracked here, with checksums.
- The run scripts under `results_h1exp/` are TACC-specific (modules, `ibrun`, `$WORK`, the launch watchdog) and at HEAD refuse
  any binary but tag M's.  Each run's `manifest.md` holds its exact command.
- Two leftover albmap_75 runs (`R4_area/albmap75`, `albmap75_qc1100`, tag G) are read by `tools/sweep_csv.py`, which scans the
  whole folder; they reach `sweep_results.csv` but no figure.

## Decisions (Nick, 2026-11-07)

- **D1. The text record in git, the binaries on Zenodo.**  The scrubbed logs, manifests, job scripts, slurm output and the
  spectral runs' text files of the runs of record are committed (the 2026-09-20 policy); banks, dumps and fit dumps go to a
  Zenodo record.  `make data` downloads and verifies them into `results_h1exp/` in place.  No LFS.
- **D2. Raw outputs, no extracts.**  The figures keep reading the runs' own files; 2.66 GB is small enough.
- **D3. The archive also holds** the restart points (the full iterate banks of the anchor B1_sweep/g1e-2, R2 rep3 and rep4,
  R3: with them a reproducer can start at stage 2 and skip stage 1's 2,672 node-hours), the other B1 gammas' iterate banks,
  and the other fit dumps (R4c's second held-out set, the three R11 runs, R9, the discs).
- **D3a. F5 (the beta iterates along the Newton path) is not in the paper (length) or in `locked/`, and is not reproduced;
  its raw data is archived**: the iterate banks of R2 rep3 and R3 (already restart points) and I3's field dumps at the anchor
  run's iterates 0, 7, 19, 27 (`I3_dump/it*`, 1.7 GB).  Its generators stay in `figures/wip/beta_iterates/`.
- **D4. One binary for reruns: tag M.**  Tag L = tag K + REG preconditioning by the exact CHOLMOD factor (a REG-path default;
  the LGPSF path is untouched); tag M = tag L + the own-column repair, which fired only in the 100-probe builds of probe seed
  20260805, all of which ran on tag M, + a print line.  The command lines of B1_sweep/g1e-2 (tag K) and R2 rep3 (tag L) differ
  only in the seed and the paths.  Each manifest still records the exact tag and commits.
- **D5. Run cards.**  One card per run, generated from its manifest: stage, what it needs, nodes and ranks, the `ant_map_solve`
  arguments with path placeholders, the inputs with checksums, the measured node-hours, what reads it.  A small launcher takes
  the MPI launch command (`MPIEXEC`).  The TACC scripts stay as the record and a worked example, not the reproduction path.
- **D6. No acceptance machinery.**  Newton paths diverge under rounding and rejoin at the solution, in every Newton
  optimization (Nick's Rosenbrock study, 2026-11-07); iteration counts and wall times of a rerun will differ from ours.  The
  documentation says so in one paragraph, points at our logs, and leaves the judgement to the reproducer: no tolerance
  tables, comparison tools or verdicts.
- **D7. The gate is a smoke run**: the production configuration end to end on the ninth mesh at 4 ranks (laptop-sized), with
  our logs beside it.  No verdict.
- **D8. The archive includes `ymir_albmap.nc` and the meshes** (derived from public ALBMAP and MEaSUReS data).
- **D9. A pinned Python environment** (`environment.yml`: Python 3.11, numpy 2.4.6, scipy 1.17.1, matplotlib 3.11.1, the
  versions `locked-check` passes with) and a clean-room test: fresh clone, fresh environment, `make data`, `make locked-check`.

## The Zenodo record

2026-12-18: THE DATA WENT TO THE TEXAS DATA REPOSITORY instead (Nick), doi:10.18738/T8/NTOOUN: Zenodo rejected every upload over
1 MiB for days (HTTP 500).  TDR's limit is 4 GB per file, so the impulse responses are two tarballs (build_archive.py SPLIT); the
files went up by S3 direct upload (tools/tdr_upload.py); `make data` reads the Dataverse API (tools/fetch_data.sh).  The text below
keeps the plan's name for it.

Limits: 50 GB and 100 files per record.  Estimated ~19 GB before compression: the figure data 2.66 GB, the restart banks
~1.4 GB, the other B1 iterate banks ~2 GB, the other fit dumps ~11 GB, F5's field dumps 1.7 GB, the inputs ~0.4 GB (data file,
meshes, coordinates, plotting meshes).  The
files are tarballs, each a set of complete run folders at their `results_h1exp/` paths (the scrubbed text included, so the
record stands alone; unpacking over a clone changes nothing tracked), grouped so that `make data` fetches only what the
figures read and `make data-all` the rest.  A first grouping (fixed in slice 3): `inputs`, one `fig-<family>` per run family
(B1, R2+R3, R12, I3, R6, R11, R4, R9, I7, I8; R4c's fit dump on its own), `restart-banks`, `extra-<run>` for each other fit
dump, `f5-data` (I3's iterate dumps), `SHA256SUMS`, `README`.  The repository itself is archived separately at release (Zenodo's GitHub integration).

## Slices

1. **Inventory, plan, README** (2026-11-07): `reproduce/runs.tsv`, `tools/inventory.py`, `reproduce/INVENTORY.md`, this
   document, the README brought up to date.
2. **Scrub** (done 2026-11-07).  `tools/scrub.py` learns the account details from the records themselves (it names none of
   them): the account paths `/<fs>/<project>/<user>[/stampede3]` -> `$WORK` / `$STOCKYARD` / `$HOME` / `$SCRATCH`, the user
   name elsewhere (`written ... by`, PETSc's `by <user> on`) -> `<user>`, the allocation (`#SBATCH -A`) -> `<allocation>`; the
   project number only inside a path.  `scrub.py mirror` built a scrubbed mirror of results_h1exp/: 785 text files of the runs
   of record rewritten (manifests, job scripts, body.sh, logs, slurm output, env checks, state.txt), no binary file holding a
   detail (every file read, fit dumps included), 0 details left (`scrub.py scan`).  `make locked-check RES=<mirror>`: all 73
   files identical, every read through the mirror (strace: 12,519 opens there, none in the original tree); `mesh_dofs.md` and
   `qc_jackknife.md` regenerate identically from it (both tools now name their sources relative to the data root; mesh_dofs.py
   takes `--res`).  The 545 tracked files hold no detail.  The
   git history did; it is not published (the public repository starts from a fresh commit).
3. **Figure data.**  Scrub the text record of the runs of record in place (`scrub.py apply`; the originals stay on TACC and in a
   private tarball outside the repository) and commit it (`.gitignore` exceptions); `sweep_csv.py` takes the
   paper's rungs explicitly (drops the two albmap_75 logs); Nick's TACC step: bring back what only TACC holds (the iterate
   banks of rep4 and of the six other B1 runs); build the tarballs; `make data` / `make data-all` with checksums; `environment.yml`; the
   clean-room test.
   Progress 2026-12-17: the 785 text files holding a detail are scrubbed in place (originals in a private tarball outside the
   repository; the learned details in a private file that `LGA_SCRUB_DETAILS` names, since the records no longer hold them);
   the text record of the runs of record (1,103 files, 24 MB) is tracked with `git add -f`; `sweep_csv.py --runs` reads the
   six R4 runs of record only.  `make locked-check` on the scrubbed tree: all 76 files identical; traced, the figures read
   11,203 files under results_h1exp/ (2.66 GB) and of the banks only the final ones of B1 at gamma 1, 1e-1, 1e-2, 1e-3.
   Dropped (Nick, 2026-12-16): the iterate banks of the six other B1 gammas, which only TACC holds and nothing reads.
   The record's files are BUILT (tools/build_archive.py, 2026-12-17; on the maintainer's external drive): eight tarballs,
   14.7 GB compressed (23 GB of runs and inputs; Nick approved the grouping), SHA256SUMS, FILES.sha256 (98,934 files),
   README.md (reproduce/zenodo_README.md).  Each tarball's file list equals FILES.sha256's.  CLEAN-ROOM TEST PASSED: fresh
   clone, fresh environment from environment.yml, `make data DATA_FROM=<the files>` (19,618 files, all matching
   FILES.sha256, no tracked file changed), `make locked-check`: all 76 files identical.  Left: the upload to a Zenodo draft
   (tools/zenodo_upload.py; Nick's token), ZENODO_RECORD in the Makefile, the DOI into the paper; rep4's iterates 36-40 if
   Nick fetches them (they would join restart-banks.tar.gz: rebuild that tarball and the two sums files).
4. **Reruns.**  DONE 2026-12-17, lean (Nick: no run cards): `reproduce/README.md` and `reproduce/meshes/`.  The plan was:  `tools/runcards.py` (cards from the manifests), the launcher, `reproduce/README.md`: building tag M on a
   generic cluster (PETSc 3.21 with MKL or OpenBLAS, hypre, ParMETIS; SuiteSparse/CHOLMOD; ELPA; GSL; netCDF; the TACC scripts
   as the worked example), the gate as a smoke run, the stages and their costs, starting at stage 2, the laptop step
   (`restrict_beta.py`, `make_basal_npz.py`), the mesh recipes moved here from the working record, the paragraph of D6.
5. **Release.**  N1 into `make locked`; the README's final state; the git-history rewrite (`git filter-repo --replace-text`
   with the strings `scrub.py` learns, kept outside the repository), a last `scrub.py scan` of every tracked file, and the
   oneMKL report (the pre-release list of 2026-10-22); licence and `CITATION.cff`; the Zenodo upload,
   its DOI in the README and the paper; a release tag.

## Settled after the first draft (Nick, 2026-11-07)

- F5 is out of the paper and of `locked/`; its data is archived (D3a).
- The other B1 gammas' iterate banks are archived (D3).
- `locked/locked_figures_and_tables.pdf`: the copy committed in 521f94d predates the last compile; a fresh compile of the
  tracked .tex gives the working tree's copy byte for byte, which is committed with slice 1.
