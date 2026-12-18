# lgpsf-antarctica: regenerate every figure and table from the data in results_h1exp/ (or results/).
#
#   make                the paper's locked items (CONFIG=h1exp)
#   make <name>         one item, e.g. make newton_table
#   make locked         rebuild the locked items, copy their Overleaf files to locked/overleaf/, write
#                       locked/SHA256SUMS and compile locked/locked_figures_and_tables.tex (tools/locked_document.py)
#   make locked-check   rebuild the locked items and compare the outputs with locked/SHA256SUMS (touches nothing in locked/)
#   make CONFIG=isaac2015 <name>   the superseded isaac2015 record from results/
#   make data           download the figure data from the dataset in the Texas Data Repository (DATA_DOI), check it against
#                       its SHA256SUMS and unpack it into results_h1exp/; make data-all: every tarball (14.6 GB);
#                       DATA_FROM=<folder> reads the tarballs from a folder instead (tools/fetch_data.sh)
#
# Generator sources (2026-11-02):
#   figures/locked/<item>/   the paper's final figures and tables, and everything they run or import
#                            (locked/MANIFEST.md lists the items, their Overleaf files and inputs)
#   figures/wip/<item>/      work in progress (not in the paper yet)
#   figures/archive/         superseded: isaac2015/<old dir>/ = the old campaign's wrappers, bodies, previews and
#                            scripts (and that configuration's working dirs); h1exp_superseded/ = replaced h1exp prototypes
# Build output directories keep their historical names (build/h1exp/fig_*/, tab_*/): only the sources moved.
#
# CONFIG selects the results root.  h1exp (default): results_h1exp/, generators run in build/h1exp/<dir>/ (a copy of
# the LaTeX wrapper only), everything lands under build/h1exp/.  isaac2015 (the superseded record): results/,
# generators run in figures/archive/isaac2015/<dir>/ (next to that configuration's tracked previews), bodies copied
# to build/.  The two configurations never overwrite each other.  Run names that are not decided yet are variables
# below; override them on the command line.
#
# Every h1exp target reads results_h1exp/.
PY      ?= python
PDFLATEX = pdflatex -interaction=nonstopmode -halt-on-error
MESH     = results/common/mesh/albmap75_basal.npz

CONFIG  ?= h1exp
ifeq ($(CONFIG),isaac2015)
RES      = $(CURDIR)/results
OUT      = build
WD       = figures/archive/isaac2015/$(1)
MEDIAN_REP ?= rep6
# the run whose bank is "the MAP" (F4, F5): the median repeat in this configuration
MAP_RUN   = $(RES)/R2_newton_fn/$(MEDIAN_REP)
I3_DUMP  ?= $(RES)/I3_dump/map
ITER_RUN  = $(MAP_RUN)
MESH_ARG  =
# every figure of the old configuration carries this banner (tools/stamp.py); the tables and
# LaTeX wrappers say the same in red (2026-09-26: the old runs are a record, superseded by h1exp)
export LGA_STAMP := OLD CONFIGURATION (isaac2015 setup: arctan law, bilaplacian prior, heat-flux units bug) -- superseded by h1exp
SPEC_ALPHAS = 10
else ifeq ($(CONFIG),h1exp)
RES      = $(CURDIR)/results_h1exp
OUT      = build/h1exp
WD       = $(OUT)/$(1)
# 2026-10-05 (Nick): adopted gamma 1e-2.  The run whose bank is "the MAP" (F4, F5, and everything in
# results_h1exp/waveD.sh) is the ANCHOR, the sweep's own 1e-2 run (results_h1exp/common/map.env), not
# the median repeat.  T1 / F1 / T2 / F5 show the REPRESENTATIVE LGPSF run: the median BY WALL TIME of the three probe seeds
# (Nick, 2026-10-28: wall time charges the builds, which Stokes counts miss) = rep3, seed 20261805 (5.7 / 6.2 / 6.7 h).
# Its MAP equals the anchor's to seven digits, so F4 and the downstream studies keep the anchor.
MEDIAN_REP ?= g1e-2/rep3
MAP_RUN   = $(RES)/B1_sweep/g1e-2
ITER_RUN  = $(RES)/R2_newton_fn/$(MEDIAN_REP)
MESH_ARG  = --mesh $(RES)/common/mesh/albmap40_basal.npz
I3_DUMP  ?= $(RES)/I3_dump/map
export LGA_STAMP :=
SPEC_ALPHAS = 1 3.16 10 31.6 100
else
$(error CONFIG must be isaac2015 or h1exp, not '$(CONFIG)')
endif
GEN      = $(PY) $(CURDIR)/figures
# The working dir of an item, $(call WD,<build dir name>) above, and its LaTeX wrapper(s):
#   $(call PREP,<build dir name>,<wrapper paths under figures/>)      creates WD and copies the wrappers into it (a wrapper
#                                                                     already in WD -- the isaac2015 archive -- stays put)
#   $(call PREP_OUT,<build dir name>,<wrapper paths under figures/>)  the same into $(OUT)/<dir> (the h1exp-only items)
PREP     = mkdir -p $(call WD,$(1)) && for t in $(addprefix figures/,$(2)); do [ $$t -ef $(call WD,$(1))/$$(basename $$t) ] || cp $$t $(call WD,$(1))/; done
PREP_OUT = mkdir -p $(OUT)/$(1) && for t in $(addprefix figures/,$(2)); do cp $$t $(OUT)/$(1)/; done


