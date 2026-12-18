# Locked items: the paper's final figures and tables

Each item below is final. Its Overleaf files are copied flat into `locked/overleaf/`; `locked/SHA256SUMS` holds their
hashes. `make locked` rebuilds the items (CONFIG=h1exp), refreshes `overleaf/` and `SHA256SUMS`, and writes and compiles
`locked_figures_and_tables.tex`: every locked figure and table with the paper's caption, nothing else (generated from
`paper/figures/` by `tools/locked_document.py`; the PDF is tracked, reproducible: no dates, fixed id). `make locked-check` rebuilds and compares with `SHA256SUMS` without touching `locked/`.
`make -C paper check` compares them with the copies the paper uses.

Paths: generators under `figures/locked/<dir>/`; build outputs under `build/h1exp/<build dir>/`; data under
`results_h1exp/`. Every `.tikz` file needs `pgfplots` (`\pgfplotsset{compat=1.16}`) unless noted. Each preview
wrapper is a standalone document; its caption is the long draft, with definitions the paper's caption leaves out. The
files use the paper's notation macros (`\nprobe`, `\Jitalic`, ...): a document that includes them loads `paper/macros.tex`.

PNG prefix macros: the `.tikz` files load their PNGs through `\providecommand`'d prefixes (default empty). In the
paper, set them before `\input` if the PNGs are in a subfolder: `\mapfigdir`, `\regfigdir`, `\areafigdir`,
`\meshfigdir`, `\lgfigdir`, `\wsDir`. Width macros (`\wallfigwidth`, `\specfigwidth`, ...) default to
`\linewidth` (`\lcfigwidth`: `0.5\linewidth`, `\pcgfigwidth`: `0.35\linewidth`, `\galfigwidth`: `0.9\linewidth`).

## T1: Newton table
- Overleaf: `newton_table_body.tex`
- LaTeX: `arydshln` (dashed rules); wrapper sets `\footnotesize`, `\tabcolsep` 3pt, `\arraystretch` 1.1
- make: `newton_table`; generator: `figures/locked/newton_table/make_table.py`
- Preview: `figures/locked/newton_table/newton_table_h1exp.tex` (build dir `tab_newton_convergence/`)
- Reads: `R2_newton_fn/g1e-2/rep3`, `R3_reg_baseline/g1e-2/seg1`

## F1 + T2: wall-clock convergence and its breakdown
- Overleaf: `wall_convergence_repeats.tikz`, `wall_breakdown_body.tex`
- LaTeX: `pgfplots` + `\usepgfplotslibrary{groupplots}`; T2 in `\footnotesize`
- make: `wall_convergence_repeats`; generator: `figures/locked/wall_convergence/make_fig.py` (+ `tikz_out.py`)
- Preview: `figures/locked/wall_convergence/wall_convergence_repeats_fig.tex` (build dir `fig_wall_convergence_repeats/`)
- Reads: `R2_newton_fn/g1e-2/rep3`, `R2_newton_fn/g1e-2/rep4`, `B1_sweep/g1e-2`, `R3_reg_baseline/g1e-2/seg1`,
  `R12_cost_eval/{B1_sweep_g1e-2, R2_newton_fn_g1e-2_rep3, R2_newton_fn_g1e-2_rep4}`

