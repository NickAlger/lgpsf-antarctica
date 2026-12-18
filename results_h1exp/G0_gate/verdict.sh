#!/bin/bash
# verdict.sh -- (re)compute G0's verdict.txt from gate_n4.log in this directory (TAG K since 2026-10-20; tag J's two-run
# verdict is in git history).  Called at the end of gate.slurm; can be re-run by hand on the login node (text processing
# only, no MPI):   cd $WORK/lgpsf-antarctica/results_h1exp/G0_gate && bash verdict.sh
# The run: the paper's configuration end to end on the ninth mesh, gamma 1e-2, rel_g 1e-5, n = 4, the economic rebuild
# rule on its deterministic clock (gate.slurm).  PASS needs ALL of:
#   - "Done optimizing" and "[NEWTON] status: CONVERGED";
#   - lga_check_config: the [CONFIG] fields of the tag (env.sh) and delta_eff 2e-7, plus rebuild-clock=1;
#   - the binary's self-checks: R-consistency < 1e-12, the [LGH-LADDER] banner of the table, the shared factor's
#     "copies per node" line;
#   - against the reference REF (the first passing tag K gate's own log gate_n4_tagK.log once it exists, same machine;
#     else the laptop run gate_laptop_n4.ref): the final cost within TOL relative (LGA_GATE_COST_TOL, default 1e-6 on the
#     same machine, 1e-5 against the laptop), the same build iterations (the deterministic clock makes the schedule a
#     property of the path), the kept rank of the first build equal, and the Newton iterations within +-2 of the
#     reference's or of the laptop reference's (the two known paths, 15 and 18; 2026-10-30) -- judged on the same machine only; against the laptop the
#     count is reported, not judged (the first TACC gate, 2026-10-20: 15 vs 18 at the same MAP and the same builds, the
#     paths parting by round-off from iteration 10).
#   The totals (Newton, CG, builds) are reported either way.
# when sourced from gate.slurm, $0 is Slurm's spool copy of the batch script (read-only dir): use the caller's HERE
HERE="${HERE:-$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)}"
V="$HERE/verdict.txt"
declare -F lga_check_config >/dev/null || source "$WORK/lgpsf-antarctica/results_h1exp/common/env.sh"
L="$HERE/gate_n4.log"
REASONS=()
grep -q "Done optimizing" "$L" 2>/dev/null || REASONS+=("no 'Done optimizing' in gate_n4.log")
grep -q "\[NEWTON\] status: CONVERGED" "$L" 2>/dev/null || REASONS+=("no '[NEWTON] status: CONVERGED': $(grep -h '\[NEWTON\] status' "$L" 2>/dev/null | head -1)")
LGA_CONFIG_EXTRA="${LGA_CONFIG_EXTRA:-} rebuild-clock=1" lga_check_config "$L" 1e-2 1 > "$HERE/config_check.txt" 2>&1 \
  || REASONS+=("[CONFIG] / delta_eff check failed (config_check.txt)")
rc=$(grep -m1 "LGH-PRIOR\] R-consistency rel diff" "$L" 2>/dev/null | sed 's/.*rel diff = \([^ ]*\).*/\1/')
awk -v r="$rc" 'BEGIN{exit !(r != "" && r+0 < 1e-12)}' || REASONS+=("R-consistency '$rc' not < 1e-12")
grep -q "\[LGH-LADDER\] the a-priori guess is centred at the caller's centres (lgh_fit_set_prior_center); k0 10, step 15, k_max 100, table ladder" "$L" 2>/dev/null \
  || REASONS+=("no [LGH-LADDER] banner 'k0 10, step 15, k_max 100, table ladder'")