# two groups since 2026-09-20 (SFN left the paper); the SFN log stays listed for the record.
# PRODUCTION (when R2 reps 3-6 are back): CG_LOG = results/R2_newton_fn/rep<median>/run.log,
# REG_LOG = the R3 segments (parser gains the restart-solve subtraction first).
# PRODUCTION since 2026-09-21: the median R2 rep (rep6, seed 20260809) and R3.  R3 is still
# running (seg1 = 13 iterations; seg2 job 3524856); until the parser concatenates the segments
# (restart-solve subtraction, dev/PLAN.md), T1 / F1 / T2 show seg1 alone, marked in the caption.
PROD_CG_LOG  = $(RES)/R2_newton_fn/$(MEDIAN_REP)/run.log
# R3's segments are joined with '+' (tools/diag_tables.py parse_segments: restart preambles and the
# killed partial iterations removed, numbering and wall continuous); add seg2 / seg3 as they land
# isaac2015: R3 ended after seg2 (both 48 h segments hit the walltime; seg3 never submitted --
# the configuration changed), so REG-GN-FN is seg1+seg2, unconverged, marked in the captions
ifeq ($(CONFIG),isaac2015)
PROD_REG_LOG = $(RES)/R3_reg_baseline/seg1/run.log+$(RES)/R3_reg_baseline/seg2/run.log
else
# h1exp: ONE 48 h run at the adopted gamma (Nick, 2026-10-05), R3_reg_baseline/g1e-2/seg1
PROD_REG_LOG = $(RES)/R3_reg_baseline/g1e-2/seg1/run.log
endif
# labels (2026-11-02, Nick): h1exp drops -GN from LGPSF (every build in the paper is from the GN Hessian) and -FN from both;
# the isaac2015 record keeps its own
ifeq ($(CONFIG),h1exp)
GROUPS = --group LGPSF=$(PROD_CG_LOG) --group REG=$(PROD_REG_LOG)
else
GROUPS = --group LGPSF-GN-FN=$(PROD_CG_LOG) --group REG-GN-FN=$(PROD_REG_LOG)
endif
# T1's standalone wrapper: the isaac2015 record keeps its own caption; h1exp has newton_table_h1exp.tex (2026-11-02)
NT_WRAP = $(if $(filter h1exp,$(CONFIG)),newton_table_h1exp,newton_table)
NT_SRC  = $(if $(filter h1exp,$(CONFIG)),locked/newton_table/newton_table_h1exp.tex,archive/isaac2015/tab_newton_convergence/newton_table.tex)
# h1exp (2026-11-02): J - J* at the last iterates from R12's 17-digit costs (at the Newton runs' 1152 ranks)
ifeq ($(CONFIG),h1exp)
JFULL = --last-estimate --jfull LGPSF=$(RES)/R12_cost_eval/R2_newton_fn_g1e-2_rep3   # last iterate: the 1/2|g^T p| estimate (Nick, 2026-11-02)
# the paper's F1 (2026-11-02, Nick): labels without -FN, rep3 = seed2 (the run of T1, the median by wall time); legend order
# REG, seed1, seed2, seed3; REG black, each seed in the colour it had before
REPEAT_GROUPS = --group REG=$(PROD_REG_LOG) --group LGPSF-seed1=$(RES)/B1_sweep/g1e-2/run.log \
  --group LGPSF-seed2=$(PROD_CG_LOG) --group LGPSF-seed3=$(RES)/R2_newton_fn/g1e-2/rep4/run.log --colors k,\#a05a3c,\#1f77b4,\#9467bd \
  --last-estimate --jfull LGPSF-seed1=$(RES)/R12_cost_eval/B1_sweep_g1e-2 --jfull LGPSF-seed2=$(RES)/R12_cost_eval/R2_newton_fn_g1e-2_rep3 \
  --jfull LGPSF-seed3=$(RES)/R12_cost_eval/R2_newton_fn_g1e-2_rep4
endif

.PHONY: data data-all surrogate_widths qc_jackknife mesh_dofs run_summary impulse_gallery apriori locked locked-check probe_sweep_paper mesh_paper reg_sweep_paper map_paper wall_convergence_repeats beta_matched_wall beta_iterates_reg area_scaling_h1exp mesh_table_h1exp all newton_table wall_convergence area_scaling beta_iterates map spectral reg_sweep strong_scaling_prod lg_modes window_support mesh_table reg_sweep_h1exp lcurve_h1exp beta_maps_h1exp build_cost_h1exp balance_numbers_h1exp clean

# the paper's final items (figures/locked/, locked/MANIFEST.md), in the manifest's order
LOCKED_TARGETS = newton_table wall_convergence_repeats run_summary map_paper reg_sweep_paper build_cost_h1exp spectral probe_sweep_paper \
  area_scaling_h1exp impulse_gallery mesh_paper apriori lg_modes window_support surrogate_widths   # impulse_gallery before mesh_paper: its boxes file
ifeq ($(CONFIG),h1exp)
all: $(LOCKED_TARGETS)
else
all: newton_table wall_convergence area_scaling beta_iterates map spectral reg_sweep strong_scaling_prod lg_modes window_support mesh_table
endif

define TEX
	cd $(1) && $(PDFLATEX) $(2).tex >/dev/null && rm -f *.aux *.log
endef

newton_table:                     # PROTO
	$(call PREP,tab_newton_convergence,$(NT_SRC))
	cd $(call WD,tab_newton_convergence) && $(GEN)/locked/newton_table/make_table.py $(GROUPS)
	$(call TEX,$(call WD,tab_newton_convergence),$(NT_WRAP))
	cp $(call WD,tab_newton_convergence)/newton_table_body.tex $(OUT)/

wall_convergence:                 # PROTO
	$(call PREP,fig_wall_convergence,locked/wall_convergence/wall_convergence_fig.tex)
	cd $(call WD,fig_wall_convergence) && $(GEN)/locked/wall_convergence/make_fig.py $(GROUPS) $(JFULL) --out wall_convergence.pdf --table wall_breakdown_body.tex && $(GEN)/locked/wall_convergence/make_fig.py $(GROUPS) $(JFULL) --out wall_convergence.png
	$(call TEX,$(call WD,fig_wall_convergence),wall_convergence_fig)
	cp $(call WD,fig_wall_convergence)/wall_convergence.pdf $(call WD,fig_wall_convergence)/wall_breakdown_body.tex $(OUT)/
	$(if $(REPEAT_GROUPS),$(MAKE) --no-print-directory CONFIG=$(CONFIG) wall_convergence_repeats)

# F1 as it goes in the paper (2026-11-02, Nick): the three LGPSF seeds and REG, with T2 over all four runs (h1exp only)
wall_convergence_repeats:
	$(call PREP_OUT,fig_wall_convergence_repeats,locked/wall_convergence/wall_convergence_repeats_fig.tex)
	cd $(OUT)/fig_wall_convergence_repeats && $(GEN)/locked/wall_convergence/make_fig.py $(REPEAT_GROUPS) --out wall_convergence_repeats.png --table wall_breakdown_body.tex --tikz wall_convergence_repeats.tikz   # the figure = the .tikz (pgfplots, \input by the document); the .png is a preview
	cd $(OUT)/fig_wall_convergence_repeats && $(PDFLATEX) wall_convergence_repeats_fig.tex >/dev/null   # pass 1 of 2: the in-document references
	$(call TEX,$(OUT)/fig_wall_convergence_repeats,wall_convergence_repeats_fig)
	cp $(OUT)/fig_wall_convergence_repeats/wall_convergence_repeats.tikz $(OUT)/

area_scaling:                     # PRODUCTION since 2026-09-22: results/R4_area/sweep_results.csv (tools/sweep_csv.py from the R4 logs)
	$(call PREP,fig_area_scaling,archive/isaac2015/fig_area_scaling/area_scaling_fig.tex)
	cd $(call WD,fig_area_scaling) && $(GEN)/locked/area_scaling/make_fig.py --csv $(RES)/R4_area/sweep_results.csv
	$(call TEX,$(call WD,fig_area_scaling),area_scaling_fig)
	cp $(call WD,fig_area_scaling)/area_map.pdf $(call WD,fig_area_scaling)/area_table_body.tex $(OUT)/

