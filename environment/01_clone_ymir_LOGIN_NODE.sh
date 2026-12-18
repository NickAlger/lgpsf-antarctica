#!/bin/bash
# 01_clone_ymir_LOGIN_NODE.sh — run on the LOGIN NODE (needs internet; compute
# nodes reached via idev typically don't have it).  Safe there: git clone /
# file management is explicitly a named legitimate login-node activity.
#
# Only clones ymir-uqice + its sc/p4est submodules -- that's all the system-PETSc
# detection experiment (02_check_system_petsc_IDEV.sh) needs.  The three
# header-only deps (lgpsf, lgpsf-hessian, ellipsoid_tree) aren't needed until the
# real `make` step later, but are cloned here too since you're already at it.

set -e

cd "$WORK"

# --- ymir-uqice: PRIVATE bitbucket repo, HTTPS. -----------------------------
# Do NOT run ssh-keygen on Stampede3 (TACC warns this breaks batch job
# execution) -- use a Bitbucket HTTPS app password instead:
#   Bitbucket -> your avatar -> Personal settings -> App passwords -> Create
#   app password (Repository: Read is enough) -- then when git prompts for a
#   password below, paste the app password (not your Bitbucket login password).
git clone "${YMIR_URL:?set YMIR_URL to the ymir-uqice repository you have access to}" ymir-uqice
cd ymir-uqice
git checkout psf-hessian   # renamed from antarctica-module-split 2026-09-01; matches the local checkout this recipe was built against
git submodule update --init --recursive   # sc, p4est (public github, no credentials needed)
cd "$WORK"

# --- header-only deps (public GitHub, no credentials needed) ---------------
git clone https://github.com/NickAlger/lgpsf.git
git clone https://github.com/NickAlger/lgpsf-hessian.git
git clone https://github.com/NickAlger/ellipsoid_tree.git
cd ellipsoid_tree && git checkout v0.3.0 && cd "$WORK"   # REPRODUCING.md requires >= v0.3.0 (box_forest.hpp)

echo "=== done. Verify: ==="
ls -la "$WORK/ymir-uqice" "$WORK/lgpsf" "$WORK/lgpsf-hessian" "$WORK/ellipsoid_tree"
