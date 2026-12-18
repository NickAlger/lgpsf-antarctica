#!/bin/bash
# 72_diagM_worktrees_LOGIN_NODE.sh -- the kept-basis defect probe binary M (tag diag-orth-M, 2026-10-16): diag-defl-L (environment/70)
# with --glr-extend-deflate OFF by default again (= tags G-J's extension) + --glr-diag-orth ([GLR-DIAG]: every BCGS2 block against
# itself and the columns before it, CholQR jitter events, the eigenvectors' norms and |V^T V x - x| after every pdsyevd) + the
# worst columns' eigenvalues in [GLR-BASIS].  For the 1e-3 run's 2e-2 kept-basis defect (H1EXP-HANDOFF.md, 2026-10-16).  NOT a
# binary of record: only R11_rowfit/orth_ab.sh uses these.  LOGIN NODE (git only).  Nick runs it.
#   diag-orth-M:  ymir-uqice 0bf9810c (branch h1exp), lgpsf-hessian e51ac18; lgpsf fef583e and ellipsoid_tree b96414c unchanged (their -I trees)
set -e
TAG=diag-orth-M
wt () { [ -d "$2" ] || git worktree add "$2" "$TAG"; }   # idempotent
cd "$WORK/ymir-uqice"       && git fetch origin --tags && wt ymir "$WORK/ymir-uqice-M"
cd "$WORK/ymir-uqice-M"     && git submodule update --init --recursive   # sc and p4est
cd "$WORK/lgpsf-hessian"    && git fetch origin --tags && wt lgh "$WORK/lgpsf-hessian-M"
for r in lgpsf ellipsoid_tree; do git -C "$WORK/$r" fetch origin --tags; done

echo "=== check (expect ymir 0bf9810c and lgpsf-hessian e51ac18 tagged $TAG; lgpsf-I / ellipsoid_tree-I unchanged)"
for d in ymir-uqice-M lgpsf-hessian-M lgpsf-I ellipsoid_tree-I; do
  printf "%-18s %s  tags: %s\n" "$d" "$(git -C "$WORK/$d" rev-parse --short=8 HEAD)" \
    "$(git -C "$WORK/$d" tag --points-at HEAD | tr '\n' ' ')"
done
cd "$WORK/lgpsf-antarctica" && git pull || echo "WARNING: git pull of lgpsf-antarctica failed -- pull by hand before the build"
echo "next: idev -N 1 -n 48 -m 120; bash \$WORK/lgpsf-antarctica/environment/73_build_diagM_IDEV.sh 2>&1 | tee \$WORK/build_diagM.log"