PROD_BANK    = $(MAP_RUN)/beta/beta.petsc
# the law comes from the bank's run manifest (tools/beta_law.py, V9)
# the iterates of ITER_RUN (h1exp: the representative run, rep3, whose per-iteration banks are synced, not committed)
ITER_ARGS = --log $(ITER_RUN)/run.log --bank $(ITER_RUN)/beta/beta.petsc $(MESH_ARG) --by cost --thresholds 1e3,3.1623e1,1e0
beta_iterates:                    # PRODUCTION since 2026-09-21 (rep6's log and bank; the bank is synced, not committed)
	$(call PREP,fig_beta_iterates,wip/beta_iterates/beta_iterates_fig.tex)
	cd $(call WD,fig_beta_iterates) && $(GEN)/wip/beta_iterates/make_fig.py $(ITER_ARGS) --out beta_iterates.pdf && $(GEN)/wip/beta_iterates/make_fig.py $(ITER_ARGS) --out beta_iterates.png
	$(call TEX,$(call WD,fig_beta_iterates),beta_iterates_fig)
	cp $(call WD,fig_beta_iterates)/beta_iterates.pdf $(OUT)/

# h1exp (2026-11-02): the REG run's iterates at the LGPSF figure's iterations (0, 7, 16, 21, 30) and its last (35), J* = the
# LGPSF MAP's 17-digit cost; third row REG minus LGPSF at the same k (LGPSF's MAP past its k = 30).  Needs the REG banks
# (rsync R3_reg_baseline/g1e-2/seg1/beta/, ~340 MB).
REG_ITER_RUN = $(RES)/R3_reg_baseline/g1e-2/seg1
REG_ITER_ARGS = --log $(REG_ITER_RUN)/run.log --bank $(REG_ITER_RUN)/beta/beta.petsc $(MESH_ARG) --iters 0,7,16,21,30,35 \
  --jstar 1915.85409160528684 --compare-bank $(ITER_RUN)/beta/beta.petsc --compare-label LGPSF \
  --title "REG at the iterations of the LGPSF figure (J*: the LGPSF MAP)"
# LGPSF and REG at matched wall time (2026-11-02): REG's iterates 6 / 9 / 10 / 13 / 35, each with the LGPSF iterate nearest in time
MATCHED_ARGS = --lg-log $(ITER_RUN)/run.log --lg-bank $(ITER_RUN)/beta/beta.petsc --reg-log $(REG_ITER_RUN)/run.log \
  --reg-bank $(REG_ITER_RUN)/beta/beta.petsc $(MESH_ARG) --reg-iters 6,9,10,13,35 --jstar 1915.85409160528684
beta_matched_wall:
	mkdir -p $(OUT)/fig_beta_iterates
	cd $(OUT)/fig_beta_iterates && $(GEN)/wip/beta_iterates/matched_wall.py $(MATCHED_ARGS) --out matched_wall.pdf && $(GEN)/wip/beta_iterates/matched_wall.py $(MATCHED_ARGS) --out matched_wall.png
	cp $(OUT)/fig_beta_iterates/matched_wall.pdf $(OUT)/

# the paper's probe-count table (2026-11-02, Nick): N x (qc_E | nnz) x (A1, A2 = one seed, two runs; B = another seed)
probe_sweep_paper:
	$(call PREP_OUT,tab_probe_sweep,locked/probe_sweep/probe_sweep_paper.tex)
	cd $(OUT)/tab_probe_sweep && $(GEN)/locked/probe_sweep/make_paper_table.py --a1 $(RES)/R11_rowfit/fr_a_sweep_V4 --a2 $(RES)/R11_rowfit/fr_b_sweep_V4 \
	  --b $(RES)/R11_rowfit/fr_c_sweep_V4 --held $(RES)/R4_area/albmap40 --held2 $(RES)/R4_area/albmap40_qc1100 --out probe_sweep_paper_body.tex
	$(call TEX,$(OUT)/tab_probe_sweep,probe_sweep_paper)

# the run-summary table (2026-11-19, Nick): wall, Newton, CG and the final ||g||/||g_0|| of the gamma = 1e-2 runs of F1 / T2
run_summary:
	$(call PREP_OUT,tab_run_summary,locked/run_summary/run_summary.tex)
	cd $(OUT)/tab_run_summary && $(GEN)/locked/run_summary/make_table.py --group "LGPSF, seed 1=$(RES)/B1_sweep/g1e-2/run.log" \
	  --group "LGPSF, seed 2=$(PROD_CG_LOG)" --group "LGPSF, seed 3=$(RES)/R2_newton_fn/g1e-2/rep4/run.log" \
	  --group "REG=$(PROD_REG_LOG)" --out run_summary_body.tex
	$(call TEX,$(OUT)/tab_run_summary,run_summary)

beta_iterates_reg:
	mkdir -p $(OUT)/fig_beta_iterates
	cd $(OUT)/fig_beta_iterates && $(GEN)/wip/beta_iterates/make_fig.py $(REG_ITER_ARGS) --out beta_iterates_reg.pdf && $(GEN)/wip/beta_iterates/make_fig.py $(REG_ITER_ARGS) --out beta_iterates_reg.png
	cp $(OUT)/fig_beta_iterates/beta_iterates_reg.pdf $(OUT)/

# both configurations: MAP_RUN's bank (law from its manifest) and its I3 dump (h1exp: the anchor run; isaac2015
# since 2026-09-26: R2 rep6 + I3_dump/map, job 3528160; the PROTO yolo stand-in retired)
MAP_ARGS = --bank $(PROD_BANK) --dump $(I3_DUMP) $(MESH_ARG)
# the paper's F4 (2026-11-02, Nick): observed speed, MAP speed, MAP drag side by side; PNG fields + pgfplots titles and colour
# bars (map_paper.tikz); for Overleaf copy the .tikz and the three map_paper_*.png
map_paper:
	$(call PREP_OUT,fig_map_paper,locked/map/map_paper_fig.tex)
	cd $(OUT)/fig_map_paper && $(GEN)/locked/map/make_fig.py $(MAP_ARGS) --bars vertical --out map_paper   # vertical bars, units in the titles (Nick, 2026-11-02)
	$(call TEX,$(OUT)/fig_map_paper,map_paper_fig)

map:                              # PRODUCTION (isaac2015 since 2026-09-26)
	$(call PREP,fig_map,locked/map/map_fig.tex)
	cd $(call WD,fig_map) && $(GEN)/locked/map/map_i3.py $(MAP_ARGS)
	$(call TEX,$(call WD,fig_map),map_fig)
	cp $(call WD,fig_map)/map_f4.pdf $(call WD,fig_map)/map_zoom.pdf $(OUT)/

