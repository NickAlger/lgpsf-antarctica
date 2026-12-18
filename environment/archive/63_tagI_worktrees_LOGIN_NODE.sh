#!/bin/bash
# 63_tagI_worktrees_LOGIN_NODE.sh -- TAG I (paper-det-I, 2026-10-12: tag H + the GLR memory redesign of
# lgpsf-antarctica/GLR-MEMORY-REDESIGN.md -- the fixed sketch ladder, the prior's CHOLMOD factor shared per socket, the old
# GLR freed at the start of a rebuild, a failed build a hard error, NaN guards, the [MEM] line) checkouts on Stampede3.
# LOGIN NODE (git only, no compiles).  Nick runs it; paste the output back.
#
# lgpsf and ellipsoid_tree are unchanged since tag H (the same commits, re-tagged); ymir and lgpsf-hessian carry the new
# code.  Each gets its own -I worktree (environment/TWO-CHECKOUTS.md):
#   paper-det-I:  ymir-uqice 6e9a2363 (branch h1exp), lgpsf fef583e, lgpsf-hessian ae94a7f, ellipsoid_tree b96414c
# The ymir tag is pushed by Nick (Bitbucket); the three public repos' tags are on GitHub.  Every option the tag adds has the
# paper's value as its default; the configuration is results_h1exp/common/flags.sh FLAGS_PENCIL, checked in every job's
# [CONFIG] line (pencil-qc-fail=1 glr-fixed-ladder=1 pencil-chol-shared=2 since tag I).
set -e
TAG=paper-det-I
# idempotent (review D14): a worktree that exists is kept, so a rerun after a partial failure continues; ellipsoid_tree gets a
# pinned -H worktree too (the main clone is unpinned and the manifest / build read the -H tree: env.sh ELLIPSOID_REPO)
wt () { [ -d "$2" ] || git worktree add "$2" "$TAG"; }
cd "$WORK/ymir-uqice"     && git fetch origin --tags && wt ymir "$WORK/ymir-uqice-I"
cd "$WORK/ymir-uqice-I"   && git submodule update --init --recursive   # sc and p4est
cd "$WORK/lgpsf"          && git fetch origin --tags && wt lgpsf "$WORK/lgpsf-I"
cd "$WORK/lgpsf-hessian"  && git fetch origin --tags && wt lgh "$WORK/lgpsf-hessian-I"
cd "$WORK/ellipsoid_tree" && git fetch origin --tags && wt et "$WORK/ellipsoid_tree-I"

echo "=== check (expect 6e9a2363 / fef583e / ae94a7f / b96414c, each tagged $TAG)"
for d in ymir-uqice-I lgpsf-I lgpsf-hessian-I ellipsoid_tree-I; do
  printf "%-18s %s  tags: %s\n" "$d" "$(git -C "$WORK/$d" rev-parse --short=8 HEAD)" \
    "$(git -C "$WORK/$d" tag --points-at HEAD | tr '\n' ' ')"
done
cd "$WORK/lgpsf-antarctica" && git pull || echo "WARNING: git pull of lgpsf-antarctica failed -- pull by hand before the build"
