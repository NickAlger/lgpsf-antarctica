#!/bin/bash
# sync.sh -- bring a run folder back from Stampede3 into this tree (run on the laptop).
#   results/common/sync.sh R1_newton_sfn/rep1            logs, manifest, derived; no binaries
#   results/common/sync.sh R1_newton_sfn                 a whole run (every rep / seg / rung)
#   results/common/sync.sh R1_newton_sfn/rep1 --big      also beta/ fitdump*/ apriori/
# Assumes an ssh alias `stampede3` and the same tree at $WORK/lgpsf-antarctica/results/.
# The remote root is resolved ONCE over ssh: rsync hands the remote path to the remote
# shell quoted, so a literal $WORK in it is never expanded (and the login shell's cwd is
# $WORK, which is how the path came out doubled, 2026-09-20).  Override: LGA_REMOTE_ROOT.
set -e
run="${1:?run folder, e.g. R1_newton_sfn/rep1}"; shift || true
here="$(cd "$(dirname "$0")/.." && pwd)"
ex=(--exclude beta --exclude 'fitdump*' --exclude apriori --exclude '*.petsc' --exclude '*.petsc.info')
[ "$1" = "--big" ] && ex=()
root="${LGA_REMOTE_ROOT:-}"
if [ -z "$root" ]; then
  w="$(ssh stampede3 'echo "$WORK"' 2>/dev/null | tail -1)"
  [ -n "$w" ] || { echo "could not read \$WORK on stampede3; set LGA_REMOTE_ROOT" >&2; exit 1; }
  root="$w/lgpsf-antarctica/results"
fi
mkdir -p "$here/$run"
rsync -av "${ex[@]}" "stampede3:$root/$run/" "$here/$run/"