# isaac2015 (2026-09-26): the real R6 data at alpha = 10 with the OLD (pre-fix) kappa rule --
# uncertified Ritz values, the REG Lanczos runs cancelled part way (their last checkpoint), no
# R6b (T4 has the alpha = 10 column only); every output carries the estimator caveat.
# h1exp: still the mock-up until fig_spectral is moved to the new kappa rule (spectra.analyse).
ifeq ($(CONFIG),isaac2015)
spectral: export LGA_STAMP_EXTRA := SPECTRAL ESTIMATES FROM THE PRE-FIX ESTIMATOR (uncertified; REG runs partial) -- POSSIBLY INACCURATE
spectral:                         # PRODUCTION data, old configuration, old estimator
	$(call PREP,fig_spectral,archive/isaac2015/fig_spectral/spectral_old_fig.tex)
	cd $(call WD,fig_spectral) && $(GEN)/archive/isaac2015/fig_spectral/make_fig_old.py $(SPEC_CURVES) $(SPEC_KAPPA) --k 200 --no-true-res --out spectral.pdf --table kappa_body.tex
	$(call TEX,$(call WD,fig_spectral),spectral_old_fig)
	cp $(call WD,fig_spectral)/spectral.pdf $(call WD,fig_spectral)/kappa_body.tex $(OUT)/
else
# h1exp (2026-09-26): figures/locked/spectral/make_fig.py on results_h1exp/R6_spectra (spectra.analyse,
# the g<gamma>/<pair>_<mode> layout).  SPEC_ADOPTED / SPEC_GAMMAS are SET (Nick, 2026-10-05): adopted
# gamma 1e-2, T4's columns 1e0 / 1e-1 / 1e-2 / 1e-3, every column at the anchor MAP (R6_spectra/table.sh).
# Spelled as in the g<gamma> directory names; missing runs give "---" cells, so a partial tree builds.
# The type-2 panel draws every converged Ritz value of each 400-step run, REG included (D7, revised 2026-10-28; in the
# generator).  STILL TO ADAPT: T4's count row at |mu - 1| > 0.1 is dropped, and F7 becomes three panels (2026-10-26).
SPEC_ADOPTED ?= 1e-2
SPEC_GAMMAS  ?= 1e0,1e-1,1e-2,1e-3
spectral:                         # PRODUCTION generator, new kappa rule
	$(call PREP,fig_spectral,locked/spectral/spectral_paper_fig.tex locked/spectral/spectral_supp_fig.tex locked/spectral/spectral_fig.tex)
	cd $(call WD,fig_spectral) && $(GEN)/locked/spectral/make_fig.py --root $(R6) --adopted $(SPEC_ADOPTED) --gammas $(SPEC_GAMMAS) --out spectral.pdf --table kappa_body.tex --top-table top_body.tex --csv t4.csv --tikz-prefix spectral
	cd $(call WD,fig_spectral) && $(GEN)/locked/spectral/t4_body.py --csv t4.csv --root $(R6) --out t4_gn_body.tex   # the paper's T4: GN Hessian, kappa_0, builds' qcE
	$(call TEX,$(call WD,fig_spectral),spectral_paper_fig)   # the paper's two figures (pgfplots), 390 pt
	$(call TEX,$(call WD,fig_spectral),spectral_supp_fig)    # supplementary: PCG with the physical right-hand side
	$(call TEX,$(call WD,fig_spectral),spectral_fig)
	cp $(call WD,fig_spectral)/spectral.pdf $(call WD,fig_spectral)/kappa_body.tex $(call WD,fig_spectral)/top_body.tex $(call WD,fig_spectral)/t4.csv $(OUT)/
	cp $(call WD,fig_spectral)/t4.csv $(RES)/R6_spectra/t4_kappa.csv   # the record of kappa_0 AND kappa_1 (T4 prints kappa_0 only; tracked)
endif

# isaac2015 ONLY (the old kappa rule, make_fig_old.py): the directories results/R6_spectra/run.sh
# created, a<alpha>/<pair>_<mode>_K<K>[_<rhs>].
R6 = $(RES)/R6_spectra
SPEC_CURVES = --curve gn:REG:$(R6)/a10/gn_reg_lanczos_K8000:$(R6)/a10/gn_reg_pcg_K300_random/run.log \
  --curve gn:LGPSF10:$(R6)/a10/gn_lg10_lanczos_K500:$(R6)/a10/gn_lg10_pcg_K300_random/run.log \
  --curve gn:LGPSF25:$(R6)/a10/gn_lg25_lanczos_K500:$(R6)/a10/gn_lg25_pcg_K300_random/run.log \
  --curve gn:LGPSF50:$(R6)/a10/gn_lg50_lanczos_K500:$(R6)/a10/gn_lg50_pcg_K300_random/run.log \
  --curve gn:LGPSF100:$(R6)/a10/gn_lg100_lanczos_K500:$(R6)/a10/gn_lg100_pcg_K300_random/run.log \
  --curve full:REG:$(R6)/a10/full_reg_lanczos_K8000:$(R6)/a10/full_reg_pcg_K300_random/run.log \
  --curve full:LGPSF10:$(R6)/a10/full_lg10_lanczos_K500:$(R6)/a10/full_lg10_pcg_K300_random/run.log \
  --curve full:LGPSF25:$(R6)/a10/full_lg25_lanczos_K500:$(R6)/a10/full_lg25_pcg_K300_random/run.log \
  --curve full:LGPSF50:$(R6)/a10/full_lg50_lanczos_K500:$(R6)/a10/full_lg50_pcg_K300_random/run.log \
  --curve full:LGPSF100:$(R6)/a10/full_lg100_lanczos_K500:$(R6)/a10/full_lg100_pcg_K300_random/run.log
# T4: every (row, alpha) at K = 200 (R6b), the alpha = 10 column = the K = 200 truncation of the R6a / R7 runs
SPEC_KAPPA = $(foreach a,$(SPEC_ALPHAS),$(foreach h,gn full,$(foreach p,reg lg10 lg25 lg50 lg100,--kappa $(h):$(shell echo $(p) | sed 's/reg/REG/; s/lg/LGPSF/'):$(a):$(R6)/a$(a)/$(h)_$(p)_lanczos_K$(if $(filter 10,$(a)),$(if $(filter reg,$(p)),8000,500),200))))
# PRODUCTION F2 (after R10 on tag B): the node sweep n<NN>_pass<P> plus the four fixed-count builds
# at four nodes for panel (c) (results/R10_strong_scaling/run.sh with K=10|25|50|100 TAG=k<K>_n04)
strong_scaling_prod:
	$(call PREP,fig_strong_scaling)
	cd $(call WD,fig_strong_scaling) && $(GEN)/wip/strong_scaling/make_fig.py --runs '$(RES)/R10_strong_scaling/n*_pass*' --counts '$(RES)/R10_strong_scaling/k*_n04' --out strong_scaling.pdf --table efficiency_body.tex
	cp $(call WD,fig_strong_scaling)/strong_scaling.pdf $(call WD,fig_strong_scaling)/efficiency_body.tex $(OUT)/


