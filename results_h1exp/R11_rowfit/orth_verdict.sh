#!/bin/bash
# orth_verdict.sh -- read out orth_ab.sh (2026-10-16): which factor of the kept basis U = Q V carries the defect, and does the
# ScaLAPACK layout matter?  Thresholds (fixed before the runs; a clean factor is ~1e-14 at these sizes on the laptop):
#   Q DEFECTIVE  if any [GLR-DIAG] bcgs2 line has an own-block diag / off or a cross value >= 1e-10 (the line names the call:
#                build-power / build-final / ext-power / ext-border, its column range and its CholQR jitter count)
#   V DEFECTIVE  if any [GLR-DIAG] pdsyevd (or pdsyev / elpa1 / elpa2: the eigensolver arms, 2026-10-18) line has max |v^T v - 1| or
#                |V^T V x - x| / |x| >= 1e-10
#   U            the [GLR-BASIS] maxima (the production run's probe: 2e-2), and the eigenvalues at the worst columns
#   SYMPTOM      INDEFINITE_PC exits and NEGATIVE [PC-WATCH] lines; the solves' rtol ("New cg rtol") should be ~2e-2
# nb 64 against nb 32: a V defect that goes away at nb 32 points at the layout (ranks owning no block of T).
#   bash R11_rowfit/orth_verdict.sh [run_dir ...]      (default: R11_rowfit/g1e-3_it77_orth_probe_V4_nb64_cap0.02 and _nb32_cap0.02;
#                                                       2026-10-19: any run directories, e.g. the ELPA arm's g1e-3_it77_elpa_probe_V4_nb64_cap0.02_eig2)
HERE="$(cd "$(dirname "$0")" && pwd)"
[ $# -gt 0 ] || set -- "$HERE/g1e-3_it77_orth_probe_V4_nb64_cap0.02" "$HERE/g1e-3_it77_orth_probe_V4_nb32_cap0.02"
for D in "$@"; do
  L="$D/run.log"
  echo "================ $(basename "$D"): $L"
  [ -f "$L" ] || { echo "  (missing)"; continue; }
  grep -m1 "Forcing gradient norm reference" "$L" | sed 's/^\[ymir\] /  /'
  grep "New cg rtol" "$L" | head -3 | sed 's/^\[ymir\] /  /'
  echo "  -- [GLR-DIAG] bcgs2 (per call):"
  grep "\[GLR-DIAG\] bcgs2" "$L" | sed -E 's/^.*\[GLR-DIAG\] bcgs2 /    /' | cut -c1-210
  echo "  -- [GLR-DIAG] eigensolver (pdsyevd / pdsyev / elpa1 / elpa2):"
  grep -E "\[GLR-DIAG\] (pdsyevd|pdsyev|elpa1|elpa2) " "$L" | sed -E 's/^.*\[GLR-DIAG\] /    /' | cut -c1-210
  echo "  -- builds / basis checks / solves:"
  grep "\[PENCIL-GLRD\] iter\|\[GLR-BASIS\]\|\[KSP\] opt solve" "$L" | sed -E 's/ t_engine.*//; s/^\[ymir\] /    /' | cut -c1-230
  echo "  -- PC-WATCH: $(grep -c '\[PC-WATCH\]' "$L") applies, $(grep -c 'PC-WATCH.*NEGATIVE' "$L") NEGATIVE"
  nb="$(basename "$D" | grep -o "nb[0-9]*" | head -1 | tr -d nb)"; awk -v nb="$nb" '
    function num(s, key,   i) { i = index(s, key); if (!i) return -1; return substr(s, i + length(key)) + 0 }
    /\[GLR-DIAG\] bcgs2/ {
      n_b++
      d = num($0, "own block diag "); o = num($0, " off "); c = num($0, "the columns before ")
      if (d > qd) qd = d; if (o > qo) qo = o; if (c > qc) qc = c
      if (match($0, /pass 1\/2\) [0-9]+\/[0-9]+ [0-9]+\/[0-9]+/)) { split(substr($0, RSTART + 10, RLENGTH - 10), a, /[\/ ]/); jit += a[1] + a[2] + a[3] + a[4] }
      if (d >= 1e-10 || o >= 1e-10 || c >= 1e-10) { qbad++; if (qbad <= 3) qwhere = qwhere " | " substr($0, index($0, "bcgs2"), 60) }
    }
    /\[GLR-DIAG\] (pdsyevd|pdsyev|elpa1|elpa2) / {
      n_v++
      vn = num($0, "max |v^T v - 1| "); vx = num($0, "|x|_inf max ")
      if (vn > vnm) vnm = vn; if (vx > vxm) vxm = vx
      if (vn >= 1e-10 || vx >= 1e-10) vbad++
    }
    /\[GLR-BASIS\].*U\^T U - I over/ { u = num($0, "diag max "); uo = num($0, "off max "); if (u > um) um = u; if (uo > uom) uom = uo }
    /DIVERGED_INDEFINITE_PC/ { ipc++ }
    /\[PC-WATCH\].*NEGATIVE/ { neg++ }
    END {
      printf "  == Q: %d BCGS2 calls, own block diag max %.2e off max %.2e, vs the columns before max %.2e, jitter events %d -> %s%s\n", n_b, qd, qo, qc, jit, qbad ? "Q DEFECTIVE" : "Q clean", qwhere
      printf "  == V: %d eigensolver calls, max |v^T v - 1| %.2e, |V^T V x - x| / |x| %.2e -> %s\n", n_v, vnm, vxm, vbad ? "V DEFECTIVE" : "V clean"
      printf "  == U ([GLR-BASIS]): diag max %.2e off max %.2e | SYMPTOM: INDEFINITE_PC %d, NEGATIVE %d\n", um, uom, ipc, neg
    }' "$L"
done
echo "(compare the two arms: a V defect present at nb 64 and absent at nb 32 points at ranks owning no block of T)"
