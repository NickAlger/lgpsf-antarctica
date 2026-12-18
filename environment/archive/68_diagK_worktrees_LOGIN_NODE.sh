#!/bin/bash
# 68_diagK_worktrees_LOGIN_NODE.sh -- the DIAGNOSTIC binary K (tag diag-basis-K, 2026-10-14): tag J + two diagnostic knobs, both off
# by default, for the 1e-3 run's DIVERGED_INDEFINITE_PC question (H1EXP-HANDOFF.md): --pencil-basis-check (lgh_glr_check_basis
# after each build: the kept basis's orthonormality, the applied preconditioner along the kept directions and on random vectors,
# its symmetry; [GLR-BASIS]) and --pencil-pc-watch (r'Br at every preconditioner apply; [PC-WATCH]).  lgpsf-hessian gains the
# check (header-only), ymir the knobs.  NOT a binary of record: the campaign's runs stay on the -J / -I trees; only
# R11_rowfit/run.sh MODE=probe uses these (LGA_YMIR_REPO / LGA_LGH_REPO exports).  LOGIN NODE (git only).  Nick runs it.
#   diag-basis-K:  ymir-uqice f1b16381 (branch h1exp), lgpsf-hessian 4aba39a; lgpsf fef583e and ellipsoid_tree b96414c unchanged (their -I trees)
set -e
TAG=diag-basis-K
wt () { [ -d "$2" ] || git worktree add "$2" "$TAG"; }   # idempotent
cd "$WORK/ymir-uqice"       && git fetch origin --tags && wt ymir "$WORK/ymir-uqice-K"
cd "$WORK/ymir-uqice-K"     && git submodule update --init --recursive   # sc and p4est
cd "$WORK/lgpsf-hessian"    && git fetch origin --tags && wt lgh "$WORK/lgpsf-hessian-K"
for r in lgpsf ellipsoid_tree; do git -C "$WORK/$r" fetch origin --tags; done

echo "=== check (expect ymir f1b16381 and lgpsf-hessian 4aba39a tagged $TAG; lgpsf-I / ellipsoid_tree-I unchanged)"
for d in ymir-uqice-K lgpsf-hessian-K lgpsf-I ellipsoid_tree-I; do
  printf "%-18s %s  tags: %s\n" "$d" "$(git -C "$WORK/$d" rev-parse --short=8 HEAD)" \
    "$(git -C "$WORK/$d" tag --points-at HEAD | tr '\n' ' ')"
done
cd "$WORK/lgpsf-antarctica" && git pull || echo "WARNING: git pull of lgpsf-antarctica failed -- pull by hand before the build"
echo "next: idev -N 1 -n 48 -m 120; bash \$WORK/lgpsf-antarctica/environment/69_build_diagK_IDEV.sh 2>&1 | tee \$WORK/build_diagK.log"
