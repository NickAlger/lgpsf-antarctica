#!/bin/bash
# 56_rowfit_worktrees_LOGIN_NODE.sh -- the ROW-FIT REDESIGN build (2026-10-09; lgpsf-antarctica ROWFIT-REDESIGN.md
# changes 1-3 and 5, under test in results_h1exp/R11_rowfit): checkouts on Stampede3.  LOGIN NODE (git only, no
# compiles).  Nick runs it; paste the output back.
#
# Not a paper tag: tag G stays the paper's configuration until the A/B passes.  The heads are pinned by commit;
# every new option is OFF by default, so this binary with flags.sh's tag G block IS tag G's row fit (lgpsf's shared
# ladder is bitwise what it was: the test suite and the MPI gate say so; only the two frame-bound options of
# 2026-10-04, also off, separate it from the tag G binary).
#   ymir-uqice 21260b6d (branch h1exp), lgpsf be55d43d, lgpsf-hessian eda97674, ellipsoid_tree b96414c (= tags A-G)
set -e
YMIR_HEAD="${LGA_ROWFIT_YMIR:-8d0f2efd}"; LGPSF_HEAD="${LGA_ROWFIT_LGPSF:-fef583e}"; LGH_HEAD="${LGA_ROWFIT_LGH:-534f3b4}"   # 2026-10-09 late evening: the table (change 8)
cd "$WORK/ymir-uqice"    && git fetch origin --tags && git worktree add "$WORK/ymir-uqice-R" "$YMIR_HEAD"
cd "$WORK/ymir-uqice-R"  && git submodule update --init --recursive   # sc and p4est
cd "$WORK/lgpsf"         && git fetch origin --tags && git worktree add "$WORK/lgpsf-R" "$LGPSF_HEAD"
cd "$WORK/lgpsf-hessian" && git fetch origin --tags && git worktree add "$WORK/lgpsf-hessian-R" "$LGH_HEAD"
cd "$WORK/ellipsoid_tree" && git fetch origin --tags -q
cd "$WORK/lgpsf-antarctica" && git pull

echo "=== check (expect $YMIR_HEAD / $LGPSF_HEAD / $LGH_HEAD / b96414c)"
for d in ymir-uqice-R lgpsf-R lgpsf-hessian-R ellipsoid_tree; do
  printf "%-18s %s  tags: %s\n" "$d" "$(git -C "$WORK/$d" rev-parse --short=8 HEAD)" \
    "$(git -C "$WORK/$d" tag --points-at HEAD | tr '\n' ' ')"
done
