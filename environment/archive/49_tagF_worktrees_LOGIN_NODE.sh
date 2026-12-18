#!/bin/bash
# 49_tagF_worktrees_LOGIN_NODE.sh -- tag F (paper-det-F: tag E + the adjoint-tolerance fix (ymir ant_objective.c)
# and the panelled extension border (lgpsf-hessian glr_scalapack_impl.h)) checkouts on Stampede3.  LOGIN NODE (git only, no compiles).  Nick runs it; paste the output back.
#
# Tag E lives in its own worktrees, as tags C, D and E did (environment/TWO-CHECKOUTS.md): the tag C, D and E trees
# and binaries are never touched.  results_h1exp/common/env.sh defaults to tag F since 2026-09-30.  lgpsf and ellipsoid_tree are unchanged since tag A (9be5af7 / b96414c
# carry every tag), so the existing checkouts serve.
#
#   paper-det-F:  ymir-uqice 1a789a93 (branch h1exp), lgpsf-hessian ac89624,
#                 lgpsf 9be5af7, ellipsoid_tree b96414c
set -e
cd "$WORK/ymir-uqice"   && git fetch origin --tags
git worktree add "$WORK/ymir-uqice-F" paper-det-F
cd "$WORK/ymir-uqice-F" && git submodule update --init --recursive   # sc and p4est
cd "$WORK/lgpsf-hessian" && git fetch origin --tags
git worktree add "$WORK/lgpsf-hessian-F" paper-det-F
for r in lgpsf ellipsoid_tree; do (cd "$WORK/$r" && git fetch origin --tags -q); done
cd "$WORK/lgpsf-antarctica" && git pull

echo "=== check (expect paper-det-F on each line; lgpsf / ellipsoid_tree also show A-E)"
for d in ymir-uqice-F lgpsf-hessian-F lgpsf ellipsoid_tree; do
  printf "%-18s %s  tags: %s\n" "$d" "$(git -C "$WORK/$d" rev-parse --short=8 HEAD)" \
    "$(git -C "$WORK/$d" tag --points-at HEAD | tr '\n' ' ')"
done
