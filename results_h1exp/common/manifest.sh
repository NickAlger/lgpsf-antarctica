# manifest.sh -- write_manifest <run_dir> <nodes> <ranks> <walltime> "<command line>"
# Called by run.sh at submit time (on the login node).  Records the commits AND tags of
# the four repos, the binary's sha256, the inputs' checksums, and the command.  The job id
# is appended by submit.sh; the [INVOCATION] line is in the log itself.  MANIFEST_NOTES
# (optional array): free-text lines, e.g. the probe seed.
# THE H1EXP COPY: also records the configuration, the friction law and gamma
# (MANIFEST_GAMMA, required; newton_job sets it) as the machine-read fields
#   configuration: h1exp
#   law: exp                 (tools/beta_law.py reads it; figures take the law from here)
#   gamma: <value>
# and points at the in-job env_check.txt (the binary's sha256 at job START, libcholmod, BLAS,
# SuiteSparse module) and config_check.txt (the [CONFIG] / delta_eff check).
write_manifest () {
  local dir="$1" nodes="$2" ranks="$3" wall="$4" cmd="$5" m="$1/manifest.md"
  : "${MANIFEST_GAMMA:?write_manifest: MANIFEST_GAMMA (the H1 weight) is not set}"
  {
    echo "# manifest: $(basename "$dir")"
    echo; echo "written $(date -u +%Y-%m-%dT%H:%M:%SZ) on $(hostname) by $USER"
    echo; echo "configuration: $LGA_CONFIG"; echo "law: $LGA_LAW"; echo "gamma: $MANIFEST_GAMMA"
    echo; echo "| repo | commit | tag |"; echo "|---|---|---|"
    for r in ymir-uqice lgpsf lgpsf-hessian ellipsoid_tree lgpsf-antarctica; do
      # the checkouts the binary was built from.  lgpsf too since 2026-10-05: until then this row read
      # $WORK/lgpsf (the main clone, still at tag F) while the build compiled against $WORK/lgpsf-G, so
      # the wave B manifests list lgpsf at 9be5af7 / paper-det-F for a binary built from tag G.
      local d="$WORK/$r"; [ "$r" = ymir-uqice ] && d="$YMIR_REPO"; [ "$r" = lgpsf-hessian ] && d="$LGH_REPO"; [ "$r" = lgpsf ] && d="${LGPSF_REPO:-$d}"
      [ "$r" = ellipsoid_tree ] && { d="${ELLIPSOID_REPO:-$d}"; [ -e "$d/.git" ] || d="$WORK/$r"; }   # the -H worktree since tag H; the main clone before
      [ -e "$d/.git" ] || { echo "| $r | (not found at $d) | |"; continue; }
      # +DIRTY = a tracked file differs from the commit; +untracked = only files git does not track (a build
      # directory inside the checkout, run outputs).  One marker for both hid which it was.
      local mark=""
      [ -n "$(git -C "$d" status --porcelain --untracked-files=no)" ] && mark="+DIRTY"
      [ -z "$mark" ] && [ -n "$(git -C "$d" status --porcelain)" ] && mark="+untracked"
      echo "| $r | $(git -C "$d" rev-parse --short=12 HEAD) $mark | $(git -C "$d" describe --tags --exact-match 2>/dev/null || echo '-') |"
    done
    echo; echo "binary: $BIN"; echo "sha256 (submit time): $(sha256sum "$BIN" | cut -c1-64)"
    echo "in-job checks: env_check.txt (sha256 at job start, libcholmod, BLAS, SuiteSparse module), config_check.txt ([CONFIG], delta_eff)"
    echo; echo "nodes $nodes, ranks $ranks, walltime $wall"
    echo; echo "inputs:"
    for f in "${MANIFEST_INPUTS[@]}"; do [ -f "$f" ] && echo "- $(sha256sum "$f" | cut -c1-16)  $f"; done
    if [ "${#MANIFEST_NOTES[@]}" -gt 0 ]; then echo; echo "notes:"; for n in "${MANIFEST_NOTES[@]}"; do echo "- $n"; done; fi
    echo; echo "command:"; echo; echo '```'; echo "$cmd"; echo '```'
  } > "$m"
  echo "manifest: $m"
}