## Run-summary table: wall, Newton, CG, final relative gradient of the gamma = 1e-2 runs
- Overleaf: `run_summary_body.tex`
- LaTeX: `amsmath` (`\text`); wrapper sets `\footnotesize`
- make: `run_summary`; generator: `figures/locked/run_summary/make_table.py` (imports the Newton table's `load`)
- Preview: `figures/locked/run_summary/run_summary.tex` (build dir `tab_run_summary/`)
- Reads: `B1_sweep/g1e-2` (seed 1), `R2_newton_fn/g1e-2/rep3` (seed 2), `R2_newton_fn/g1e-2/rep4` (seed 3),
  `R3_reg_baseline/g1e-2/seg1` (REG): the runs of F1 + T2

## F4: MAP
- Overleaf: `map_paper.tikz`, `map_paper_obs.png`, `map_paper_model.png`, `map_paper_beta.png` (prefix `\mapfigdir`)
- LaTeX: `pgfplots`, `graphicx`
- make: `map_paper`; generator: `figures/locked/map/make_fig.py` (imports `map_i3.py`)
- Preview: `figures/locked/map/map_paper_fig.tex` (build dir `fig_map_paper/`)
- Reads: `B1_sweep/g1e-2` (bank), `I3_dump/map`, `common/mesh/albmap40_basal.npz`

## F6 + T3: regularization-sweep maps, L-curve, sweep table
- Overleaf: `reg_sweep_paper_maps.tikz`, `reg_sweep_paper_lcurve.tikz`, `reg_sweep_paper_body.tex`,
  `reg_sweep_paper_g1e0.png`, `reg_sweep_paper_g1e-1.png`, `reg_sweep_paper_g1e-2.png`, `reg_sweep_paper_g1e-3.png`
  (prefix `\regfigdir`)
- LaTeX: `pgfplots`, `graphicx`; T3 in `\footnotesize`
- make: `reg_sweep_paper`; generator: `figures/locked/reg_sweep/make_fig.py` (imports `lcurve.py`, `sweep_table.py`,
  `../map/make_fig.py`, `../newton_table/make_table.py`)
- Preview: `figures/locked/reg_sweep/reg_sweep_paper_fig.tex` (build dir `fig_reg_sweep_paper/`)
- Reads: `B1_sweep/g{1e0, 3.16e-1, 1e-1, 3.16e-2, 1e-2, 3.16e-3, 1e-3}` (logs; banks of the four shown),
  `common/mesh/albmap40_basal.npz`

## F8: build cost
- Overleaf: `build_cost_h1exp.tikz`
- LaTeX: `pgfplots`
- make: `build_cost_h1exp`; generator: `figures/locked/build_cost/make_fig.py` (+ `build_cost_tikz.py`)
- Preview: `figures/locked/build_cost/build_cost_fig.tex` (build dir `fig_build_cost/`)
- Reads: `B1_sweep/g{1e0, 3.16e-1, 1e-1, 3.16e-2, 1e-2, 3.16e-3, 1e-3}`

## F7 + T4: spectra, PCG, condition numbers (+ supplementary physical-RHS PCG)
- Overleaf: `spectral_eigs.tikz`, `spectral_pcg.tikz`, `t4_gn_body.tex`; supplementary `spectral_pcg_physical.tikz`
- LaTeX: `pgfplots` + `\usepgfplotslibrary{groupplots}` (`spectral_eigs`); T4 in `\footnotesize`
- make: `spectral`; generator: `figures/locked/spectral/make_fig.py` (+ `spectral_tikz.py`), T4 `t4_body.py`
- Preview: `figures/locked/spectral/spectral_paper_fig.tex`, supplementary `spectral_supp_fig.tex` (build dir `fig_spectral/`)
- Reads: `R6_spectra/` (writes `R6_spectra/t4_kappa.csv`, tracked)

## Probe-count table
- Overleaf: `probe_sweep_paper_body.tex`
- LaTeX: no extra packages; wrapper sets `\footnotesize`
- make: `probe_sweep_paper`; generator: `figures/locked/probe_sweep/make_paper_table.py`
- Preview: `figures/locked/probe_sweep/probe_sweep_paper.tex` (build dir `tab_probe_sweep/`)
- Reads: `R11_rowfit/fr_{a,b,c}_sweep_V4`, `R4_area/albmap40`, `R4_area/albmap40_qc1100`

## F3: area scaling
- Overleaf: `area_map.tikz`, `area_map_continent.png` (prefix `\areafigdir`), `area_table_body.tex`
- LaTeX: `pgfplots`, `graphicx`; the map and the table side by side (minipages 0.405 / 0.585 `\linewidth`), table in
  `\scriptsize`
- make: `area_scaling_h1exp`; generator: `figures/locked/area_scaling/make_fig.py` (CSV by `tools/sweep_csv.py`)
- Preview: `figures/locked/area_scaling/area_paper_fig.tex` (build dir `fig_area_scaling/`)
- Reads: `R4_area/` (writes `R4_area/sweep_results.csv`), `common/mesh/albmap40_basal.npz`

## Mesh figure + T5
- Overleaf: `mesh_paper.tikz`, `mesh_paper_M40_continent.png`, `mesh_paper_M40_mid.png`, `mesh_paper_M40_zoom.png`,
  `mesh_paper_M50_zoom.png`, `mesh_paper_M75_zoom.png`, `mesh_paper_M150_zoom.png` (prefix `\meshfigdir`),
  `mesh_table_body.tex`
- LaTeX: `pgfplots` + `\usetikzlibrary{calc}`, `graphicx`; T5 needs `booktabs`, in `\footnotesize`
- make: `mesh_paper`; generators: `figures/locked/meshes/make_fig.py`, T5 `make_table.py` (imports
  `../build_cost/make_fig.py`)
- Preview: `figures/locked/meshes/mesh_paper_fig.tex` (build dir `fig_mesh_paper/`)
- Reads: `common/mesh/albmap{150,75,50,40}_basal.npz`; T5: `R9_mesh/albmap{150,75,50}_{sweep,reg,lg55}`,
  `R4_area/albmap40`, `R6_spectra/g1e-2/gn_{reg,lg55}_lanczos`
- The continent panel is a plain map with M3's lettered impulse boxes (from `build/h1exp/fig_impulse_gallery/gallery_boxes.txt`;
  `impulse_gallery` runs first in `make locked`), replacing the separate locator (2026-11-03)

