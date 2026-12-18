# Row support sizes of the T5 fits (2026-11-01)

A diagnostic of T5, kept as a record; inconclusive, and the paper presents T5 as planned, without conclusions drawn from this.

## Question

In T5 (the gamma 1e-2 MAP interpolated to C150 / B75 / B50, and A40 from R4c), qcE at fixed N rises with refinement and
levels off: 0.122 / 0.157 / 0.167 / 0.172 at N = 55.  Hypothesis (Nick): on the coarse meshes the impulse responses are
under-resolved, so many rows have fewer nonzeros than the row model has unknowns; with enough probes those rows are fitted
almost exactly (a discrete least-squares problem rather than a continuous one), and the error left is the window truncation.
Test: the share of rows whose deployed support has fewer than N/2 nodes (the largest row model N probes support).

## Method

- `count_support.cpp` + `support_table.py`: every row's window W_rho and deployed support D_rho from the run's fit dump, as
  production defines them (`docs/pencil/operator_fit.tex`, sections "Windows" and "Sparse assembly"), counted with
  ellipsoid_tree's exact point-in-ellipsoid test, one row at a time (memory O(rows)).  Check: sum |W| equals each build log's
  `[PENCIL-FIT] ... window nodes ... total` (2.77e7 / 1.21e8 / 4.21e8 / 8.73e8).
- `split_qc.py`: qcE over the rows with |D| < N/2 against the other rows, from the per-row QC sidecars.

## Result (`support_table.txt`, `split_qc.txt`)

| | C150 | B75 | B50 | A40 |
|---|---|---|---|---|
| median window / deployed support (N = 100), nodes | 26 / 23 | 36 / 31 | 64 / 50 | 93 / 66 |
| rows with \|D\| < N/2, N = 25 / 55 / 100 | 30 / 61 / 79% | 22 / 47 / 66% | 16 / 35 / 50% | 13 / 29 / 42% |
| N = 55: qcE of those rows (their share of the response energy) | 0.073 (20%) | 0.249 (6%) | 0.256 (1%) | 0.225 (0.7%) |
| N = 55: qcE of the other rows | 0.131 | 0.149 | 0.166 | 0.172 |

- Coarser meshes have many more small-support rows, as expected.
- On C150 they are fitted well and carry a fifth of the response energy at N = 55 (44% at N = 100): the mechanism
  contributes to C150's low qcE.
- From B75 on they are fitted worse than average and carry little energy; the trend B75 -> A40 comes from the rows with large
  support, whose qcE also rises with refinement (0.131 -> 0.172 at N = 55).  Not explained here; other factors are unknown.

## Reproducing

1. The full fit dumps (0.3 / 0.7 / 1.4 GB; the continent's ~2 GB), on the laptop:

       cd results_h1exp
       RR="$(ssh stampede3 'echo $WORK' | tail -1)/lgpsf-antarctica/results_h1exp"
       for m in albmap150 albmap75 albmap50; do rsync -av "stampede3:$RR/R9_mesh/${m}_sweep/fitdump/" R9_mesh/${m}_sweep/fitdump/; done
       rsync -av "stampede3:$RR/R4_area/albmap40/fitdump/" R4_area/albmap40/fitdump/

2. `g++ -O2 -std=c++17 -fopenmp -I <ellipsoid_tree>/include -I <eigen3> count_support.cpp -o count_support`
3. `python support_table.py > support_table.txt; python split_qc.py > split_qc.txt` (counts cached in `counts/`, untracked).
