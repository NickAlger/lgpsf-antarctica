#!/bin/bash
# 80_tagL_worktrees_LOGIN_NODE.sh -- TAG L (paper-det-L, 2026-10-26): tag K plus ONE ymir change, REG preconditioning by the
# exact CHOLMOD factor (--reg-solve 1, ymir h1exp 7deedebc; dev/CAMPAIGN-PLAN-2026-10-10.md D18).  lgpsf-hessian, lgpsf and
# ellipsoid_tree are unchanged: paper-det-L is the same commit as paper-det-K on each, so their tag K trees (lgpsf-hessian-tagK,
# lgpsf-I, ellipsoid_tree-I) are reused and verified.  LOGIN NODE (git only).  Then 81 (the build, idev).  lgpsf-hessian's
# tests (79) are not rerun: the library did not change.
set -e
TAG=paper-det-L
# idempotent, and VERIFYING: an existing directory must already be at the tag.  (2026-10-20: the first version skipped any
# existing directory, and ymir-uqice-K / lgpsf-hessian-K already existed from environment/68 at diag-basis-K -- the build
# and the tests then ran on the old diagnostic trees; hence the -tagK names and this check.)
wt () {
  if [ -d "$2" ]; then
    [ "$(git -C "$2" rev-parse HEAD)" = "$(git rev-parse "$TAG^{commit}")" ] \
      || { echo "ERROR: $2 exists but is NOT at $TAG ($(git -C "$2" rev-parse --short=8 HEAD); $(git -C "$2" tag --points-at HEAD | tr '\n' ' ')) -- remove it (git worktree remove) or pick another name" >&2; exit 1; }
    echo "$2: already at $TAG"
  else git worktree add "$2" "$TAG"; fi
}
cd "$WORK/ymir-uqice"       && git fetch origin --tags && wt ymir "$WORK/ymir-uqice-tagL"
cd "$WORK/ymir-uqice-tagL"     && git submodule update --init --recursive   # sc and p4est
cd "$WORK/lgpsf-hessian"    && git fetch origin --tags && wt lgh "$WORK/lgpsf-hessian-tagK"
# lgpsf / ellipsoid_tree: the -I trees (made by tag I's script, now environment/archive/63) are at the commits tag L names;
# made here if absent, so a fresh machine needs only this script (2026-10-22)
for r in lgpsf ellipsoid_tree; do cd "$WORK/$r" && git fetch origin --tags && wt "$r" "$WORK/$r-I"; done
echo "=== check (expect ymir-uqice-tagL and lgpsf-hessian-tagK tagged $TAG (lgpsf-hessian: tag K's commit); lgpsf-I / ellipsoid_tree-I at the commits $TAG names on those repos)"
for d in ymir-uqice-tagL lgpsf-hessian-tagK lgpsf-I ellipsoid_tree-I; do
  printf "%-18s %s  tags: %s\n" "$d" "$(git -C "$WORK/$d" rev-parse --short=8 HEAD)" "$(git -C "$WORK/$d" tag --points-at HEAD | tr '\n' ' ')"
done
for r in lgpsf ellipsoid_tree; do
  [ "$(git -C "$WORK/$r" rev-parse "$TAG^{commit}")" = "$(git -C "$WORK/$r-I" rev-parse HEAD)" ] \
    && echo "$r: $TAG = the $r-I tree, reused" || { echo "ERROR: $r's $TAG is not the $r-I tree -- make a $r-K worktree" >&2; exit 1; }
done
ls "$WORK/elpa-install/lib/libelpa.so" >/dev/null || { echo "ERROR: no ELPA at \$WORK/elpa-install: run environment/74 first" >&2; exit 1; }
cd "$WORK/lgpsf-antarctica" && git pull || echo "WARNING: git pull of lgpsf-antarctica failed -- pull by hand before the build"
echo "next: idev -N 1 -n 48 -m 120; bash \$WORK/lgpsf-antarctica/environment/81_build_tagL_IDEV.sh 2>&1 | tee \$WORK/build_tagL.log"
