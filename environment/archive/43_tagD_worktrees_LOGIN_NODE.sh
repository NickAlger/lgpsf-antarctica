#!/bin/bash
# 43_tagD_worktrees_LOGIN_NODE.sh -- tag D (paper-det-D: tag C + CHOLMOD tiling, the adaptive GLR
# sketch, the GLR build-time breakdown, --pencil-save-B / --pencil-load-B) checkouts on Stampede3.  LOGIN NODE (git only, no compiles).  Nick runs it; paste the output back.
#
# Tag D lives in its own worktrees, as tag C did (environment/TWO-CHECKOUTS.md): the tag C tree
# and binary are never touched.  DEV1_glr_scaling uses these paths; results_h1exp/common/env.sh
# still defaults to tag C.  lgpsf and ellipsoid_tree are unchanged since tag A (9be5af7 / b96414c
# carry every tag), so the existing checkouts serve.
#
#   paper-det-D:  ymir-uqice 7ecb4c63 (branch h1exp), lgpsf-hessian aec8b7e,
#                 lgpsf 9be5af7, ellipsoid_tree b96414c
set -e
cd "$WORK/ymir-uqice"   && git fetch origin --tags
git worktree add "$WORK/ymir-uqice-D" paper-det-D
cd "$WORK/ymir-uqice-D" && git submodule update --init --recursive   # sc and p4est
cd "$WORK/lgpsf-hessian" && git fetch origin --tags
git worktree add "$WORK/lgpsf-hessian-D" paper-det-D
for r in lgpsf ellipsoid_tree; do (cd "$WORK/$r" && git fetch origin --tags -q); done
cd "$WORK/lgpsf-antarctica" && git pull

echo "=== check (expect paper-det-D on each line; lgpsf / ellipsoid_tree also show A, B and C)"
for d in ymir-uqice-D lgpsf-hessian-D lgpsf ellipsoid_tree; do
  printf "%-18s %s  tags: %s\n" "$d" "$(git -C "$WORK/$d" rev-parse --short=8 HEAD)" \
    "$(git -C "$WORK/$d" tag --points-at HEAD | tr '\n' ' ')"
done
