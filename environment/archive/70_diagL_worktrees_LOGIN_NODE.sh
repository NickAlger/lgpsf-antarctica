#!/bin/bash
# 70_diagL_worktrees_LOGIN_NODE.sh -- the FIX's test binary L (tag diag-defl-L, 2026-10-15): diag-basis-K (environment/68) + the GLR
# extension fix: --glr-extend-deflate (lgpsf-hessian extend_deflate; DEFAULT 1 = an extension's power pass deflated against the old
# basis; 0 = tags G-J) and --glr-check-extend (the old x new block of Q^T Q after every rung; "ext" on [PENCIL-GLRD-ADAPT]).  For
# the 1e-3 run's DIVERGED_INDEFINITE_PC (H1EXP-HANDOFF.md, 2026-10-15).  NOT a binary of record: the campaign's runs stay on the
# -J / -I trees; only R11_rowfit/defl_ab.sh (run.sh MODE=probe DEFL=0|1) uses these.  LOGIN NODE (git only).  Nick runs it.
#   diag-defl-L:  ymir-uqice d994b28f (branch h1exp), lgpsf-hessian 6182183; lgpsf fef583e and ellipsoid_tree b96414c unchanged (their -I trees)
set -e
TAG=diag-defl-L
wt () { [ -d "$2" ] || git worktree add "$2" "$TAG"; }   # idempotent
cd "$WORK/ymir-uqice"       && git fetch origin --tags && wt ymir "$WORK/ymir-uqice-L"
cd "$WORK/ymir-uqice-L"     && git submodule update --init --recursive   # sc and p4est
cd "$WORK/lgpsf-hessian"    && git fetch origin --tags && wt lgh "$WORK/lgpsf-hessian-L"
for r in lgpsf ellipsoid_tree; do git -C "$WORK/$r" fetch origin --tags; done

echo "=== check (expect ymir d994b28f and lgpsf-hessian 6182183 tagged $TAG; lgpsf-I / ellipsoid_tree-I unchanged)"
for d in ymir-uqice-L lgpsf-hessian-L lgpsf-I ellipsoid_tree-I; do
  printf "%-18s %s  tags: %s\n" "$d" "$(git -C "$WORK/$d" rev-parse --short=8 HEAD)" \
    "$(git -C "$WORK/$d" tag --points-at HEAD | tr '\n' ' ')"
done
cd "$WORK/lgpsf-antarctica" && git pull || echo "WARNING: git pull of lgpsf-antarctica failed -- pull by hand before the build"
echo "next: idev -N 1 -n 48 -m 120; bash \$WORK/lgpsf-antarctica/environment/71_build_diagL_IDEV.sh 2>&1 | tee \$WORK/build_diagL.log"
