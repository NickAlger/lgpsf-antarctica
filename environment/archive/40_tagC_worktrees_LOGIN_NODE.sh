#!/bin/bash
# 40_tagC_worktrees_LOGIN_NODE.sh -- tag C (paper-det-C, the H1EXP configuration) checkouts on
# Stampede3.  LOGIN NODE (git only, no compiles).  Nick runs it; paste the output back.
#
# Tag C lives in its own worktrees, as tag B did (environment/TWO-CHECKOUTS.md): the tag A and
# tag B trees and binaries are never touched.  results_h1exp/common/env.sh defaults to these
# paths.  lgpsf and ellipsoid_tree are unchanged since tag A (9be5af7 / b96414c carry the A, B
# and C tags), so the existing checkouts serve all three tags.
#
#   paper-det-C:  ymir-uqice 7f197cc8 (branch h1exp), lgpsf-hessian a5b92b7,
#                 lgpsf 9be5af7, ellipsoid_tree b96414c
set -e
cd "$WORK/ymir-uqice"   && git fetch origin --tags
git worktree add "$WORK/ymir-uqice-C" paper-det-C
cd "$WORK/ymir-uqice-C" && git submodule update --init --recursive   # sc and p4est
cd "$WORK/lgpsf-hessian" && git fetch origin --tags
git worktree add "$WORK/lgpsf-hessian-C" paper-det-C
for r in lgpsf ellipsoid_tree; do (cd "$WORK/$r" && git fetch origin --tags -q); done
cd "$WORK/lgpsf-antarctica" && git pull

echo "=== check (expect paper-det-C on each line; lgpsf / ellipsoid_tree also show A and B)"
for d in ymir-uqice-C lgpsf-hessian-C lgpsf ellipsoid_tree; do
  printf "%-18s %s  tags: %s\n" "$d" "$(git -C "$WORK/$d" rev-parse --short=8 HEAD)" \
    "$(git -C "$WORK/$d" tag --points-at HEAD | tr '\n' ' ')"
done
echo "=== the SuiteSparse module (its variable names are what 41 / 42 use)"
module load suitesparse/7.9.0 && module show suitesparse/7.9.0 2>&1 | grep -iE "setenv|prepend_path" | head -12