# F6 + T3 (2026-09-26).  isaac2015: the R5 continuation rungs that finished (100 -> 31.6 -> 10; 3.16
# and 1 cancelled) plus R2 rep6 as the cold start at alpha = 10; maps need each rung's bank
# (beta/beta.petsc, synced separately).  h1exp: the cold-start L-curve (rung dirs to be named).
R5 = $(RES)/R5_reg_continuation
REG_SWEEP_ARGS = --rung 100=$(R5)/alpha_100 --rung 31.6=$(R5)/alpha_31.6 --rung 10=$(R5)/alpha_10 --cold 10=$(RES)/R2_newton_fn/$(MEDIAN_REP)
# wave B under tag G (h1exp): the nine cold-start gammas of B1 as the L-curve rungs (no --cold: every
# point is a cold start); maps need the banks (sync.sh B1_sweep --big).  Run after read-out B as
#   make CONFIG=h1exp reg_sweep_h1exp
# (no comment on the B1 line: make keeps the blanks before a trailing comment in the value, which broke
# every $(B1)/... path until 2026-10-04)
B1 = $(RES)/B1_sweep
# a sweep directory -- or, while a gamma's rerun has no log here yet, its retired 60-cap run (2026-10-05:
# 1e-3 and 3.16e-4 stopped at the 60-iteration cap and are rerun from scratch with cap 120;
# B1_sweep/retire_cap60.sh moves the capped runs to g<gamma>_cap60).  The L-curve's title says which is drawn.
b1 = $(if $(wildcard $(B1)/$(1)/run.log),$(B1)/$(1),$(B1)/$(1)_cap60)
# TAG H (2026-10-11): the seven gammas of the albmap_40 sweep (dev/CAMPAIGN-PLAN-2026-10-10.md D3) in B1_sweep/g<gamma>; the tag G
# albmap_75 runs are the *_tagG directories (retire_tagG.sh), nine gammas:
#   --rung 1=$(B1)/g1e0_tagG ... --rung 0.001=$(B1)/g1e-3_tagG --rung 0.000316=$(B1)/g3.16e-4_tagG --rung 0.0001=$(B1)/g1e-4_tagG
REG_SWEEP_H1_ARGS = --rung 1=$(B1)/g1e0 --rung 0.316=$(B1)/g3.16e-1 --rung 0.1=$(B1)/g1e-1 --rung 0.0316=$(B1)/g3.16e-2 --rung 0.01=$(B1)/g1e-2 --rung 0.00316=$(B1)/g3.16e-3 --rung 0.001=$(B1)/g1e-3
# the plotting mesh of the albmap_40 betas (tools/basalmesh.py; built from the I7 job's coordinate and element dumps, untracked: 30 MB)
SWEEP_MESH = $(RES)/common/mesh/albmap40_basal.npz
$(SWEEP_MESH):
	$(PY) tools/make_basal_npz.py --imp $(RES)/I7_impulse/albmap40_map --out $@ --note "albmap_40 (1,190,403 basal nodes): the coordinates and the basal element dump of I7_impulse/albmap40_map (job 3587035)"

reg_sweep_h1exp:                  # wave B (tag G)
	$(call PREP,fig_reg_sweep)
	cd $(call WD,fig_reg_sweep) && $(GEN)/locked/reg_sweep/sweep_table.py $(REG_SWEEP_H1_ARGS) --independent --mesh $(SWEEP_MESH) --out reg_sweep_h1exp.pdf --table reg_sweep_h1exp_body.tex
	cp $(call WD,fig_reg_sweep)/reg_sweep_h1exp.pdf $(call WD,fig_reg_sweep)/reg_sweep_h1exp_body.tex $(OUT)/

# The sweep for ASSESSMENT (2026-10-05; not the paper's F6 layout, which nine gammas do not fit in a row):
#   make CONFIG=h1exp lcurve_h1exp        the L-curve with the unconverged runs marked; from the logs alone
#   make CONFIG=h1exp beta_maps_h1exp     the MAP fields side by side, the continent and three zoom boxes,
#                                         and the change from each gamma to the next
#                                         (needs the final banks: results_h1exp/common/sync.sh B1_sweep --map)
SWEEP_RUNS = $(subst --rung,--run,$(REG_SWEEP_H1_ARGS))
LCURVE_NOTE ?= albmap_40, 24 nodes; tag I (1e0 .. 3.16e-2, 3.16e-3) + tag J (1e-2, 1e-3)
LCURVE_EXTRA ?=                   # e.g. --point 0.001=1340.010,107.559,56,"running" for a run not synced yet (lcurve.py --help)
lcurve_h1exp:
	mkdir -p $(OUT)/fig_reg_sweep
	cd $(OUT)/fig_reg_sweep && $(GEN)/locked/reg_sweep/lcurve.py $(SWEEP_RUNS) $(LCURVE_EXTRA) --out lcurve_h1exp.pdf $(if $(LCURVE_NOTE),--note "$(LCURVE_NOTE)")
# the paper's regularization figures (2026-11-02, Nick): two figures -- beta at gamma 1, 1e-1, 1e-2, 1e-3 (PNG maps +
# reg_sweep_paper_maps.tikz) and the L-curve (reg_sweep_paper_lcurve.tikz; straight-line turning-angle corner, on a node);
# for Overleaf the two .tikz, the four reg_sweep_paper_g*.png and T3 (reg_sweep_paper_body.tex)
reg_sweep_paper: $(SWEEP_MESH)
	$(call PREP_OUT,fig_reg_sweep_paper,locked/reg_sweep/reg_sweep_paper_fig.tex)
	cd $(OUT)/fig_reg_sweep_paper && $(GEN)/locked/reg_sweep/make_fig.py $(SWEEP_RUNS) --show 1,0.1,0.01,0.001 --mesh $(SWEEP_MESH) --out reg_sweep_paper
	$(call TEX,$(OUT)/fig_reg_sweep_paper,reg_sweep_paper_fig)

beta_maps_h1exp: $(SWEEP_MESH)
	mkdir -p $(OUT)/fig_reg_sweep
	cd $(OUT)/fig_reg_sweep && $(GEN)/locked/reg_sweep/beta_maps.py $(SWEEP_RUNS) --mesh $(SWEEP_MESH) --out beta_maps_h1exp

