# The paper.
#   make            main.pdf (about 10 minutes: the TikZ figures are typeset on every pass)
#   make check      are the figures and tables the ones this repository generates? (check_figures.py against ../locked/overleaf)
#   make arxiv      build/arxiv.tar.gz: the source as it is here, with main.bbl
#   make journal    build/journal.zip: the same in ONE folder (Elsevier's Editorial Manager cannot process subfolders)
#                   and build/journal/main.pdf, compiled from it
SRC = main.tex main.bbl preamble.tex macros.tex introduction.tex ice_forward_inverse.tex hessian_approximation.tex \
  numerical_results.tex conclusions.tex reproducibility_appendix.tex model_appendix.tex references.bib cas-sc.cls cas-common.sty

main.pdf: $(filter-out main.bbl,$(SRC)) $(wildcard figures/*)
	latexmk -pdf -interaction=nonstopmode -halt-on-error main.tex >/dev/null

check:
	python3 check_figures.py

arxiv: main.pdf
	mkdir -p build
	tar czf build/arxiv.tar.gz $(SRC) figures

journal: main.pdf
	rm -rf build/journal build/journal.zip && mkdir -p build/journal
	cp $(SRC) figures/* build/journal/
	sed -i 's#{figures/#{#g' build/journal/*.tex
	cd build/journal && zip -q ../journal.zip * && latexmk -pdf -interaction=nonstopmode -halt-on-error main.tex >/dev/null

.PHONY: check arxiv journal
