#!/usr/bin/env bash
# check_repro.sh — extract a canonical fingerprint from an antarctica_brlr / ant_map_solve run
# log, so a refactor can be checked against a golden baseline.
#
# Kept outside ymir by design: it may reference ymir, but nothing in
# example/antarctica may reference this file. The *expected numbers* it checks are duplicated
# as plain text in example/antarctica/REPRODUCING.md, which stays self-contained.
#
#   ./check_repro.sh print   <run.log>               # emit the fingerprint
#   ./check_repro.sh compare <golden.fp>  <run.log>  # semantic gate: fingerprint diff
#   ./check_repro.sh strict  <golden.log> <run.log>  # bug detector: full-log diff
#
# Exit 0 = match, 1 = mismatch, 2 = usage/parse error.
#
# MEASURED 2026-08-25: a clean rebuild of the same source reproduces the archived reference run
# BITWISE — every printed number identical; the only diffs are ASLR stack addresses in the
# benign ymir_finalize "Memory balance" backtrace, plus timings. CFLAGS here are `-g -O2 -Wall`
# with no -march (so SSE2, no FMA) and no -ffast-math, which is why. Use `strict` during the
# refactor: a single changed digit after a pure code move means something structural changed
# (an #ifdef flipped, a stale object, a `static` dropped that GCC was folding a constant
# through) and you want to know. `compare` stays the acceptance gate.
#
# The fingerprint deliberately excludes timings (t_engine, wall clock) and anything else that
# varies run to run on the same code. It captures: forcing mode, the pencil build schedule and
# kept-mode counts, the prior wrapper self-check, every Newton row's cost/misfit/reg, the
# solver totals, and the problem size.

set -uo pipefail

usage () { sed -n '2,17p' "$0" >&2; exit 2; }

# A run in progress looks exactly like a run that diverged: the fingerprint is simply missing
# its later rows.  Refuse to compare one rather than reporting a spurious mismatch.
require_complete () {
  local log="$1"
  if ! grep -q 'Done optimizing' "$log" 2>/dev/null; then
    echo "check_repro: '$(basename "$log")' is INCOMPLETE -- no 'Done optimizing' line." >&2
    echo "             It is still running, or it died.  Last Newton iteration reached:" >&2
    grep -oE '^\[ymir\] Optimization iter [0-9]+' "$log" 2>/dev/null | tail -1 | sed 's/^/             /' >&2
    echo "             Refusing to compare a partial log." >&2
    exit 2
  fi
}

fingerprint () {
  local log="$1"
  [ -r "$log" ] || { echo "check_repro: cannot read '$log'" >&2; exit 2; }

  echo "# fingerprint of $(basename "$log")"

  # --- problem size (guards against the mesh-drift trap: 2457 -> 10371, 1504 -> 6557) ---
  grep -hoE 'beta dofs: [0-9]+'  "$log" | tail -1 | sed 's/^/size  /'
  grep -hoE 'state dofs: [0-9]+' "$log" | tail -1 | sed 's/^/size  /'

  # --- forcing rule ---
  grep -hoE '\[FORCING\] mode [0-9]+ \([a-z]+\), expa [0-9.]+' "$log" | head -1 | sed 's/^/forcing  /'

  # --- pencil build schedule: which Newton iteration, which stage, which QC target ---
  grep -hoE '\[PHASE\] iter [0-9]+: strategy stage-[0-9]+ ladder build \(k0=[0-9]+, target QC [0-9.]+, full_hessian=[0-9]\)' \
      "$log" | sed 's/^/build  /'

  # --- engine result per build: kept rank out of ell, and the spectrum edges.
  #     Timings (t_engine/F/dense) are stripped: they are machine-dependent. ---
  grep -hoE '\[PENCIL-GLR[A-Z]*\] iter [0-9]+: kept [0-9]+ / ell [0-9]+ \(q=[0-9]+, cut [0-9.]+\) \|lam\|max [0-9.eE+-]+ next [0-9.eE+-]+ raw \[[^]]*\] neg [0-9]+' \
      "$log" | sed 's/^/engine  /'

  # --- prior wrapper self-check (must be exactly 1/reg-alpha with zero residual) ---
  grep -hoE '\[LGH-PRIOR\] self-check: wrapper scale s = [0-9.eE+-]+, rel resid = [0-9.eE+-]+' \
      "$log" | head -1 | sed 's/^/prior  /'

  # --- B-prime / Z-solve mode ---
  grep -hoE '\[ZSOLVE-BPRIME\][^|]*tile [0-9]+' "$log" | head -1 | sed 's/^/zsolve  /'

  # --- the per-iteration table: iteration index + cost/misfit/reg/grad.
  #     Krylov counts are kept too; they are deterministic for a fixed build. ---
  awk '
    /^\[ymir\][ ]+[0-9]+ \|/ {
      line = $0
      sub(/^\[ymir\][ ]+/, "", line)
      n = split(line, f, /\|/)
      it = f[1]; gsub(/ /, "", it)
      costs = f[5]; gsub(/^[ ]+|[ ]+$/, "", costs); gsub(/[ ]+/, " ", costs)
      tot   = f[6]; gsub(/^[ ]+|[ ]+$/, "", tot);   gsub(/[ ]+/, " ", tot)
      if (costs != "") printf "iter  %-3s %s | %s\n", it, costs, tot
    }
  ' "$log"

  # --- solver totals row (the "| 110 24704 227" line under the table rule) ---
  awk '/^\[ymir\][ ]+\| [0-9]/ { line=$0; sub(/^\[ymir\][ ]+\| /, "", line); gsub(/[ ]+/, " ", line);
                                  printf "totals  %s\n", line }' "$log"

  # --- final reported cost ---
  grep -hoE 'cost functional: [0-9.eE+-]+ \(misfit [0-9.eE+-]+, regul\. [0-9.eE+-]+\)' \
      "$log" | tail -1 | sed 's/^/final  /'
}

