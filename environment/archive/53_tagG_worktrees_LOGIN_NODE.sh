#!/bin/bash
# 53_tagG_worktrees_LOGIN_NODE.sh -- tag G (paper-det-G: tag F + the simplified a-priori ellipsoids (no flow
# stretch, no calibration, a = 2 H eta, isotropic fallback, window 3.5 sigma), the uncapped wedge ladder
# (ell <= 10), and lgpsf's JacobiSVD everywhere (Eigen 3.4.0 BDCSVD aborts on rank-deficient folds of the
# uncapped ladder)) checkouts on Stampede3.  LOGIN NODE (git only, no compiles).  Nick runs it; paste the output back.
#
# Tag G lives in its own worktrees, as C-F did (environment/TWO-CHECKOUTS.md).  lgpsf CHANGES for the first
# time since tag A (the SVD helper), so it gets a worktree of its own too; lgpsf-hessian and ellipsoid_tree
# are unchanged (ac89624 / b96414c carry paper-det-G as well), so lgpsf-hessian-F serves.
#
#   paper-det-G:  ymir-uqice 7d48212c (branch h1exp), lgpsf 72d1c3b,
#                 lgpsf-hessian ac89624 (= tag F), ellipsoid_tree b96414c (= tags A-F)
set -e
cd "$WORK/ymir-uqice"   && git fetch origin --tags
git worktree add "$WORK/ymir-uqice-G" paper-det-G
cd "$WORK/ymir-uqice-G" && git submodule update --init --recursive   # sc and p4est
cd "$WORK/lgpsf"        && git fetch origin --tags
git worktree add "$WORK/lgpsf-G" paper-det-G
cd "$WORK/lgpsf-hessian" && git fetch origin --tags -q
cd "$WORK/ellipsoid_tree" && git fetch origin --tags -q
cd "$WORK/lgpsf-antarctica" && git pull

echo "=== check (expect paper-det-G on ymir-uqice-G and lgpsf-G; lgpsf-hessian-F and ellipsoid_tree also show F / A-F)"
for d in ymir-uqice-G lgpsf-G lgpsf-hessian-F ellipsoid_tree; do
  printf "%-18s %s  tags: %s\n" "$d" "$(git -C "$WORK/$d" rev-parse --short=8 HEAD)" \
    "$(git -C "$WORK/$d" tag --points-at HEAD | tr '\n' ' ')"
done
