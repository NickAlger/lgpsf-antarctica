#!/bin/bash
# 03_clone_petsc_LOGIN_NODE.sh — run on the LOGIN NODE (needs internet).
#
# Gets PETSc source (public repo, no credentials) at the validated version
# (REPRODUCING.md: "Any 3.17-3.24 (3.21.1 validated)") into $WORK, ready for the
# in-place build in 04_build_petsc_IDEV.sh. Shallow clone of just the tag to
# keep it quick.

set -e
cd "$WORK"
git clone --branch v3.21.1 --depth 1 https://gitlab.com/petsc/petsc.git
echo "=== done ==="
ls -la "$WORK/petsc"