## M1: a-priori ellipsoids
- Overleaf: `apriori.tikz`, `apriori_beta.png` (prefix `\apfigdir`)
- LaTeX: `pgfplots`, `graphicx`
- make: `apriori`; generator: `figures/locked/apriori/make_fig.py` (imports `figures/locked/map/make_fig.py`)
- Preview: `figures/locked/apriori/apriori_fig.tex` (build dir `fig_apriori/`)
- Reads: `I8_apriori/albmap40_anchor` (the a-priori dump at the anchor MAP), `B1_sweep/g1e-2` (the bank), `R4_area/albmap40/fitdump` (N = 100)

## M2: LG modes
- Overleaf: `lg_modes.tikz`, `lg_modes_tiles.png` (prefix `\lgfigdir`)
- LaTeX: `pgfplots` + `\usetikzlibrary{calc}`, `graphicx`
- make: `lg_modes`; generator: `figures/locked/lg_modes/make_fig.py`
- Preview: `figures/locked/lg_modes/lg_modes_fig.tex` (build dir `fig_lg_modes/`)
- Reads: nothing (self-contained)

## M3: impulse responses (located on the mesh figure's continent)
- Overleaf: `gallery.tikz`, `gallery_r<0..6>_c<0..4>.png` (35; prefix `\galfigdir`)
- LaTeX: `pgfplots` + `\usetikzlibrary{calc}`, `graphicx`
- make: `impulse_gallery`; generators: `figures/locked/impulse_gallery/make_fig.py` (`--letters`: also writes `gallery_boxes.txt`, which the mesh figure reads)
- Preview: `figures/locked/impulse_gallery/gallery_fig.tex` (build dir `fig_impulse_gallery/`)
- Reads: `I7_impulse/albmap40_m3` (points_m3.txt: rows A..G), `R4_area/albmap40/fitdump` (N = 10 / 25 / 55 / 100), `I8_apriori/albmap40_anchor` (surrogate means)

## M5: window / support
- Overleaf: `window_support.tikz`, `window_support_art.png` (prefix `\wsDir`)
- LaTeX: `tikz`, `graphicx` (no pgfplots)
- make: `window_support`; generator: `figures/locked/window_support/make_fig.py` (template `window_support_overlay.tex`)
- Preview: `figures/locked/window_support/window_support_fig.tex` (build dir `fig_window_support/`)
- Reads: nothing (self-contained, synthetic mesh)

## M6: predicted against true widths
- Overleaf: `surrogate_widths.tikz`, `surrogate_widths_body.tex`
- LaTeX: `pgfplots`, `booktabs`
- make: `surrogate_widths`; generator: `figures/locked/surrogate_widths/make_fig.py` (prints the numbers quoted in the text)
- Preview: `figures/locked/surrogate_widths/surrogate_widths_fig.tex` (build dir `fig_surrogate_widths/`)
- Reads: `I7_impulse/true_widths_map40.csv` (tracked; `tools/true_widths.py` made it from the 500 random responses of `I7_impulse/albmap40_map`),
  `I8_apriori/albmap40_anchor` (formula and surrogate), `R4_area/albmap40/fitdump` (the N = 100 qc sidecar: the rows' energies)

## Record: mesh degrees of freedom (not a paper item)
- `locked/mesh_dofs.md`: elements, basal / velocity / pressure / Stokes dofs and MPI ranks of M150 .. M40, from the mesh table's run logs
- make: `mesh_dofs` (also run by `make locked`); generator: `tools/mesh_dofs.py`
- Reads: `R9_mesh/albmap150_sweep`, `R9_mesh/albmap75_sweep`, `R9_mesh/albmap50_sweep`, `R4_area/albmap40` (run.log + manifest.md)

## Record: qc$_E$ standard error of the probe-count table (not a paper item)
- `locked/qc_jackknife.md`: the leave-one-out jackknife (and bootstrap) standard error of each 50-probe qc$_E$ of T-probe_sweep from the
  held-out draw, per run and probe count, and the whole-set check of the A probes on three held-out sets; the caption's "about 1%"
- make: `qc_jackknife` (also run by `make locked`); generator: `figures/locked/probe_sweep/qc_jackknife.py`
- Reads: `R11_rowfit/fr_a_sweep_V4`, `fr_b_sweep_V4`, `fr_c_sweep_V4` (their `[LGH-QC]` per-probe lines), `R4_area/albmap40`, `R4_area/albmap40_qc1100`