grep -q "copies per node" "$L" 2>/dev/null || REASONS+=("no '[LGH-PRIOR-CHOL] ... copies per node' line (the shared prior factor)")
# the reference
REF="$HERE/gate_n4_tagK.log"; REFNAME="the first tag K gate's run"; TOL="${LGA_GATE_COST_TOL:-1e-6}"; SAME=1
if [ ! -f "$REF" ]; then REF="$HERE/gate_laptop_n4.ref"; REFNAME="the laptop tag K run"; TOL="${LGA_GATE_COST_TOL:-1e-5}"; SAME=0; fi
final () { grep -h "Optimization cost functional" "$1" 2>/dev/null | tail -n 1 | awk '{print $NF}'; }
builds () { grep -o '\[REBUILD\] iter [0-9]*: built' "$1" 2>/dev/null | awk '{print $3}' | tr -d ':' | tr '\n' ' '; }
newton () { grep -c "Optimization iter" "$1" 2>/dev/null; }
kept () { grep -m1 -o 'PENCIL-GLRD\] iter 0: kept [0-9]*' "$1" 2>/dev/null | awk '{print $NF}'; }
cgtot () { grep -h '^\[ymir\] *|' "$1" 2>/dev/null | tail -n 1 | awk '{print $NF}'; }
if [ -f "$REF" ]; then
  fw=$(final "$REF"); fg=$(final "$L")
  awk -v a="$fw" -v b="$fg" -v t="$TOL" 'BEGIN{d=a-b; if (d<0) d=-d; exit !(a != "" && b != "" && d <= t * (a<0?-a:a))}' \
    || REASONS+=("final cost $fg differs from $REFNAME's $fw by more than $TOL relative")
  [ "$(builds "$L")" = "$(builds "$REF")" ] || REASONS+=("build iterations '$(builds "$L")' differ from $REFNAME's '$(builds "$REF")'")
  [ -n "$(kept "$REF")" ] && [ "$(kept "$L")" = "$(kept "$REF")" ] || REASONS+=("kept rank of the first build $(kept "$L") differs from $REFNAME's $(kept "$REF")")
  nw=$(newton "$REF"); ng=$(newton "$L")
  # the Newton count: within +-2 of the same machine's reference, OR of the laptop reference's -- n = 4 has two known paths,
  # 15 and 18 iterations to the same MAP with the same builds (they part by round-off near iteration 12; the tag K TACC gate
  # took 15, the laptop and the tag M TACC gate 18; Nick passed the tag M gate by hand on 2026-10-30 and asked for this rule)
  near () { awk -v a="$1" -v b="$2" 'BEGIN{d=a-b; if (d<0) d=-d; exit !(a != "" && d <= 2)}'; }
  nl=$( [ -f "$HERE/gate_laptop_n4.ref" ] && newton "$HERE/gate_laptop_n4.ref" )
  [ $SAME = 0 ] || near "$nw" "$ng" || near "$nl" "$ng" \
    || REASONS+=("Newton iterations $ng: more than 2 from $REFNAME's $nw and from the laptop reference's ${nl:-(none)}")
  CMP="against $REFNAME ($(basename "$REF"), cost tol $TOL): final $fg vs $fw; Newton $ng vs $nw (laptop ${nl:-?}); CG $(cgtot "$L") vs $(cgtot "$REF"); builds at '$(builds "$L")' vs '$(builds "$REF")'"
else
  REASONS+=("no reference (gate_n4_tagK.log or gate_laptop_n4.ref; git pull?)")
fi
stamp="job ${SLURM_JOB_ID:-none (re-evaluated by hand)} $(date -u +%Y-%m-%dT%H:%M:%SZ)"
# the binary the gate judged (env_check.txt's sha256 at the gate job's start): a Newton job compares it with its own
# (newton_run.sh) and refuses a PASS that was earned by another binary (review D14, 2026-10-11)
bsha=$(grep -m1 '^sha256: ' "$HERE/env_check.txt" 2>/dev/null | awk '{print $2}')
if [ ${#REASONS[@]} = 0 ]; then
  { echo "PASS $stamp"; echo "binary sha256 ${bsha:-unknown}"; echo "R-consistency $rc"; echo "${CMP:-}"; } > "$V"
else
  { echo "FAIL $stamp"; echo "binary sha256 ${bsha:-unknown}"; printf '%s\n' "${REASONS[@]}"; echo "${CMP:-}"; } > "$V"
fi
cat "$V"
