#!/bin/bash
# mkl_verdict.sh -- read-out of the newer-oneMKL arms (R11_rowfit/mkl_ab.sh) against the 2024.0 control.  Run on the laptop after
# common/sync.sh R11_rowfit/g1e-3_it77_mkl_probe_V4_mkl25.1 (and _mkl26.0; and the control R11_rowfit/g1e-3_it77_orth_probe_V4_nb64
# if it ran).  Prints, per directory: the MKL the job resolved (env_check.txt), the env check's verdict, the build's kept / lam_max,
# the [GLR-BASIS] maxima, the Gershgorin-free positivity witnesses, [GLR-DIAG]'s eigenvector lines, the CG exits and PC-WATCH
# negatives.  Criteria (fixed 2026-10-17): CLEAN = diag and off max <= 1e-11 AND no INDEFINITE_PC AND no NEGATIVE; DEFECT =
# diag or off max >= 1e-3 (the 2024.0 control's 2e-2).
HERE="$(cd "$(dirname "$0")" && pwd)"
for d in "$HERE"/g1e-3_it77_probe_V4_defl0 "$HERE"/g1e-3_it77_orth_probe_V4_nb64 "$HERE"/g1e-3_it77_mkl_probe_V4_mkl*; do
  [ -f "$d/run.log" ] || continue
  echo "=== $(basename "$d")"
  echo "  MKL: $(grep -m1 'libmkl_scalapack_lp64' "$d/env_check.txt" 2>/dev/null | sed 's/^ *//' | cut -c1-110)"
  echo "  env check: $(grep -m1 'env check OK\|ENV CHECK FAILED' "$d/env_check.txt" 2>/dev/null); $(grep -m1 'MKL override' "$d"/slurm_*.out 2>/dev/null | cut -c1-120)"
  grep -m1 'PENCIL-GLRD\] iter' "$d/run.log" | sed 's/^\[ymir\] /  /' | cut -c1-200
  um=$(grep -m1 'U^T U - I over' "$d/run.log" | sed 's/.*diag max \([0-9.e+-]*\) (col \([0-9]*\)) off max \([0-9.e+-]*\) (\([0-9,]*\)).*/diag \1 @\2, off \3 @\4/')
  echo "  [GLR-BASIS]: ${um:-MISSING}; $(grep -m1 'kept directions' "$d/run.log" | grep -o 'full min q(lam+c) [0-9.e+-]*\|min q1/r.r [0-9.e+-]*\|symmetry [0-9]* pairs max [0-9.e+-]*' | tr '\n' ';')"
  grep 'lam at the worst columns' "$d/run.log" | sed 's/^\[ymir\] /  /' | cut -c1-200
  grep 'GLR-DIAG\] pdsy' "$d/run.log" | sed 's/^\[ymir\] /  /' | cut -c1-220 | tail -3
  echo "  solves: $(grep 'opt solve: reason' "$d/run.log" | awk '{print $6"("$9")"}' | tr '\n' ' ')"
  echo "  PC-WATCH: $(grep -c 'PC-WATCH' "$d/run.log") applies, $(grep -c 'NEGATIVE' "$d/run.log") NEGATIVE; INDEFINITE_PC $(grep -c 'DIVERGED_INDEFINITE_PC' "$d/run.log")"
  dm=$(printf '%s' "$um" | awk '{print $2}'); om=$(printf '%s' "$um" | awk '{print $5}' | tr -d ',')
  if [ -n "$dm" ]; then awk -v a="$dm" -v b="$om" -v ipc="$(grep -c 'DIVERGED_INDEFINITE_PC' "$d/run.log")" -v neg="$(grep -c NEGATIVE "$d/run.log")" \
    'BEGIN{ if (a <= 1e-11 && b <= 1e-11 && ipc == 0 && neg == 0) print "  VERDICT: CLEAN (basis orthonormal, no flag)"; else if (a >= 1e-3 || b >= 1e-3) print "  VERDICT: DEFECT (the 2024.0 picture)"; else print "  VERDICT: in between -- read the lines" }'; fi
done
