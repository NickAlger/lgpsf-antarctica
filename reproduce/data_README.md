# Data for "Fast continental scale ice sheet inversion via high-rank Laguerre-Gaussian point spread function Hessian approximation"

N. Alger, T. Hartland, S. Eswar, N. Petra, O. Ghattas.  Licence: CC-BY-4.0.

This dataset holds the binary output of the runs behind the paper's figures and tables, and snapshots of the code.
The text record of every run (logs, manifests with the exact command and commits, job scripts) and the code that
makes the figures are in the repository https://github.com/NickAlger/lgpsf-antarctica.

## Use

    git clone https://github.com/NickAlger/lgpsf-antarctica && cd lgpsf-antarctica
    conda env create -f environment.yml && conda activate lgpsf-antarctica
    make data             # downloads figures.tar.gz from this dataset, checks it against SHA256SUMS, unpacks it into results_h1exp/
    make locked-check     # regenerates every figure and table and compares them with locked/SHA256SUMS
    make data-all         # the other tarballs

If the repository refuses scripted downloads (its web front end may require a login for them), download `SHA256SUMS`
and the tarballs from this page in a browser, into one folder, and run `make data DATA_FROM=<that folder>` (or
`make data-all DATA_FROM=...`): the checks and the unpacking are the same.

Each tarball holds complete run folders at their paths under `results_h1exp/` (the impulse responses in two parts); to
unpack one by hand, run `tar -xzf <name>.tar.gz` in the repository's root.  Every run of record (the repository's `reproduce/runs.tsv`) is in
exactly one tarball.  `reproduce/INVENTORY.md` in the repository describes each run: binary, job, nodes, node-hours,
and which figure or table reads it.

## Files

| File | Size | Contents |
|---|---|---|
| `figures.tar.gz` | 2.2 GB | Everything the figures and tables read: the regularization sweep (B1, with the full iterate bank of the anchor run at gamma 1e-2), the fit dumps of the continental area-study run (R4) and of the four discs, the field dump at the MAP (I3), seven impulse responses (I7), the a-priori ellipsoids (I8), the spectral and cost-evaluation runs (text only), and the plotting meshes |
| `inputs.tar.gz` | 0.2 GB | The data file `ymir_albmap.nc` and the four production meshes (from ymir-uqice at tag paper-det-M; derived from ALBMAP v1 and MEaSUREs v1), the meshes and starting points of the disc and mesh studies, the basal coordinates |
| `restart-banks.tar.gz` | 0.6 GB | The full iterate banks of two Newton runs at the anchor configuration (R2 rep3, the REG baseline R3) and the final bank of R2 rep4; with the anchor's bank in `figures.tar.gz`, a rerun can start from the MAP |
| `fitdumps-R4-repeat.tar.gz` | 1.2 GB | The continental area-study rung's second held-out set |
| `fitdumps-R9.tar.gz` | 1.5 GB | The mesh-refinement study's fit dumps and runs |
| `fitdumps-R11.tar.gz` | 3.7 GB | Three row-fit runs at the MAP |
| `impulses-I7-part1.tar.gz`, `impulses-I7-part2.tar.gz` | 2.2 + 2.3 GB | 500 impulse responses at random nodes (behind the surrogate-width comparison); one run folder in two parts, unpack both |
| `f5-iterates.tar.gz` | 0.7 GB | Field dumps at Newton iterates 0, 7, 19 and 27 of the anchor run (not in the paper) |
| `code-lgpsf-antarctica-v1.0.tar.gz` | | This repository at its release tag v1.0 (a snapshot of github.com/NickAlger/lgpsf-antarctica) |
| `code-ellipsoid_tree-paper-det-M.tar.gz`, `code-lgpsf-paper-det-M.tar.gz`, `code-lgpsf-hessian-paper-det-M.tar.gz` | | The three public libraries at tag `paper-det-M`, the code that made the results (snapshots of github.com/NickAlger/ellipsoid_tree, lgpsf, lgpsf-hessian) |
| `SHA256SUMS` | | The tarballs' checksums (`sha256sum --check SHA256SUMS`) |
| `FILES.sha256` | | Every file inside the tarballs: checksum, path, tarball |

The account details of the computing allocation are replaced in the text files by `$WORK`, `<user>` and
`<allocation>`; nothing else is changed.
