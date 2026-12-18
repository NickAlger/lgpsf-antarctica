# env.sh -- sourced INSIDE every job (TACC Stampede3).  Modules, the METIS shadowing
# fix, paths.  Assumes the tree is mirrored at $WORK/lgpsf-antarctica and the code at
# $WORK/{ymir-uqice,lgpsf,lgpsf-hessian,ellipsoid_tree,petsc} as environment/ describes.
# Nothing here is a flag of the run: flags live in flags.sh and in each run.sh.
set -o pipefail
: "${WORK:?WORK is not set}"
export LGA="$WORK/lgpsf-antarctica"
# LGA_YMIR_REPO (optional): a second checkout + build of ymir, e.g. $WORK/ymir-uqice-B at tag B
# (a git worktree), so the tag B drivers run while tag A's binary stays untouched under the
# queued Newton jobs (2026-09-22).  Meshes, data and inis are tracked, so the worktree has them.
export YMIR_REPO="${LGA_YMIR_REPO:-$WORK/ymir-uqice}"
export LGH_REPO="${LGA_LGH_REPO:-$WORK/lgpsf-hessian}"   # the lgpsf-hessian checkout the binary was compiled from (header-only)
export ANT="$YMIR_REPO/example/antarctica"
export BUILD_DIR="$YMIR_REPO/arch-selfbuilt-petsc"
export BIN="$BUILD_DIR/example/antarctica/.libs/ant_map_solve"
export PETSC_LIB="$WORK/petsc/arch-stampede3-opt/lib"

load_modules () {
  module load gcc/13.2.0 && module load impi/21.9 && module load mkl && module load eigen/3.4.0 \
  && module load netcdf && module load gsl && module load autotools/1.4 && module load cmake/3.31.9
}
n=0; until load_modules; do n=$((n+1)); [ $n -ge 5 ] && { echo "module load failed $n times" >&2; exit 1; }; sleep 15; module purge; done
# TACC's metis/5.2 module shadows PETSc's libmetis 5.1 (ParMETIS was built against it)
module unload metis 2>/dev/null || true
export LD_LIBRARY_PATH="$PETSC_LIB:$LD_LIBRARY_PATH"
[ -x "$BIN" ] || { echo "no binary at $BIN" >&2; exit 1; }

# the run reads the ini with TACC paths; regenerate it from the committed copy every time
# (a stale copy once ran a job with the wrong beta-max)
lga_ini () {   # lga_ini <ini basename> -> path of the TACC-path copy
  local src="$LGA/results/common/ini/$1" dst="$LGA/results/common/ini/${1%.ini}_tacc.ini"
  sed "s#@YMIR_REPO@#$YMIR_REPO#g" "$src" > "$dst"; echo "$dst"
}
# refuse a binary that does not know a flag: ymir's parser silently drops everything after
# an unknown option (memory: a lost beta in job 3468375)
# (strings is run once into a file: `strings | grep -q` under pipefail fails on a MATCH,
# because grep -q exits first and strings dies of SIGPIPE)
LGA_STRINGS="$(mktemp)"; strings "$BIN" > "$LGA_STRINGS"; trap 'rm -f "$LGA_STRINGS"' EXIT
lga_require_flags () { local f; for f in "$@"; do grep -q -- "$f" "$LGA_STRINGS" || { echo "REFUSING: $BIN lacks '$f' -- rebuild from the tag" >&2; exit 1; }; done; }