# Numbers for the paper's introduction of the row balancing (2026-10-06, Nick): how uneven the row fits are
# across the ranks before the redistribution, what it predicts after, how many rows move; at the adopted
# gamma's MAP.  Inputs: the anchor run's builds (its ladders), the wave D pilot's fixed-count builds at the
# MAP (the spectral jobs at 10 / 25 / 50 / 100 probes) and R4c's build sweep with its fit dump.  Inputs that
# are not here yet are reported as missing.  Output: build/h1exp/balance_numbers.txt.
#   make CONFIG=h1exp balance_numbers_h1exp
# R4c's sweep job (albmap75) died at launch on 2026-10-06 (an I/O error on its head node); its repeat with the
# other held-out set (albmap75_qc1100) ran the identical fit, so it serves until the rerun lands
# N1 (2026-11-03): the paper's data -- the anchor run's builds, R6's fixed-count builds at the paper's N = 10 / 25 / 55 / 100,
# and R4c (albmap_40, the anchor MAP) with its fit dump (was the albmap_75 R4 and N = 50, both superseded)
BAL_R4 = $(RES)/R4_area/albmap40
BAL_LOGS = --log $(B1)/g1e-2/run.log $(foreach n,10 25 55 100,--log $(RES)/R6_spectra/g1e-2/gn_lg$(n)_lanczos/run.log) --log $(BAL_R4)/run.log
balance_numbers_h1exp:
	mkdir -p $(OUT)
	$(PY) tools/balance_numbers.py $(BAL_LOGS) --dump $(BAL_R4)/fitdump/fit --out $(OUT)/balance_numbers.txt

# F8 (2026-10-04): what one preconditioner build costs against gamma, and the low-rank step's components
# against the sketch width.  From the B1 logs alone (no run is made for it).  The 1e-2 bar and Newton split
# come from the sweep's own 1e-2 run since 2026-10-05 (the resubmitted job; until then the DIAG1 one-shot
# build and the run that segfaulted stood in).  BUILD_COST_NOTE= drops the banner.
#   make CONFIG=h1exp build_cost_h1exp
BUILD_COST_1E2  ?= $(B1)/g1e-2
BUILD_COST_NEWTON ?=
BUILD_COST_NOTE ?=
# tag K (2026-10-28): the seven gammas of the sweep; every build climbs the doubling ladder, so panel (b) is --ladder
BUILD_COST_ARGS = --run 1=$(B1)/g1e0 --run 0.316=$(B1)/g3.16e-1 --run 0.1=$(B1)/g1e-1 --run 0.0316=$(B1)/g3.16e-2 --run 0.01=$(BUILD_COST_1E2) --run 0.00316=$(B1)/g3.16e-3 --run 0.001=$(B1)/g1e-3 --ladder $(BUILD_COST_NEWTON)
build_cost_h1exp:                 # the paper's F8 (2026-11-02): build_cost_h1exp.tikz (pgfplots) + the matplotlib .pdf/.png preview
	$(call PREP_OUT,fig_build_cost,locked/build_cost/build_cost_fig.tex)
	cd $(OUT)/fig_build_cost && $(GEN)/locked/build_cost/make_fig.py $(BUILD_COST_ARGS) --out build_cost_h1exp.pdf --table build_cost_h1exp_body.tex --tikz build_cost_h1exp.tikz $(if $(BUILD_COST_NOTE),--note "$(BUILD_COST_NOTE)")
	$(call TEX,$(OUT)/fig_build_cost,build_cost_fig)
	cp $(OUT)/fig_build_cost/build_cost_h1exp.pdf $(OUT)/fig_build_cost/build_cost_h1exp_body.tex $(OUT)/fig_build_cost/build_cost_h1exp.tikz $(OUT)/

reg_sweep:                        # PRODUCTION data (isaac2015)
	$(call PREP,fig_reg_sweep,archive/isaac2015/fig_reg_sweep/reg_sweep_fig.tex)
	cd $(call WD,fig_reg_sweep) && $(GEN)/locked/reg_sweep/sweep_table.py $(REG_SWEEP_ARGS) --out reg_sweep.pdf --table reg_sweep_body.tex
	$(call TEX,$(call WD,fig_reg_sweep),reg_sweep_fig)
	cp $(call WD,fig_reg_sweep)/reg_sweep.pdf $(call WD,fig_reg_sweep)/reg_sweep_body.tex $(OUT)/

lg_modes:                         # self-contained
	$(call PREP,fig_lg_modes,locked/lg_modes/lg_modes_fig.tex)
	cd $(call WD,fig_lg_modes) && $(GEN)/locked/lg_modes/make_fig.py
	$(call TEX,$(call WD,fig_lg_modes),lg_modes_fig)

window_support:                   # self-contained (M5; a computed schematic: art by make_fig.py, all text by the TikZ overlay)
	$(call PREP,fig_window_support,locked/window_support/window_support_fig.tex)
	cd $(call WD,fig_window_support) && $(GEN)/locked/window_support/make_fig.py
	$(call TEX,$(call WD,fig_window_support),window_support_fig)   # the paper's version (2026-11-02): window_support.tikz + _art.png, 390 pt

# h1exp (2026-11-01): F3 from the albmap_40 discs + R4c, T5 from R9 + R4c + R6 (figures/locked/meshes/make_table.py)
#   make CONFIG=h1exp area_scaling_h1exp mesh_table_h1exp
area_scaling_h1exp:
	$(call PREP_OUT,fig_area_scaling,locked/area_scaling/area_paper_fig.tex)
	$(GEN)/../tools/sweep_csv.py $(RES)/R4_area --out $(RES)/R4_area/sweep_results.csv --runs albmap40 albmap40_qc1100 r300 r500 r1000 r2000
	cd $(OUT)/fig_area_scaling && $(GEN)/locked/area_scaling/make_fig.py --csv $(RES)/R4_area/sweep_results.csv --mesh $(RES)/common/mesh/albmap40_basal.npz --continent albmap40 --out area_map.pdf --table area_table_body.tex --tikz area_map.tikz
	$(call TEX,$(OUT)/fig_area_scaling,area_paper_fig)   # the paper's F3: the map (PNG + TikZ) beside the table, 390 pt
	cp $(OUT)/fig_area_scaling/area_map.pdf $(OUT)/fig_area_scaling/area_table_body.tex $(OUT)/
# the paper's mesh figure (2026-11-02, Nick): the four R9 meshes, edges only, and a 200 km zoom at Pine Island
#   (plotting meshes: results_h1exp/R9_mesh/inputs/meshes/mesh_dumps.sh, then tools/make_basal_npz.py --ids; untracked)
mesh_paper:
	$(call PREP_OUT,fig_mesh_paper,locked/meshes/mesh_paper_fig.tex)
	@[ -f $(OUT)/fig_impulse_gallery/gallery_boxes.txt ] || $(MAKE) --no-print-directory CONFIG=h1exp impulse_gallery   # M3's boxes on the continent
	cd $(OUT)/fig_mesh_paper && $(GEN)/locked/meshes/make_fig.py --mesh-dir $(RES)/common/mesh --out mesh_paper \
	  --map-boxes $(CURDIR)/$(OUT)/fig_impulse_gallery/gallery_boxes.txt   # (2026-11-03, Nick) the continent is a plain map with M3's lettered boxes
	cd $(OUT)/fig_mesh_paper && $(GEN)/locked/meshes/make_table.py --res $(RES) --out mesh_table_body.tex   # T5, beside the figure
	$(call TEX,$(OUT)/fig_mesh_paper,mesh_paper_fig)

