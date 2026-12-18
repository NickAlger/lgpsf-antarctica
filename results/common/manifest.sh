# manifest.sh -- write_manifest <run_dir> <nodes> <ranks> <walltime> "<command line>"
# Called by run.sh at submit time (on the login node).  Records the commits AND tags of
# the four repos, the binary's sha256, the inputs' checksums, and the command.  The job id
# is appended by submit.sh; the [INVOCATION] line is in the log itself.  MANIFEST_NOTES
# (optional array): free-text lines, e.g. the probe seed.
write_manifest () {
  local dir="$1" nodes="$2" ranks="$3" wall="$4" cmd="$5" m="$1/manifest.md"
  {
    echo "# manifest: $(basename "$dir")"
    echo; echo "written $(date -u +%Y-%m-%dT%H:%M:%SZ) on $(hostname) by $USER"
    echo; echo "| repo | commit | tag |"; echo "|---|---|---|"
    for r in ymir-uqice lgpsf lgpsf-hessian ellipsoid_tree lgpsf-antarctica; do
      local d="$WORK/$r"; [ "$r" = ymir-uqice ] && d="$YMIR_REPO"; [ "$r" = lgpsf-hessian ] && d="$LGH_REPO"   # the checkouts the binary was built from
      [ -e "$d/.git" ] || { echo "| $r | (not found at $d) | |"; continue; }
      echo "| $r | $(git -C "$d" rev-parse --short=12 HEAD) $([ -n "$(git -C "$d" status --porcelain)" ] && echo '+DIRTY') | $(git -C "$d" describe --tags --exact-match 2>/dev/null || echo '-') |"
    done
    echo; echo "binary: $BIN"; echo "sha256: $(sha256sum "$BIN" | cut -c1-64)"
    echo; echo "nodes $nodes, ranks $ranks, walltime $wall"
    echo; echo "inputs:"
    for f in "${MANIFEST_INPUTS[@]}"; do [ -f "$f" ] && echo "- $(sha256sum "$f" | cut -c1-16)  $f"; done
    if [ "${#MANIFEST_NOTES[@]}" -gt 0 ]; then echo; echo "notes:"; for n in "${MANIFEST_NOTES[@]}"; do echo "- $n"; done; fi
    echo; echo "command:"; echo; echo '```'; echo "$cmd"; echo '```'
  } > "$m"
  echo "manifest: $m"
}
