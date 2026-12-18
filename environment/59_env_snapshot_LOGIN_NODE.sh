#!/bin/bash
# 59_env_snapshot_LOGIN_NODE.sh -- record, on the LOGIN NODE, the job environment that common/env.sh builds from
# modules, as a file the jobs fall back on when the module chain fails where they start.
# Why (2026-10-09): job 3586156 (R11) died 77 s after starting on c454-001 with "module load failed 5 times": that
# node's module tree had no Intel MPI under gcc/13.2.0 (impi inactive, impi/21.9 known to Lmod only under intel/23.1),
# while on the login node the same `module load gcc/13.2.0` swaps impi/21.11 => impi/21.9 as it always has.  A job
# sources env.sh when it STARTS, so every queued job (I7 included) is exposed to the tree of the node it lands on.
# The snapshot is every exported variable the chain sets relative to an empty module state (and the ones it removes):
#     module reset; module load gcc/13.2.0 impi/21.9 mkl eigen/3.4.0 netcdf gsl autotools/1.4 cmake/3.31.9 suitesparse/7.9.0
#     module unload metis
# i.e. the environment the binaries were built and validated in; the libraries themselves live on shared filesystems
# and need no module tree.  env.sh sources it only after five failed attempts at the chain, and lga_env_check then
# refuses a binary with unresolved libraries or no ibrun.  Run (modules load in a subshell; your shell is untouched):
#     bash $WORK/lgpsf-antarctica/environment/59_env_snapshot_LOGIN_NODE.sh
# Writes $WORK/lgpsf-antarctica/results_h1exp/common/tacc_env_snapshot.sh (gitignored: it holds account paths).
# Regenerate after any change to the chain in env.sh, and after a TACC software update.
set -e
: "${WORK:?WORK is not set}"
OUT="$WORK/lgpsf-antarctica/results_h1exp/common/tacc_env_snapshot.sh"
# The snapshot is the DIFFERENCE the chain makes to the exported environment, taken from an EMPTY module state
# (`module --force purge`): every variable the modules set (PATH, LD_LIBRARY_PATH, MODULEPATH, I_MPI_*, TACC_*, the
# FAMILY variables, MKLROOT, the Lmod state, ...) is exported, every variable they remove is unset -- no whitelist to get
# wrong.  Not against `module reset`: TACC's default set already has an impi loaded, so the variables our impi shares
# with it (TACC_FAMILY_MPI, LMOD_FAMILY_MPI) would be left out, and a job whose chain failed has impi INACTIVE, i.e.
# those variables reverted.  Spurious shell variables (PWD, OLDPWD, SHLVL, _) are left out.
A="$(mktemp)"; B="$(mktemp)"; trap 'rm -f "$A" "$B"' EXIT
dump () { declare -px | grep '^declare -x [A-Za-z_][A-Za-z0-9_]*=' | grep -v -E '^declare -x (_|OLDPWD|PWD|SHLVL)=' | LC_ALL=C sort; }
names () { sed -E 's/^declare -x ([^=]+)=.*/\1/' "$1" | LC_ALL=C sort -u; }
(
  module --force purge >/dev/null 2>&1 || module purge >/dev/null 2>&1 || true
  dump > "$A"
  module reset >/dev/null 2>&1
  module load gcc/13.2.0 impi/21.9 mkl eigen/3.4.0 netcdf gsl autotools/1.4 cmake/3.31.9 suitesparse/7.9.0
  module unload metis 2>/dev/null || true
  dump > "$B"
  {
    echo "# environment/59_env_snapshot_LOGIN_NODE.sh on $(hostname) $(date -u +%Y-%m-%dT%H:%M:%SZ); modules: $(module -t list 2>&1 | tr '\n' ' ')"
    echo "# exported variables the module chain sets relative to an empty module state (bash-quoted by declare), then the ones it removes"
    LC_ALL=C comm -13 "$A" "$B" | sed -E 's/^declare -x /export /'
    LC_ALL=C comm -23 <(names "$A") <(names "$B") | sed 's/^/unset /'
  } > "$OUT.$$" && mv -f "$OUT.$$" "$OUT"
)
echo "wrote $OUT: $(grep -c '^export' "$OUT") variables set, $(grep -c '^unset' "$OUT") unset"
head -1 "$OUT"
echo "MPI-related variables recorded: $(grep -oE '^export [A-Za-z0-9_]*(MPI|MPICH|HYDRA|FI_)[A-Za-z0-9_]*' "$OUT" | sed 's/^export //' | tr '\n' ' ')"
grep -qE '^export (TACC_FAMILY_MPI|LMOD_FAMILY_MPI)=' "$OUT" && echo "MPI family variables present" || { echo "WARNING: TACC_FAMILY_MPI / LMOD_FAMILY_MPI missing -- was the purge refused?" >&2; exit 1; }
grep -q "2021.9.0" "$OUT" && echo "Intel MPI 2021.9 paths present" || { echo "WARNING: no Intel MPI 2021.9 path in the snapshot -- is impi/21.9 loadable here?" >&2; exit 1; }
grep -q "suitesparse/7.9.0" "$OUT" && echo "SuiteSparse 7.9.0 paths present" || { echo "WARNING: no suitesparse/7.9.0 path in the snapshot" >&2; exit 1; }
grep -qE '^export (PATH|LD_LIBRARY_PATH)=' "$OUT" && echo "PATH and LD_LIBRARY_PATH present" || { echo "WARNING: PATH or LD_LIBRARY_PATH missing" >&2; exit 1; }
