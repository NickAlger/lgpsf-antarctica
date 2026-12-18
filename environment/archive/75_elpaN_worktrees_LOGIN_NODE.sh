#!/bin/bash
# 75_elpaN_worktrees_LOGIN_NODE.sh -- the ELPA probe binary N (tag diag-elpa-N, 2026-10-18): ymir h1exp with the restart-tolerance
# fix (9470ee09) and --glr-eigsolver / --glrd-grid2d -1, lgpsf-hessian probe-eigsolver with eigsolver = 2 (ELPA), the per-column
# [GLR-DIAG] eigenvector report and the Gershgorin fields; lgpsf fef583e and ellipsoid_tree b96414c unchanged (their -I trees).
# For the ELPA arm of the 1e-3 INDEFINITE_PC diagnosis, if J1 indicts the eigensolver (H1EXP-HANDOFF.md 2026-10-18).  NOT a
# binary of record.  LOGIN NODE (git only).  The tag is on BOTH repos: ymir-uqice 9ecacc5a (h1exp), lgpsf-hessian 311d24b (probe-eigsolver).
set -e
TAG=diag-elpa-N
wt () { [ -d "$2" ] || git worktree add "$2" "$TAG"; }   # idempotent
cd "$WORK/ymir-uqice"       && git fetch origin --tags && wt ymir "$WORK/ymir-uqice-N"
cd "$WORK/ymir-uqice-N"     && git submodule update --init --recursive   # sc and p4est
cd "$WORK/lgpsf-hessian"    && git fetch origin --tags && wt lgh "$WORK/lgpsf-hessian-N"
for r in lgpsf ellipsoid_tree; do git -C "$WORK/$r" fetch origin --tags; done
echo "=== check (expect both tagged $TAG; lgpsf-I / ellipsoid_tree-I unchanged)"
for d in ymir-uqice-N lgpsf-hessian-N lgpsf-I ellipsoid_tree-I; do
  printf "%-18s %s  tags: %s\n" "$d" "$(git -C "$WORK/$d" rev-parse --short=8 HEAD)" "$(git -C "$WORK/$d" tag --points-at HEAD | tr '\n' ' ')"
done
cd "$WORK/lgpsf-antarctica" && git pull || echo "WARNING: git pull of lgpsf-antarctica failed -- pull by hand before the build"
echo "next: idev -N 1 -n 48 -m 120; bash \$WORK/lgpsf-antarctica/environment/76_build_elpaN_IDEV.sh 2>&1 | tee \$WORK/build_elpaN.log"