# M1 (LOCKED): formula / screened Poisson / fitted ellipsoids over the drag, Pine Island 600 km box.  The paper's data: the
# a-priori dump at the anchor MAP (I8_apriori/albmap40_anchor, job 3676035) and R4c's N = 100 fit dump.
M1_AP   ?= $(RES)/I8_apriori/albmap40_anchor/apriori/ap_b1_      # the anchor MAP, tag M (job 3676035)
M1_BANK ?= $(RES)/B1_sweep/g1e-2/beta/beta.petsc
M1_FIT  ?= $(RES)/R4_area/albmap40/fitdump/fit                     # R4c, the anchor MAP, tag M
M1_K    ?= 100
M1_NOTE ?= The paper data: the anchor MAP (B1\\_sweep/g1e-2), its a-priori dump (I8 albmap40\\_anchor) and the R4c fits at N = 100.   # no apostrophes: echo quotes it
apriori:
	$(call PREP_OUT,fig_apriori,locked/apriori/apriori_fig.tex)
	cd $(OUT)/fig_apriori && $(GEN)/locked/apriori/make_fig.py --apriori $(M1_AP) --bank $(M1_BANK) --fitdump $(M1_FIT) --k $(M1_K) $(MESH_ARG) --out apriori
	echo '$(M1_NOTE)' > $(OUT)/fig_apriori/apriori_note.tex
	$(call TEX,$(OUT)/fig_apriori,apriori_fig)

# M3 (LOCKED; supersedes M4): fits at N ascending, then the truth; its rows' boxes are on the mesh figure's continent (no separate locator since 2026-11-03).  The paper's data: the 7 impulses
# at the anchor MAP (I7_impulse/albmap40_m3, job 3676325), R4c's fits at N = 10 / 25 / 55 / 100, the anchor a-priori dump.
M3_IMP  ?= $(RES)/I7_impulse/albmap40_m3                          # the 7 rows at the anchor MAP, tag M (job 3676325)
M3_PTS  ?= $(RES)/I7_impulse/points_m3.txt
M3_FIT  ?= $(RES)/R4_area/albmap40/fitdump/fit      # R4c: the anchor MAP, tag M (synced 2026-11-03)
M3_KS   ?= 10,25,55,100
M3_AP   ?= $(RES)/I8_apriori/albmap40_anchor/apriori/ap_b1_
M3_SEL  ?= 0,1,2,3,4,5,6
M3_NOTE ?= The paper data: impulses, surrogate means and the R4c fits all at the anchor MAP (B1\\_sweep/g1e-2), tag M.   # no apostrophes: echo quotes it
impulse_gallery:
	$(call PREP_OUT,fig_impulse_gallery,locked/impulse_gallery/gallery_fig.tex)
	cd $(OUT)/fig_impulse_gallery && $(GEN)/locked/impulse_gallery/make_fig.py --impulse $(M3_IMP) --points $(M3_PTS) --fitdump $(M3_FIT) \
	  --ks $(M3_KS) --apriori $(M3_AP) --select $(M3_SEL) $(MESH_ARG) --letters --out gallery
	echo '$(M3_NOTE)' > $(OUT)/fig_impulse_gallery/gallery_note.tex
	$(call TEX,$(OUT)/fig_impulse_gallery,gallery_fig)

# M6 (LOCKED, 2026-12-16): widths predicted by the length-scale formula and by the surrogate against the true ones at 500 random
# nodes.  The true widths are a tracked file, made once from the 5 GB of responses of I7_impulse/albmap40_map (job 3587035):
#   tools/true_widths.py --impulse results_h1exp/I7_impulse/albmap40_map --apriori $(M6_AP) --skip 31 --out $(M6_TRUE)
M6_TRUE ?= $(RES)/I7_impulse/true_widths_map40.csv
M6_AP   ?= $(RES)/I8_apriori/albmap40_anchor/apriori/ap_b1_
M6_FIT  ?= $(RES)/R4_area/albmap40/fitdump/fit                     # only its qc sidecar: the rows' energies
surrogate_widths:
	$(call PREP_OUT,fig_surrogate_widths,locked/surrogate_widths/surrogate_widths_fig.tex)
	cd $(OUT)/fig_surrogate_widths && $(GEN)/locked/surrogate_widths/make_fig.py --true $(M6_TRUE) --apriori $(M6_AP) --fitdump $(M6_FIT) --k 100 --out surrogate_widths
	$(call TEX,$(OUT)/fig_surrogate_widths,surrogate_widths_fig)

mesh_table_h1exp:
	mkdir -p $(OUT)/tab_mesh_scaling
	cd $(OUT)/tab_mesh_scaling && $(GEN)/locked/meshes/make_table.py --res $(RES) --out mesh_table_body.tex
	cp $(OUT)/tab_mesh_scaling/mesh_table_body.tex $(OUT)/

mesh_table:                       # skeleton until R9
	$(call PREP,tab_mesh_scaling,archive/isaac2015/tab_mesh_scaling/mesh_table.tex)
	$(call TEX,$(call WD,tab_mesh_scaling),mesh_table)

