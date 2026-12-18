#!/bin/bash
# R1 -- LGPSF-GN-SFN, the paper's method, cold start, to rel_g < 1e-5.  Three repeats:
#   REP=1 bash run.sh ; REP=2 bash run.sh ; REP=3 bash run.sh      (login node)
# The median run (by total linearized Stokes solves) is the one T1 / F1 / T2 / F4 / F5 show,
# and its final beta is the MAP every later run starts from (PLAN.md, run strategy).
set -e
REP="${REP:?set REP=1|2|3}"
HERE="$(cd "$(dirname "$0")" && pwd)"; source "$HERE/../common/env.sh"; source "$HERE/../common/flags.sh"
source "$HERE/../common/manifest.sh"; source "$HERE/../common/submit.sh"; source "$HERE/../common/newton_run.sh"
lga_require_flags "SFN] its" pencil-build-gn strategy-stage3-relg pencil-balance apriori-method
D="$HERE/rep$REP"; mkdir -p "$D"
newton_job "$D" "R1-rep$REP" 36:00:00 "--pencil-prec 1 --sfn 1 --strategy-stage3-relg 1e-1 --optim-rtol 1e-5"
