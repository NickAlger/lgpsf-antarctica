# docs/ -- what the code computes, written from the code

Terse, standalone `.tex` documents (with their `.pdf`) that state the equations, algorithms and parameters exactly as
implemented in ymir-uqice (`example/antarctica`), lgpsf and lgpsf-hessian -- not as described in plans or papers.  They are
current for tag **`paper-det-K`** (2026-10-20): the H1EXP configuration (Laplacian / H1 regularization with delta = 2e-7,
exp friction law, heat flux in the right units, -9999 fill, CHOLMOD regularization solves) on the albmap_40 mesh, 24 nodes /
1152 ranks.  Where the earlier isaac2015 configuration differs, paragraphs are marked *isaac2015*.

- `model/`
  - `continental_model.tex` -- nonlinear Stokes, basal friction law, misfit, regularization, discretization, units.
  - `newton_cg.tex` -- the outer Newton--CG loop: stages, forcing, the CG and its exits, the preconditioner's rebuild rule,
    the line search and its failure status.
- `pencil/` -- the LGPSF-GLR preconditioner, one document per stage; start with `pencil/overview.tex` (see `pencil/README.md`).
- `archive/` -- notes that describe earlier campaigns: `hpc/hpc_overview.tex` (the distributed-memory design and scaling
  measurements of tags B..G on albmap_75; to be rewritten on tag K data).

Notation: the H1 weight is gamma in model/ and alpha in pencil/, where gamma is the GLR shift (pencil/overview.tex, Notation).
The PDFs are built by hand: `pdflatex <file>.tex` in each folder.  The series' update history (tags C..I), its review pass and
cold-read test: `dev/archive/docs-changelog.md`.
