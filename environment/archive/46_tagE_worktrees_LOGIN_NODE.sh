#!/bin/bash
# 46_tagE_worktrees_LOGIN_NODE.sh -- tag E (paper-det-E: tag D + the balanced and blocked sparse
# matvec in the GLR build, --glr-balance / --glr-matvec-block) checkouts on Stampede3.  LOGIN NODE (git only, no compiles).  Nick runs it; paste the output back.
#
# Tag E lives in its own worktrees, as tags C and D did (environment/TWO-CHECKOUTS.md): the tag C and D trees
# and binaries are never touched.  DEV2_glr_balance uses these paths; results_h1exp/common/env.sh
# still defaults to tag C.  lgpsf and ellipsoid_tree are unchanged since tag A (9be5af7 / b96414c
# carry every tag), so the existing checkouts serve.
#
#   paper-det-E:  ymir-uqice 750e22d6 (branch h1exp), lgpsf-hessian cc7930e,
#                 lgpsf 9be5af7, ellipsoid_tree b96414c
set -e
cd "$WORK/ymir-uqice"   && git fetch origin --tags
git worktree add "$WORK/ymir-uqice-E" paper-det-E
cd "$WORK/ymir-uqice-E" && git submodule update --init --recursive   # sc and p4est
cd "$WORK/lgpsf-hessian" && git fetch origin --tags
git worktree add "$WORK/lgpsf-hessian-E" paper-det-E
for r in lgpsf ellipsoid_tree; do (cd "$WORK/$r" && git fetch origin --tags -q); done
cd "$WORK/lgpsf-antarctica" && git pull

echo "=== check (expect paper-det-E on each line; lgpsf / ellipsoid_tree also show A-D)"
for d in ymir-uqice-E lgpsf-hessian-E lgpsf ellipsoid_tree; do
  printf "%-18s %s  tags: %s\n" "$d" "$(git -C "$WORK/$d" rev-parse --short=8 HEAD)" \
    "$(git -C "$WORK/$d" tag --points-at HEAD | tr '\n' ' ')"
done
