# Per-row qcE of the area study on albmap_40 (2026-11-01)

A diagnostic of F3, kept as a record; the paper presents F3 as planned, without conclusions drawn from this.

## Question

In F3 (the albmap_40 discs r300 / r500 / r1000 / r2000 and the continent, the gamma 1e-2 MAP), qcE at N = 100 is
0.111 / 0.098 / 0.105 / 0.122 / 0.125: a mild rise with area at large N, where at N = 10 it is flat (0.45-0.50).  Is that an
effect of the domain's size, or of which regions each disc contains (impulse responses differ in shape from place to place,
some are harder to fit), or of the rows next to a disc's cut?

## Method

`qc_maps40.py`: per-row qcE, sqrt(num_i / den_i), from the per-row QC sidecars every fit writes next to its fit dump
(`tools/fitdump.py load_qc`), drawn as a field on each mesh; qcE over a row set is sqrt(sum num / sum den), which over all rows
is the fit's reported qcE.  The continental fit (R4c, `albmap40`) is also drawn in each disc's window and scored over its rows
inside the circle.  The disc meshes were generated separately (not cut from the albmap_40 node set), so rows are compared
region by region, not node by node.

## Result (N = 100; `qc_maps40.txt`, `qc_maps40.png`)

| | r300 | r500 | r1000 | r2000 | continent |
|---|---|---|---|---|---|
| the disc's own fit | 0.111 | 0.098 | 0.105 | 0.122 | 0.125 |
| the continental fit, its rows inside the circle | 0.125 | 0.114 | 0.105 | 0.118 | |

- The per-row error fields of each disc's fit and of the continental fit in the same window match feature for feature (the
  dark band east of the centre, the streak through r1000 / r2000): the hard regions are properties of the place.
- The continental fit, scored over each circle, follows the discs' own values to within ~0.015.  F3's trend with area at
  N = 100 therefore mostly reflects the regions each circle contains; discs centred elsewhere could show the opposite.
- The two smallest discs' own fits are ~0.015 better than the continental fit over the same circle (cut rows or probe
  sampling; the maps show no band of high error along the cut).

## All four probe counts (added 2026-11-01; `qc_maps40_k{10,25,55}.{png,txt}`, N = 100 = `qc_maps40.{png,txt}`)

The disc's own fit / the continental fit over the rows inside the same circle (continent: its own fit):

| N | r300 | r500 | r1000 | r2000 | continent |
|---|---|---|---|---|---|
| 10 | 0.498 / 0.530 | 0.463 / 0.470 | 0.459 / 0.449 | 0.470 / 0.460 | 0.454 |
| 25 | 0.294 / 0.309 | 0.270 / 0.279 | 0.275 / 0.262 | 0.301 / 0.279 | 0.285 |
| 55 | 0.157 / 0.186 | 0.155 / 0.172 | 0.163 / 0.158 | 0.172 / 0.169 | 0.172 |
| 100 | 0.111 / 0.125 | 0.098 / 0.114 | 0.105 / 0.105 | 0.122 / 0.118 | 0.125 |

- At every N the continental fit alone, scored circle by circle, spans as much as F3 does or more (0.449-0.530 at N = 10,
  0.105-0.125 at N = 100): with the fit, the probes and the domain fixed, location alone produces variation of F3's size.
- The difference disc minus continental-over-circle has a consistent sign by disc size at all four N: the two small discs'
  own fits are better (r300 -0.014 to -0.032, r500 -0.007 to -0.017), the two large ones equal or worse (r1000 0.000 to
  +0.013, r2000 +0.003 to +0.021).  A consistent sign over four probe counts is unlikely to be held-out sampling; a candidate
  is that a disc is a different problem near its cut (the cut changes the Hessian there), not tested.
- Summary: location explains the size of the variation across discs; a smaller, systematic domain effect (up to ~0.03)
  remains on top of it.

## Reproducing

1. The per-row QC sidecars (small; the run sync skips `fitdump/`), on the laptop:

       cd results_h1exp
       RR="$(ssh stampede3 'echo $WORK' | tail -1)/lgpsf-antarctica/results_h1exp"
       for d in r300 r500 r1000 r2000 albmap40; do
         rsync -av --include 'fitdump/' --include 'fitdump/*.qc.rank*' --exclude '*' "stampede3:$RR/R4_area/$d/" R4_area/$d/
       done

2. The disc coordinates in `../inputs/coords40/` (untracked, `CHECKSUMS.sha256`; regenerate with `coords40.sh` there, setup-only
   ant_map_solve runs).  The continent's are `B3_coords/albmap40/`.
3. `python qc_maps40.py > qc_maps40.txt`; other counts: `python qc_maps40.py --k 55 --out qc_maps40_k55.png > qc_maps40_k55.txt`
