#!/bin/bash
# defl_verdict.sh -- read out the extension fix's A/B (defl_ab.sh; 2026-10-15).  Criteria fixed BEFORE the runs:
#
# DIAGNOSIS CONFIRMED by arm defl0 (tags G-J's extension) when
#   D1  the old x new block of Q^T Q ("ext") at the last rung (32k -> 48k) of some build is >= 1e-11 (laptop model: 2.3e-9;
#       a clean orthogonalization gives ~1e-15), and
#   D2  [GLR-BASIS] of that build: U^T U - I over the stiffest 8 kept columns >= 1e-9, or a kept-direction form
#       q (lam + c) off 1 by > 1e-3, or NOT POSITIVE, and
#   D3  the symptom: a DIVERGED_INDEFINITE_PC exit or a NEGATIVE [PC-WATCH] line (the production run showed it on nearly every
#       solve from build 5 on; 4 solves here, so its absence alone does not refute D1-D2).
# FIX CONFIRMED by arm defl1 when
#   F1  ext <= 1e-13 at every rung of every build,
#   F2  [GLR-BASIS]: U^T U - I off max <= 1e-11, every kept-direction form within 1e-4 of 1 (a clean build already deviates by
#       ~eps lam_max / c through the cancellation: 3e-8 at lam_max 5.9e8 on the ninth mesh), no NOT POSITIVE,
#   F3  no DIVERGED_INDEFINITE_PC and no NEGATIVE [PC-WATCH] line, and
#   F4  no loss of quality: per build, kept at 48k and lam_max within 5% of defl0's; CG iterations per solve comparable.
# REFUTED if defl0 shows ext at roundoff (<= 1e-13) and a clean [GLR-BASIS] yet INDEFINITE_PC / NEGATIVE: the mechanism is
# elsewhere.  The numbers are printed; the verdict lines are a guide, the judgement is Nick's.
#   bash R11_rowfit/defl_verdict.sh [run_dir_prefix]      (default R11_rowfit/g1e-3_it77_probe_V4)
HERE="$(cd "$(dirname "$0")" && pwd)"
P="${1:-$HERE/g1e-3_it77_probe_V4}"
for a in 0 1; do
  L="${P}_defl$a/run.log"
  echo "================ arm defl$a: $L"
  [ -f "$L" ] || { echo "  (missing)"; continue; }
  grep -o "glr-extend-deflate=[01]" "$L" | head -1 | sed 's/^/  [CONFIG] /'
  echo "  -- ladder steps (kept, ext = max |Q_old^T Q_new| after the rung):"
  grep "\[PENCIL-GLRD-ADAPT\] iter [0-9]* step" "$L" | sed -E 's/.*iter ([0-9]+) step ([0-9]+): ell ([0-9]+) kept ([0-9]+).*t_dense [0-9.]+s(.*)/    iter \1 step \2: ell \3 kept \4\5/'
  echo "  -- builds:"; grep "\[PENCIL-GLRD\] iter" "$L" | sed -E 's/ t_engine.*//; s/^.*\[PENCIL-GLRD\]/   /'
  echo "  -- basis checks:"; grep "\[GLR-BASIS\]" "$L" | sed 's/^.*\[GLR-BASIS\]/   /'
  echo "  -- solves:"; grep "\[KSP\] opt solve: reason" "$L" | sed 's/^.*\[KSP\]/   /'
  echo "  -- PC-WATCH: $(grep -c '\[PC-WATCH\]' "$L") applies, $(grep -c 'NEGATIVE' "$L") NEGATIVE"
  awk -v arm=$a '
    /PENCIL-GLRD-ADAPT\] iter [0-9]+ step/ { if (match($0, /ext \|Q_old\^T Q_new\| [0-9.e+-]+/)) { k = split(substr($0, RSTART, RLENGTH), t, " "); v = t[k] + 0; if (v > ext) ext = v; n_ext++ } }
    /\[GLR-BASIS\].*stiffest-8 max/ { if (match($0, /off max [0-9.e+-]+/)) { v = substr($0, RSTART + 8, RLENGTH - 8) + 0; if (v > off) off = v }
                                      if (match($0, /stiffest-8 max [0-9.e+-]+/)) { v = substr($0, RSTART + 15, RLENGTH - 15) + 0; if (v > top) top = v } }
    /\[GLR-BASIS\].*kept directions/ { if (match($0, /full max [0-9.e+-]+/)) { v = substr($0, RSTART + 9, RLENGTH - 9) + 0; if (v > dev) dev = v }
                                       if ($0 ~ /NOT POSITIVE/) notpos++ }
    /DIVERGED_INDEFINITE_PC/ { ipc++ }
    /\[PC-WATCH\].*NEGATIVE/ { neg++ }
    END {
      printf "  == max ext %.3e (%d rungs) | U^T U - I off max %.3e, stiffest-8 %.3e | max |q(lam+c)-1| %.3e | NOT POSITIVE %d | INDEFINITE_PC %d | NEGATIVE %d\n", ext, n_ext, off, top, dev, notpos, ipc, neg
      if (arm == 0) {
        d1 = (ext >= 1e-11); d2 = (top >= 1e-9 || dev > 1e-3 || notpos > 0); d3 = (ipc + neg > 0)
        printf "  == D1 %s  D2 %s  D3 %s  -> diagnosis %s\n", d1 ? "yes" : "no", d2 ? "yes" : "no", d3 ? "yes" : "no",
               (d1 && d2) ? (d3 ? "CONFIRMED" : "CONFIRMED (mechanism; symptom not seen in these solves)") : ((ext <= 1e-13 && !d2 && d3) ? "REFUTED" : "NOT CONFIRMED")
      } else {
        f1 = (n_ext > 0 && ext <= 1e-13); f2 = (off <= 1e-11 && dev <= 1e-4 && notpos == 0); f3 = (ipc + neg == 0)
        printf "  == F1 %s  F2 %s  F3 %s  (F4: compare kept / lam_max / CG its above) -> fix %s\n", f1 ? "yes" : "no", f2 ? "yes" : "no", f3 ? "yes" : "no", (f1 && f2 && f3) ? "CONFIRMED" : "NOT CONFIRMED"
      }
    }' "$L"
done