case "${1:-}" in
  print)
    [ $# -eq 2 ] || usage
    fingerprint "$2"
    ;;
  compare)
    [ $# -eq 3 ] || usage
    golden="$2"; run="$3"
    [ -r "$golden" ] || { echo "check_repro: cannot read golden '$golden'" >&2; exit 2; }
    require_complete "$run"
    tmp=$(mktemp)
    trap 'rm -f "$tmp"' EXIT
    fingerprint "$run" > "$tmp"
    # ignore the leading "# fingerprint of <name>" line: the filenames differ by construction
    if diff -u <(tail -n +2 "$golden") <(tail -n +2 "$tmp") > /dev/null; then
      echo "REPRO OK  — $(basename "$run") matches $(basename "$golden")"
      exit 0
    else
      echo "REPRO MISMATCH — $(basename "$run") vs $(basename "$golden")"
      echo
      diff -u <(tail -n +2 "$golden") <(tail -n +2 "$tmp") | sed '1,2d'
      exit 1
    fi
    ;;
  strict)
    # Full-log comparison. Filters exactly two classes of legitimate variation:
    #   - timings (t_engine / F / dense / elapsed / wall clock)
    #   - ASLR: stack addresses and load offsets in the libsc abort backtrace
    # Everything else, including every printed digit, must match.
    [ $# -eq 3 ] || usage
    golden="$2"; run="$3"
    for f in "$golden" "$run"; do
      [ -r "$f" ] || { echo "check_repro: cannot read '$f'" >&2; exit 2; }
    done
    require_complete "$run"
    scrub () {
      # [INVOCATION] is the self-documenting run header added in Phase 1c.  It is metadata,
      # not a result: it carries absolute paths and the binary name, both of which legitimately
      # differ between machines and across the Phase-11 rename.  Dropping it keeps goldens
      # captured before the header comparable with runs after it.
      sed -E -e '/\[INVOCATION\]/d' \
             -e 's/\[libsc [0-9]+\] Stack [0-9]+:.*/[libsc] Stack <scrubbed>/' \
             -e 's/0x[0-9a-f]{6,}/0xADDR/g' \
             -e 's/t_engine [0-9.]+s/t_engine <t>/g' \
             -e 's/\(F [0-9.]+s dense [0-9.]+s\)/(F <t> dense <t>)/g' \
             -e 's/[0-9]+\.[0-9]+ ?(s|sec|seconds)\b/<t>/g' \
             -e 's/t=[0-9.]+\/[0-9.]+\//t=<t>\/<t>\//g' "$1"
    }
    if diff -u <(scrub "$golden") <(scrub "$run") > /dev/null; then
      echo "STRICT OK  — $(basename "$run") is bitwise-identical to $(basename "$golden")"
      echo "             (timings and ASLR addresses excluded; every printed number matches)"
      exit 0
    else
      n=$(diff <(scrub "$golden") <(scrub "$run") | grep -c '^[<>]')
      echo "STRICT DIFF — $n differing lines between $(basename "$run") and $(basename "$golden")"
      echo
      diff -u <(scrub "$golden") <(scrub "$run") | sed '1,2d' | head -60
      exit 1
    fi
    ;;
  *) usage ;;
esac
