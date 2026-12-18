#!/bin/bash
# 66_tagJ_worktrees_LOGIN_NODE.sh -- TAG J (paper-det-J, 2026-10-12: tag I + ONE ymir change, the failed-trial fix of
# lgpsf-antarctica/GLR-MEMORY-REDESIGN.md section 9: a non-finite number in a line-search trial's state solve no longer
# aborts the run; the solve reports failure, the trial's cost is +inf and the Armijo search backtracks.  Tag I's guards had
# killed the sweep's 1e-2 and 1e-3 runs on trials with friction 1e30-1e34 that tag H would have backtracked from).
# LOGIN NODE (git only, no compiles).  Nick runs it; paste the output back.
#
# Only ymir changes: it gets a -J worktree.  lgpsf, lgpsf-hessian and ellipsoid_tree are the tag I commits re-tagged
# paper-det-J; their -I worktrees stay in use (env.sh LGH_REPO / LGPSF_REPO / ELLIPSOID_REPO) and are checked here to carry
# both tags.
#   paper-det-J:  ymir-uqice b98eac11 (branch h1exp), lgpsf fef583e, lgpsf-hessian ae94a7f, ellipsoid_tree b96414c
# The new option --armijo-alpha0 (default 1 = the paper's search) is a test knob only; the [CONFIG] line asserts armijo-alpha0=1.
set -e
TAG=paper-det-J
wt () { [ -d "$2" ] || git worktree add "$2" "$TAG"; }   # idempotent (review D14)
cd "$WORK/ymir-uqice"     && git fetch origin --tags && wt ymir "$WORK/ymir-uqice-J"
cd "$WORK/ymir-uqice-J"   && git submodule update --init --recursive   # sc and p4est
for r in lgpsf lgpsf-hessian ellipsoid_tree; do git -C "$WORK/$r" fetch origin --tags; done

echo "=== check (expect ymir b98eac11 tagged $TAG; the three -I trees fef583e / ae94a7f / b96414c tagged paper-det-I AND $TAG)"
for d in ymir-uqice-J lgpsf-I lgpsf-hessian-I ellipsoid_tree-I; do
  printf "%-18s %s  tags: %s\n" "$d" "$(git -C "$WORK/$d" rev-parse --short=8 HEAD)" \
    "$(git -C "$WORK/$d" tag --points-at HEAD | tr '\n' ' ')"
done
cd "$WORK/lgpsf-antarctica" && git pull || echo "WARNING: git pull of lgpsf-antarctica failed -- pull by hand before the build"
