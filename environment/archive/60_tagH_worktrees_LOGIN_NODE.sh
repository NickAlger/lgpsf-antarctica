#!/bin/bash
# 60_tagH_worktrees_LOGIN_NODE.sh -- TAG H (paper-det-H, 2026-10-11: tag G + THE TABLE, the row fit of the paper; lgpsf
# LadderScope::Table, lgpsf-hessian ladder_table / k_step / lgh_fit_set_prior_center, ymir's --pencil-ladder-table and the
# other row-fit options in example/antarctica) checkouts on Stampede3.  LOGIN NODE (git only, no compiles).  Nick runs it;
# paste the output back.
#
# The same commits environment/56 checked out as the -R worktrees for R11 (the validation run), now under their paper tag
# and their own -H names, so that R11's -R trees can be removed later without touching the paper's binary
# (environment/TWO-CHECKOUTS.md):
#   paper-det-H:  ymir-uqice 8d0f2efd (branch h1exp), lgpsf fef583e, lgpsf-hessian 534f3b4, ellipsoid_tree b96414c (= tags A-G)
# The ymir tag is pushed by Nick (Bitbucket); the three public repos' tags are on GitHub.  Every option the tag adds is off
# by default: the paper's configuration is results_h1exp/common/flags.sh FLAGS_PENCIL, checked in every job's [CONFIG] line.
set -e
TAG=paper-det-H
# idempotent (review D14): a worktree that exists is kept, so a rerun after a partial failure continues; ellipsoid_tree gets a
# pinned -H worktree too (the main clone is unpinned and the manifest / build read the -H tree: env.sh ELLIPSOID_REPO)
wt () { [ -d "$2" ] || git worktree add "$2" "$TAG"; }
cd "$WORK/ymir-uqice"     && git fetch origin --tags && wt ymir "$WORK/ymir-uqice-H"
cd "$WORK/ymir-uqice-H"   && git submodule update --init --recursive   # sc and p4est
cd "$WORK/lgpsf"          && git fetch origin --tags && wt lgpsf "$WORK/lgpsf-H"
cd "$WORK/lgpsf-hessian"  && git fetch origin --tags && wt lgh "$WORK/lgpsf-hessian-H"
cd "$WORK/ellipsoid_tree" && git fetch origin --tags && wt et "$WORK/ellipsoid_tree-H"

echo "=== check (expect 8d0f2efd / fef583e / 534f3b4 / b96414c, each tagged $TAG)"
for d in ymir-uqice-H lgpsf-H lgpsf-hessian-H ellipsoid_tree-H; do
  printf "%-18s %s  tags: %s\n" "$d" "$(git -C "$WORK/$d" rev-parse --short=8 HEAD)" \
    "$(git -C "$WORK/$d" tag --points-at HEAD | tr '\n' ' ')"
done
cd "$WORK/lgpsf-antarctica" && git pull || echo "WARNING: git pull of lgpsf-antarctica failed -- pull by hand before the build"
