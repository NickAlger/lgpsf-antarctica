# The paper.
#   make            main.pdf (about 10 minutes: the TikZ figures are typeset on every pass)
#   make check      are the figures and tables the ones this repository generates? (check_figures.py against ../locked/overleaf)
#   make arxiv      build/arxiv.tar.gz: the source with main.bbl, the TikZ figures precompiled to PDF (see the target)
#   make journal    build/journal.zip: the same in ONE folder (Elsevier's Editorial Manager cannot process subfolders)
#                   and build/journal/main.pdf, compiled from it
SRC = main.tex main.bbl preamble.tex macros.tex introduction.tex ice_forward_inverse.tex hessian_approximation.tex \
  numerical_results.tex conclusions.tex reproducibility_appendix.tex model_appendix.tex references.bib cas-sc.cls cas-common.sty

main.pdf: $(filter-out main.bbl,$(SRC)) $(wildcard figures/*)
	latexmk -pdf -interaction=nonstopmode -halt-on-error main.tex >/dev/null

check:
	python3 check_figures.py

# arxiv: every tikzpicture is precompiled to figures/ext-*.pdf (TikZ external library) and included as a graphic, so that
# arXiv's compile takes seconds instead of minutes (a pass here takes ~2 min; arXiv timed out on it, 2026-12-18).  The PNGs
# are drawn only inside the tikzpictures, so the package does not carry them.  build/arxiv_ext/ makes the figure PDFs;
# build/arxiv/ is the package as arXiv sees it (no PNGs), compiled twice as the check.
EXT = \usetikzlibrary{external}\tikzexternalize[prefix=figures/ext-]
arxiv: main.pdf
	mkdir -p build/arxiv_ext build/arxiv/figures
	cp -r $(SRC) figures build/arxiv_ext/
	cd build/arxiv_ext && sed -i 's#\\usetikzlibrary{calc}#&\n$(subst \,\\,$(EXT))#' preamble.tex \
	  && pdflatex -shell-escape -interaction=nonstopmode -halt-on-error main.tex >/dev/null
	cp $(SRC) build/arxiv/ && cp figures/*.tikz figures/*.tex build/arxiv_ext/figures/ext-*.pdf build/arxiv/figures/
	cd build/arxiv && sed -i 's#\\usetikzlibrary{calc}#&\n$(subst \,\\,$(EXT))\\tikzset{external/mode=graphics if exists}#' preamble.tex \
	  && pdflatex -interaction=nonstopmode -halt-on-error main.tex >/dev/null && pdflatex -interaction=nonstopmode -halt-on-error main.tex >/dev/null \
	  && tar czf ../arxiv.tar.gz $(SRC) figures/*.tikz figures/*.tex figures/ext-*.pdf
	@echo "build/arxiv.tar.gz: $$(du -h build/arxiv.tar.gz | cut -f1); the check compile is build/arxiv/main.pdf"

journal: main.pdf
	rm -rf build/journal build/journal.zip && mkdir -p build/journal
	cp $(SRC) figures/* build/journal/
	sed -i 's#{figures/#{#g' build/journal/*.tex
	cd build/journal && zip -q ../journal.zip * && latexmk -pdf -interaction=nonstopmode -halt-on-error main.tex >/dev/null

.PHONY: check arxiv journal