# ---- the locked deliverables (locked/MANIFEST.md) --------------------------------------------------------------------
# The Overleaf files of the locked items, relative to build/h1exp/, in the manifest's order (basenames are unique: they are
# copied flat into locked/overleaf/).  Always built with CONFIG=h1exp, one target at a time.
LOCKED_BUILD = build/h1exp
LOCKED_FILES = tab_newton_convergence/newton_table_body.tex \
  fig_wall_convergence_repeats/wall_convergence_repeats.tikz \
  fig_wall_convergence_repeats/wall_breakdown_body.tex \
  tab_run_summary/run_summary_body.tex \
  fig_map_paper/map_paper.tikz \
  fig_map_paper/map_paper_obs.png \
  fig_map_paper/map_paper_model.png \
  fig_map_paper/map_paper_beta.png \
  fig_reg_sweep_paper/reg_sweep_paper_maps.tikz \
  fig_reg_sweep_paper/reg_sweep_paper_lcurve.tikz \
  fig_reg_sweep_paper/reg_sweep_paper_body.tex \
  fig_reg_sweep_paper/reg_sweep_paper_g1e0.png \
  fig_reg_sweep_paper/reg_sweep_paper_g1e-1.png \
  fig_reg_sweep_paper/reg_sweep_paper_g1e-2.png \
  fig_reg_sweep_paper/reg_sweep_paper_g1e-3.png \
  fig_build_cost/build_cost_h1exp.tikz \
  fig_spectral/spectral_eigs.tikz \
  fig_spectral/spectral_pcg.tikz \
  fig_spectral/t4_gn_body.tex \
  fig_spectral/spectral_pcg_physical.tikz \
  tab_probe_sweep/probe_sweep_paper_body.tex \
  fig_area_scaling/area_map.tikz \
  fig_area_scaling/area_map_continent.png \
  fig_area_scaling/area_table_body.tex \
  fig_mesh_paper/mesh_paper.tikz \
  fig_mesh_paper/mesh_table_body.tex \
  fig_mesh_paper/mesh_paper_M40_continent.png \
  fig_mesh_paper/mesh_paper_M40_mid.png \
  fig_mesh_paper/mesh_paper_M40_zoom.png \
  fig_mesh_paper/mesh_paper_M50_zoom.png \
  fig_mesh_paper/mesh_paper_M75_zoom.png \
  fig_mesh_paper/mesh_paper_M150_zoom.png \
  fig_apriori/apriori.tikz \
  fig_apriori/apriori_beta.png \
  fig_lg_modes/lg_modes.tikz \
  fig_lg_modes/lg_modes_tiles.png \
  fig_impulse_gallery/gallery.tikz \
  fig_impulse_gallery/gallery_r0_c0.png \
  fig_impulse_gallery/gallery_r0_c1.png \
  fig_impulse_gallery/gallery_r0_c2.png \
  fig_impulse_gallery/gallery_r0_c3.png \
  fig_impulse_gallery/gallery_r0_c4.png \
  fig_impulse_gallery/gallery_r1_c0.png \
  fig_impulse_gallery/gallery_r1_c1.png \
  fig_impulse_gallery/gallery_r1_c2.png \
  fig_impulse_gallery/gallery_r1_c3.png \
  fig_impulse_gallery/gallery_r1_c4.png \
  fig_impulse_gallery/gallery_r2_c0.png \
  fig_impulse_gallery/gallery_r2_c1.png \
  fig_impulse_gallery/gallery_r2_c2.png \
  fig_impulse_gallery/gallery_r2_c3.png \
  fig_impulse_gallery/gallery_r2_c4.png \
  fig_impulse_gallery/gallery_r3_c0.png \
  fig_impulse_gallery/gallery_r3_c1.png \
  fig_impulse_gallery/gallery_r3_c2.png \
  fig_impulse_gallery/gallery_r3_c3.png \
  fig_impulse_gallery/gallery_r3_c4.png \
  fig_impulse_gallery/gallery_r4_c0.png \
  fig_impulse_gallery/gallery_r4_c1.png \
  fig_impulse_gallery/gallery_r4_c2.png \
  fig_impulse_gallery/gallery_r4_c3.png \
  fig_impulse_gallery/gallery_r4_c4.png \
  fig_impulse_gallery/gallery_r5_c0.png \
  fig_impulse_gallery/gallery_r5_c1.png \
  fig_impulse_gallery/gallery_r5_c2.png \
  fig_impulse_gallery/gallery_r5_c3.png \
  fig_impulse_gallery/gallery_r5_c4.png \
  fig_impulse_gallery/gallery_r6_c0.png \
  fig_impulse_gallery/gallery_r6_c1.png \
  fig_impulse_gallery/gallery_r6_c2.png \
  fig_impulse_gallery/gallery_r6_c3.png \
  fig_impulse_gallery/gallery_r6_c4.png \
  fig_window_support/window_support.tikz \
  fig_window_support/window_support_art.png \
  fig_surrogate_widths/surrogate_widths.tikz \
  fig_surrogate_widths/surrogate_widths_body.tex
LOCKED_MAKE  = for t in $(LOCKED_TARGETS); do $(MAKE) --no-print-directory CONFIG=h1exp $$t || exit 1; done

# the degree-of-freedom counts of the four production meshes (2026-11-04): locked/mesh_dofs.md, from the mesh table's run logs
mesh_dofs:
	$(PY) tools/mesh_dofs.py

# the probe-count table's qc_E standard error (2026-11-04): locked/qc_jackknife.md, the leave-one-out jackknife over the
# held-out probes of the R11 sweeps and the whole-set check on the R4 continental pair
QC_JACK_ARGS = --a1 $(RES)/R11_rowfit/fr_a_sweep_V4 --a2 $(RES)/R11_rowfit/fr_b_sweep_V4 --b $(RES)/R11_rowfit/fr_c_sweep_V4 \
  --held $(RES)/R4_area/albmap40 --held2 $(RES)/R4_area/albmap40_qc1100
qc_jackknife:
	$(PY) figures/locked/probe_sweep/qc_jackknife.py $(QC_JACK_ARGS)

locked:
	$(LOCKED_MAKE)
	mkdir -p locked/overleaf
	cd $(LOCKED_BUILD) && cp $(LOCKED_FILES) $(CURDIR)/locked/overleaf/
	cd locked/overleaf && sha256sum $(notdir $(LOCKED_FILES)) > ../SHA256SUMS
	$(PY) tools/locked_document.py   # every locked figure and table with the paper's caption (from paper/figures/)
	$(PY) tools/mesh_dofs.py >/dev/null   # locked/mesh_dofs.md: the dof counts of the four meshes, from the run logs
	$(PY) figures/locked/probe_sweep/qc_jackknife.py $(QC_JACK_ARGS) >/dev/null   # locked/qc_jackknife.md: the qc_E standard error
	cd locked && $(PDFLATEX) locked_figures_and_tables.tex >/dev/null && $(PDFLATEX) locked_figures_and_tables.tex >/dev/null && rm -f locked_figures_and_tables.aux locked_figures_and_tables.log locked_figures_and_tables.out
	@echo "locked/: $(words $(LOCKED_FILES)) files copied, SHA256SUMS written, locked_figures_and_tables.pdf compiled"

# rebuild and compare with the record; writes only build/h1exp/locked_check.sha, never locked/
# the dataset (Texas Data Repository; dev/REPRODUCIBILITY.md): https://doi.org/10.18738/T8/NTOOUN
DATA_DOI ?= doi:10.18738/T8/NTOOUN
data:
	DATA_DOI=$(DATA_DOI) DATA_FROM=$(DATA_FROM) tools/fetch_data.sh figures
data-all:
	DATA_DOI=$(DATA_DOI) DATA_FROM=$(DATA_FROM) tools/fetch_data.sh all

locked-check:
	$(LOCKED_MAKE)
	cd $(LOCKED_BUILD) && for f in $(LOCKED_FILES); do echo "$$(sha256sum < $$f | cut -d' ' -f1)  $$(basename $$f)"; done > locked_check.sha
	@if diff locked/SHA256SUMS $(LOCKED_BUILD)/locked_check.sha; then echo "locked-check: all $(words $(LOCKED_FILES)) files identical to locked/SHA256SUMS"; \
	 else echo "locked-check: FAILED -- the build differs from locked/SHA256SUMS (diff above: < record, > build)"; exit 1; fi

clean:
	rm -rf figures/*/*/*.aux figures/*/*/*.log figures/*/*/__pycache__ figures/archive/isaac2015/*/*.aux figures/archive/isaac2015/*/*.log
