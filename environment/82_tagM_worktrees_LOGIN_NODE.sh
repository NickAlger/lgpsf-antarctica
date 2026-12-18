#!/bin/bash
# 82_tagM_worktrees_LOGIN_NODE.sh -- TAG M (paper-det-M, 2026-10-28): tag L plus the OWN-COLUMN REPAIR (guard B of
# dev/BADROW-GUARD-2026-10-28.md): ymir h1exp 3310047d (--pencil-own-col-repair, default 1e4; [COST-FULL], 2026-10-29), lgpsf-hessian 20fa369
# (opts.own_col_repair), lgpsf ab835f5 (assemble_sparse's own-column threshold, the global median in dist_fit).
# ellipsoid_tree unchanged (paper-det-M = b96414c = the -I tree, reused).  New worktrees: ymir-uqice-tagM, lgpsf-hessian-tagM,
# lgpsf-tagM.  LOGIN NODE (git only).  Then 83 (the build, idev) and 84 (lgpsf-hessian's tests, idev).
set -e
TAG=paper-det-M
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
cd "$WORK/ymir-uqice"       && git fetch origin --tags && wt ymir "$WORK/ymir-uqice-tagM"
cd "$WORK/ymir-uqice-tagM"     && git submodule update --init --recursive   # sc and p4est
cd "$WORK/lgpsf-hessian"    && git fetch origin --tags && wt lgh "$WORK/lgpsf-hessian-tagM"
cd "$WORK/lgpsf"            && git fetch origin --tags && wt lgpsf "$WORK/lgpsf-tagM"
# ellipsoid_tree: unchanged since tag H; the -I tree is at the commit paper-det-M names (made here if absent)
cd "$WORK/ellipsoid_tree"   && git fetch origin --tags && wt et "$WORK/ellipsoid_tree-I"
echo "=== check (expect every tree tagged $TAG)"
for d in ymir-uqice-tagM lgpsf-hessian-tagM lgpsf-tagM ellipsoid_tree-I; do
  printf "%-18s %s  tags: %s\n" "$d" "$(git -C "$WORK/$d" rev-parse --short=8 HEAD)" "$(git -C "$WORK/$d" tag --points-at HEAD | tr '\n' ' ')"
done
ls "$WORK/elpa-install/lib/libelpa.so" >/dev/null || { echo "ERROR: no ELPA at \$WORK/elpa-install: run environment/74 first" >&2; exit 1; }
cd "$WORK/lgpsf-antarctica" && git pull || echo "WARNING: git pull of lgpsf-antarctica failed -- pull by hand before the build"
echo "next: idev -N 1 -n 48 -m 120; bash \$WORK/lgpsf-antarctica/environment/83_build_tagM_IDEV.sh 2>&1 | tee \$WORK/build_tagM.log; then 84_ctest_tagM_IDEV.sh in the same session"
