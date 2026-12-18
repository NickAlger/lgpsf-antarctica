#!/bin/bash
# sync.sh -- bring a run folder back from Stampede3 into this tree (run on the laptop).
# THE H1EXP COPY: syncs results_h1exp/ (the old copy syncs results/).
#   results_h1exp/common/sync.sh P0_albmap150/lg_g1e-2       logs, manifest, checks; no binaries
#   results_h1exp/common/sync.sh P0_albmap150                a whole run family
#   results_h1exp/common/sync.sh P0_albmap150/lg_g1e-2 --big also beta/ fitdump*/ apriori/ mesh/ and every .petsc
#   results_h1exp/common/sync.sh B1_sweep --map              logs + each run's FINAL bank only
#                                                            (beta/beta.petsc, 3 MB; not the per-iteration banks)
# Assumes an ssh alias `stampede3` and the same tree at $WORK/lgpsf-antarctica/results_h1exp/.
# The remote root is resolved ONCE over ssh: rsync hands the remote path to the remote
# shell quoted, so a literal $WORK in it is never expanded (and the login shell's cwd is
# $WORK, which is how the path came out doubled, 2026-09-20).  Override: LGA_H1EXP_REMOTE_ROOT.
set -e
big=0; map=0; args=()
for a in "$@"; do case "$a" in --big) big=1;; --map) map=1;; *) args+=("$a");; esac; done   # options in either position
run="${args[0]:?run folder, e.g. A1_smoke_lgpsf/g1e-2}"
here="$(cd "$(dirname "$0")/.." && pwd)"
ex=(--exclude beta --exclude 'fitdump*' --exclude apriori --exclude mesh --exclude '*.petsc' --exclude '*.petsc.info')   # mesh: the per-rank basal element dumps (I7 BASAL_MESH=1; >1 GB on albmap_40)
# --map: rsync takes the first rule that matches, so the final bank is let through before beta/'s other
# files (the per-iteration banks) and every other .petsc file are shut out
[ $map = 1 ] && ex=(--include 'beta/beta.petsc' --include 'beta/beta.petsc.info' --exclude 'beta/*' --exclude 'fitdump*' --exclude apriori --exclude mesh --exclude '*.petsc' --exclude '*.petsc.info')
[ $big = 1 ] && ex=()
# its OWN override variable (2026-09-26): LGA_REMOTE_ROOT belongs to results/common/sync.sh and,
# left exported in a shell, silently pointed this copy at results/ instead of results_h1exp/
[ -n "${LGA_REMOTE_ROOT:-}" ] && echo "note: LGA_REMOTE_ROOT (the results/ sync's override) is ignored here; use LGA_H1EXP_REMOTE_ROOT" >&2
root="${LGA_H1EXP_REMOTE_ROOT:-}"
if [ -z "$root" ]; then
  w="$(ssh stampede3 'echo "$WORK"' 2>/dev/null | tail -1)"
  [ -n "$w" ] || { echo "could not read \$WORK on stampede3; set LGA_H1EXP_REMOTE_ROOT" >&2; exit 1; }
  root="$w/lgpsf-antarctica/results_h1exp"
fi
mkdir -p "$here/$run"
rsync -av "${ex[@]}" "stampede3:$root/$run/" "$here/$run/"
