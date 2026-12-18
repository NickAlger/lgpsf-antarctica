# env.sh -- sourced INSIDE every job (TACC Stampede3).  Modules, the METIS shadowing
# fix, paths.  THE H1EXP COPY (dev/H1EXP-PLAN.md section 7) of results/common/env.sh, which is
# frozen (queued old-configuration jobs source it at start time).  Differences: the tag C
# worktrees by default, suitesparse/7.9.0, the results root results_h1exp (the inis in
# results_h1exp/common/ini), and the in-job checks lga_env_check / lga_check_config.
# Nothing here is a flag of the run: flags live in flags.sh and in each run.sh.
set -o pipefail
: "${WORK:?WORK is not set}"
export LGA="$WORK/lgpsf-antarctica"
export LGA_RES="$LGA/results_h1exp"
export LGA_CONFIG=h1exp LGA_LAW=exp      # the configuration and its friction law (ini: beta-type 2)
# TAG K since 2026-10-20 (tag J + ELPA as the GLR's eigensolver (lgpsf-hessian main cf58071 / 7b81e91, ymir --glr-eigsolver
# default 2 under -DLGH_WITH_ELPA; dev/ELPA-ADOPTION.md), the finalize leak fixes, the restart tolerance, and the Newton-loop
# redesign in ymir example/antarctica: the own outer CG with the M^-1 stop, the economic rebuild rule, the line-search fixes
# (maintainer's notes, not public); delta 2e-7 in the ini (D5a); environment/77-79;
# worktrees ymir-uqice-tagK, lgpsf-hessian-tagK; lgpsf-I and ellipsoid_tree-I unchanged).  Before: TAG J of 2026-10-12, evening (tag I + one ymir change, the failed-trial fix of dev/GLR-MEMORY-REDESIGN.md section 9: a
# non-finite number in a line-search trial's state solve makes the solve report failure and the trial's cost +inf, which the
# Armijo search rejects, instead of aborting the run; the test knob --armijo-alpha0 (default 1); environment/66-67; worktree
# ymir-uqice-J, the libraries' -I trees re-tagged).  Before: TAG I of 2026-10-12 (tag H + the GLR memory redesign, dev/GLR-MEMORY-REDESIGN.md: the fixed sketch ladder 4000 -> 8000 ->
# 16000 -> 32000 -> 48000 from 4000 at every build, the prior's CHOLMOD factor shared per socket (lgpsf-hessian
# shared_copies / ymir --pencil-chol-shared), the old GLR freed at the start of a rebuild, a failed build a hard error
# (--pencil-qc-fail), NaN guards, the [MEM] line; environment/63-65; worktrees ymir-uqice-I, lgpsf-I, lgpsf-hessian-I,
# ellipsoid_tree-I).  Before: TAG H (2026-10-11: tag G + the row fit's table: lgpsf LadderScope::Table, lgpsf-hessian ladder_table / k_step /
# prior centre, ymir's options; environment/60-62; worktrees ymir-uqice-H, lgpsf-H, lgpsf-hessian-H; the same commits
# R11 ran on from the -R worktrees).  Before: tag G (2026-10-03: tag F + the simplified a-priori ellipsoids, the uncapped
# wedge ladder and lgpsf's JacobiSVD; environment/53-55; ymir-uqice-G, lgpsf-G, lgpsf-hessian-F), tag F (2026-09-30: tag E + the adjoint-tolerance fix in ymir and the panelled extension
# border in lgpsf-hessian; environment/49-51).  Earlier: tag E (CHOLMOD tiling, the adaptive
# sketch, the blocked matvec, the GLR breakdown; environment/46-48), tag C (CHOLMOD prior,
# heat-flux scale, fill, [CONFIG] line), each in its own worktrees
# (D14); LGA_YMIR_REPO / LGA_LGH_REPO override, as for tag B (dev/TWO-CHECKOUTS.md)
export YMIR_REPO="${LGA_YMIR_REPO:-$WORK/ymir-uqice-tagM}"   # tag M (2026-10-28: tag L + the own-column repair, dev/BADROW-GUARD-2026-10-28.md); tag L was ymir-uqice-tagL
export LGH_REPO="${LGA_LGH_REPO:-$WORK/lgpsf-hessian-tagM}"   # the lgpsf-hessian checkout the binary was compiled from (header-only; ELPA since tag K; tags K / L: lgpsf-hessian-tagK)
export LGPSF_REPO="${LGA_LGPSF_REPO:-$WORK/lgpsf-tagM}"     # the lgpsf checkout the binary was compiled from (environment/82; tags H..L: lgpsf-I)
export ELLIPSOID_REPO="${LGA_ELLIPSOID_REPO:-$WORK/ellipsoid_tree-I}"   # the ellipsoid_tree checkout it was compiled against (pinned worktree since tag H)
export ANT="$YMIR_REPO/example/antarctica"
export BUILD_DIR="$YMIR_REPO/arch-selfbuilt-petsc"
export BIN="$BUILD_DIR/example/antarctica/.libs/ant_map_solve"
export PETSC_LIB="$WORK/petsc/arch-stampede3-opt/lib"

# every attempt starts from TACC's default module set (module reset): a job inherits the SUBMITTING
# shell's modules, and a shell whose toolchain was swapped left impi/21.9 unloadable, which
# module purge does not repair (job 3544761, 2026-09-28: "module load failed 5 times")
load_modules () {
  module reset >/dev/null 2>&1
  module load gcc/13.2.0 && module load impi/21.9 && module load mkl && module load eigen/3.4.0 \
  && module load netcdf && module load gsl && module load autotools/1.4 && module load cmake/3.31.9 \
  && module load suitesparse/7.9.0
}
# 2026-10-09 (job 3586156, R11): compute node c454-001's module tree had NO Intel MPI under gcc/13.2.0 while the login
# node's had impi/21.9, and the job died at start after the five attempts.  A queued job sources this file when it
# STARTS, so a module tree that differs between nodes (or changes while a job waits) kills it at launch.  After the
# five attempts the job now falls back on the environment RECORDED on the login node by
# environment/59_env_snapshot_LOGIN_NODE.sh (common/tacc_env_snapshot.sh, gitignored: account paths): the PATH,
# LD_LIBRARY_PATH and MPI / MKL / Lmod variables the chain sets, taken without the module tree.  lga_env_check
# records which of the two the job runs on and refuses a binary with unresolved libraries or no ibrun.
LGA_MODULES_FROM=chain
n=0; until load_modules; do
  n=$((n+1))
  if [ $n -ge 5 ]; then
    echo "module load failed $n times" >&2; module list >&2
    _snap="$LGA_RES/common/tacc_env_snapshot.sh"
    [ -r "$_snap" ] || exit 1
    echo "falling back on the recorded environment: $(head -1 "$_snap")" >&2
    source "$_snap"; LGA_MODULES_FROM="snapshot: $(head -1 "$_snap" | cut -c3-)"; break
  fi
  sleep 15
done
# TACC's metis/5.2 module shadows PETSc's libmetis 5.1 (ParMETIS was built against it)
module unload metis 2>/dev/null || true
export LD_LIBRARY_PATH="$PETSC_LIB:$LD_LIBRARY_PATH"
[ -x "$BIN" ] || { echo "no binary at $BIN" >&2; exit 1; }

# the run reads the ini with TACC paths; regenerate it from the committed copy every time
# (a stale copy once ran a job with the wrong beta-max)
lga_ini () {   # lga_ini <ini basename> -> path of the TACC-path copy
  local src="$LGA_RES/common/ini/$1" dst="$LGA_RES/common/ini/${1%.ini}_tacc.ini"
  # temp file + mv: a job starting while another submission rewrites the copy never reads a
  # truncated ini (review 2026-09-26, item 8)
  sed "s#@YMIR_REPO@#$YMIR_REPO#g" "$src" > "$dst.$$" && mv -f "$dst.$$" "$dst"; echo "$dst"
}
# refuse a binary that does not know a flag: ymir's parser silently drops everything after
# an unknown option (memory: a lost beta in job 3468375)
# (strings is run once into a file: `strings | grep -q` under pipefail fails on a MATCH,
# because grep -q exits first and strings dies of SIGPIPE)
LGA_STRINGS="$(mktemp)"; strings "$BIN" > "$LGA_STRINGS"; trap 'rm -f "$LGA_STRINGS"' EXIT
# strings every h1exp submission requires of the binary, whatever the script asks for: the tag F
# adjoint fix prints the first line (a tag E binary lacks it); the tag G options are the next three
# (a tag F binary lacks them and would silently drop the flags after the first unknown one:
# ymir-unknown-option rule); the tag H options are the last three (a tag G binary lacks them).
# Refused binaries are never submitted.
LGA_TAG_STRINGS=("relative to ||b||" "apriori-ratio" "apriori-fallback" "pencil-wedge-ellmax" "pencil-ladder-table" "pencil-apriori-mean" "pencil-frame-floor" "pencil-qc-fail" "pencil-chol-shared" "glr-fixed-ladder" "copies per node" "STATE-FAIL" "armijo-alpha0" "glr-eigsolver=" "elpa_eigenvectors" "outer-cg-norm" "rebuild-rule" "\\[NEWTON\\] status" "\\[REBUILD\\]" "\\[REG-CHOL\\]" "reg-solve=" "\\[PENCIL-OWNCOL\\]" "pencil-own-col-repair=")   # STATE-FAIL / armijo-alpha0: tag J (the failed-trial fix); the four before: tag I (GLR-MEMORY-REDESIGN; "copies per node" is lgpsf-hessian's shared-factor line, the header-only library's own witness)
# lga_popts <PETSc options file>: with MEMLOG=1, a generated copy that adds -memory_view (PETSc's aggregate
# memory peak in the log: the quantity the node-count model is built on; mem_node0.txt samples one node
# only), else the file itself.  (2026-10-05, after the review of the wave D pilot.)
lga_popts () {
  if [ "${MEMLOG:-0}" = 1 ]; then local mv="${1}_memview"; { cat "$1"; printf "\n  -memory_view\n"; } > "$mv.$$" && mv -f "$mv.$$" "$mv"; echo "$mv"
  else echo "$1"; fi
}
lga_require_flags () { local f; for f in "${LGA_TAG_STRINGS[@]}" "$@"; do grep -q -- "$f" "$LGA_STRINGS" || { echo "REFUSING: $BIN lacks '$f' -- rebuild from the tag" >&2; exit 1; }; done; }

# lga_env_check <run_dir>: IN THE JOB, before ibrun (plan section 5 step 2).  Writes
# <run_dir>/env_check.txt: the binary's sha256 at job start (the manifest's is from submit
# time), the SuiteSparse module, and the libcholmod / BLAS libraries ldd resolves.  Fails
# unless exactly one libcholmod and exactly one BLAS family (mkl, openblas, reference,
# blis, flexiblas, atlas) are linked.  libgslcblas (GSL's cblas_* only; linked in every
# tag) is listed but not counted.
lga_env_check () {
  local f="$1/env_check.txt" l nchol fams missing="" lib lf try=0   # lf, NOT f: the loop below once reused f and "env check OK" was appended to libsc.so (2026-10-11, the two smokes)
  # 2026-10-10 (job 3579250, I7, 24 nodes after a two-day wait): on its head node ldd printed no library line for a binary
  # whose sha256 was intact and had run two jobs before, and the check failed at once.  ldd is retried for up to 10 min,
  # as the self-opened logs wait for a stalled directory; the raw ldd text goes into env_check.txt when it has no "=>".
  l="$(ldd "$BIN" 2>&1)"
  until printf '%s\n' "$l" | grep -q '=>'; do
    try=$((try+1)); echo "ldd attempt $try gave no library line: $(printf '%s\n' "$l" | head -1 | cut -c1-120)" >&2
    [ $try -ge 20 ] && break
    sleep 30; l="$(ldd "$BIN" 2>&1)"
  done
  for lib in $(printf '%s\n' "$l" | awk '/not found/{print $1}'); do
    find "$BUILD_DIR" -name "$lib" -path "*/.libs/*" -print -quit 2>/dev/null | grep -q . || missing="$missing $lib"
  done
  nchol=$(printf '%s\n' "$l" | grep -c "libcholmod\.so")
  fams=$(printf '%s\n' "$l" | awk '{print $1}' | sed -n \
    -e 's/^libmkl_.*/mkl/p' -e 's/^libopenblas.*/openblas/p' -e 's/^libc\{0,1\}blas\.so.*/reference/p' \
    -e 's/^libblis.*/blis/p' -e 's/^libflexiblas.*/flexiblas/p' -e 's/^lib[st]atlas.*/atlas/p' | sort -u)
  {
    echo "env check $(date -u +%Y-%m-%dT%H:%M:%SZ) on $(hostname), job ${SLURM_JOB_ID:-none}"
    # the node list (2026-10-04: a segfault on a job's last node could not be tied to a node from the record)
    echo "nodes: ${SLURM_JOB_NODELIST:-unknown}"
    echo "binary: $BIN"; echo "sha256: $(sha256sum "$BIN" | cut -c1-64)"
    # the build tree's own shared libraries (libtool resolves them at run time; the binary's sha256 does not pin them)
    for lib in libymir libmangll libp4est libsc; do
      lf=$(find "$BUILD_DIR" -name "$lib.so*" -path "*/.libs/*" -type f ! -name "*.la" 2>/dev/null | head -1)
      [ -n "$lf" ] && echo "sha256 $lib: $(sha256sum "$lf" | cut -c1-64)  $lf"
    done
    echo "ldd attempts: $((try+1))$(printf '%s\n' "$l" | grep -q '=>' || printf ' -- NO LIBRARY LINE; raw ldd output: %s' "$(printf '%s\n' "$l" | head -3 | tr '\n' '|')")"
    echo "suitesparse module: $(module list 2>&1 | grep -o 'suitesparse/[0-9.]*' | head -1)"
    echo "modules from: $LGA_MODULES_FROM"
    # 2026-10-09: the MPI runtime the binary resolves and the launcher, for the snapshot fallback's record
    echo "MPI: $(printf '%s\n' "$l" | grep -m1 'libmpi\.so' | sed 's/^ *//')"
    echo "ibrun: $(command -v ibrun || echo MISSING); mpiexec.hydra: $(command -v mpiexec.hydra || echo MISSING)"
    # 2026-10-10 (job 3586220 was refused for them): ymir's own libtool libraries (libymir, libmangll, libp4est, libsc)
    # are "not found" by ldd of the .libs binary and put on the library path at run time by the wrapper script that ibrun
    # launches; a library is unresolved only if the build tree has no copy of it either
    echo "not found by ldd: $(printf '%s\n' "$l" | awk '/not found/{print $1}' | tr '\n' ' ')(the build tree's own are resolved by the libtool wrapper)"
    echo "unresolved: ${missing:-none}"
    echo "libcholmod: $nchol"; printf '%s\n' "$l" | grep "libcholmod\|libsuitesparseconfig" | sed 's/^/  /'
    echo "BLAS families: $(echo $fams)"
    printf '%s\n' "$l" | grep -E "libmkl_|libopenblas|libc?blas\.so|libblis|libflexiblas|lib[st]atlas|libgslcblas" | sed 's/^/  /'
  } > "$f"
  cat "$f"
  [ -z "$missing" ] || { echo "ENV CHECK FAILED: unresolved libraries (not in the build tree either):$missing" | tee -a "$f"; return 1; }
  command -v ibrun >/dev/null || { echo "ENV CHECK FAILED: no ibrun in PATH" | tee -a "$f"; return 1; }
  [ "$nchol" = 1 ] || { echo "ENV CHECK FAILED: $nchol libcholmod (want exactly 1)" | tee -a "$f"; return 1; }
  [ "$(printf '%s\n' "$fams" | grep -c .)" = 1 ] || { echo "ENV CHECK FAILED: BLAS families '$(echo $fams)' (want exactly 1)" | tee -a "$f"; return 1; }
  echo "env check OK" | tee -a "$f"
}

# lga_check_config <run.log> <gamma> <pencil-prec>: the [CONFIG] line (the RESOLVED options;
# the [INVOCATION] echo is not proof) against the h1exp values, and with the pencil the
# [LGH-PRIOR] delta_eff line.  Returns 0 if all match, 1 on a mismatch, 2 while a line is
# not in the log yet.  gamma and delta_eff are compared numerically (rel 1e-6).
lga_check_config () {
  local log="$1" gamma="$2" pp="$3" c d bad=0 kv got
  c=$(grep -m1 "\[CONFIG\]" "$log") || return 2
  for kv in beta-type=2 use-bilaplacian=0 stiff-mass=2.000000e-07 basal-heat-flux-scale=1.000000e-03 \
            netcdf-fill-missing=1 pencil-prec=$pp; do
    printf '%s\n' "$c" | grep -q -- " ${kv}\( \|$\)" || { echo "CONFIG MISMATCH: want $kv in: $c"; bad=1; }
  done
  if [ "$pp" = 1 ]; then
    printf '%s\n' "$c" | grep -q " pencil-zsolve=4\( \|$\)" || { echo "CONFIG MISMATCH: want pencil-zsolve=4 in: $c"; bad=1; }
    # the paper's GLR build (flags.sh FLAGS_GLR); LGA_GLR_CHECK=0 skips it for development runs
    # that deliberately use a fixed sketch or the balance (DEV1 / DEV2)
    if [ "${LGA_GLR_CHECK:-1}" = 1 ]; then
      for kv in glr-adapt=1 glr-matvec-block=1 glr-balance=0; do
        printf '%s\n' "$c" | grep -q -- " ${kv}\( \|$\)" || { echo "CONFIG MISMATCH: want $kv in: $c"; bad=1; }
      done
    fi
    # tag G (2026-10-03): the a-priori ellipsoid and ladder flags of flags.sh, as the binary resolved them
    # (a tag F binary has no such fields and fails here); LGA_APRIORI_CHECK=0 skips it for A/B runs
    if [ "${LGA_APRIORI_CHECK:-1}" = 1 ]; then
      # LGA_TAU_WINDOW (2026-10-09): the window the run asked for, when not the block's (tag H: 4; tag G: 3.5)
      for kv in apriori-coef=2 apriori-calib=1 apriori-ratio=1 apriori-fallback=isotropic pencil-tau-window=${LGA_TAU_WINDOW:-4} pencil-wedge-ellmax=10; do
        printf '%s\n' "$c" | grep -q -- " ${kv}\( \|$\)" || { echo "CONFIG MISMATCH: want $kv in: $c"; bad=1; }
      done
    fi
    # tag H (2026-10-11): the row fit's table, as the binary resolved it (A COPY of flags.sh CONFIG_ROWFIT_H minus the window,
    # checked above -- the job sources env.sh only; change both together); a tag G binary has no such fields and fails here.  LGA_ROWFIT_CHECK=0 skips it for a development run (an arm
    # of R11_rowfit other than V4 sets LGA_CONFIG_EXTRA for its own values instead)
    if [ "${LGA_ROWFIT_CHECK:-1}" = 1 ]; then
      for kv in pencil-tau-assemble=4 pencil-coarsen-above=250 pencil-coarsen-eps=0.3 pencil-k-step=15 pencil-ladder-table=1 pencil-apriori-mean=1 pencil-frame-floor=0.3 pencil-frame-ceiling=0 pencil-qc-fail=1 glr-fixed-ladder=1 pencil-chol-shared=2 armijo-alpha0=1 glr-eigsolver=2 outer-cg=1 outer-cg-norm=1 rebuild-rule=1 reg-solve=1 pencil-own-col-repair=10000; do   # pencil-own-col-repair=10000: tag M (the own-column repair); the four before reg-solve: tag K (ELPA, the own CG, the economic rule; a COPY of flags.sh CONFIG_ROWFIT_K's tail); armijo-alpha0=1: tag J (the test knob at its default); the three before: tag I (a COPY of flags.sh CONFIG_ROWFIT_J's tail)
        printf '%s\n' "$c" | grep -q -- " ${kv}\( \|$\)" || { echo "CONFIG MISMATCH: want $kv in: $c"; bad=1; }
      done
    fi
    # LGA_CONFIG_EXTRA="k=v k=v ..." (2026-10-09): further [CONFIG] fields a run requires as the binary resolved
    # them (the row-fit options of R11: pencil-k-step, pencil-ladder-per-guess, ...); a binary without a field fails
    for kv in ${LGA_CONFIG_EXTRA:-}; do
      printf '%s\n' "$c" | grep -q -- " ${kv}\( \|$\)" || { echo "CONFIG MISMATCH: want $kv in: $c"; bad=1; }
    done
  fi
  got=$(printf '%s\n' "$c" | grep -o "reg-alpha=[^ ]*" | cut -d= -f2)
  awk -v a="$got" -v b="$gamma" 'BEGIN{exit !(a != "" && (a-b)^2 <= (1e-6*b)^2)}' \
    || { echo "CONFIG MISMATCH: reg-alpha=$got, want gamma $gamma"; bad=1; }
  [ $bad = 0 ] || return 1
  echo "[CONFIG] OK: $c"
  [ "$pp" = 1 ] || return 0
  d=$(grep -m1 "\[LGH-PRIOR\] delta_eff" "$log") || return 2
  got=$(printf '%s\n' "$d" | sed 's/.*delta_eff = \([^ ]*\).*/\1/')
  awk -v a="$got" 'BEGIN{exit !((a-2e-7)^2 <= (1e-6*2e-7)^2)}' || { echo "CONFIG MISMATCH: delta_eff $got, want 2e-7 (D5a): $d"; return 1; }
  echo "delta_eff OK: $d"
}

# lga_launch <log> <gamma> <pencil-prec> <config-check file> <append-to file or ""> <launch command...>
# (2026-10-28) Starts the run in the background and watches its STARTUP, so that a launch that never starts cannot hold the
# nodes until the wall.  Jobs 3644059/66/73/80 (waves B-C) hung 2-7.6 h: /work2 returned I/O errors to SOME of the 1152
# ranks loading libpetsc / libymir / libmangll, the others waited forever in MPI start-up, and the old watcher waited for a
# [CONFIG] line that never came.  lga_env_check's ldd retry runs on the head node before the launch and cannot see this.
#   - a line "error while loading shared libraries" or "Input/output error" before [CONFIG]: kill this attempt, keep its log
#     as <log>.launchN, wait LGA_LAUNCH_PAUSE s (60), launch again;
#   - no [CONFIG] LGA_LAUNCH_BUDGET s (1200) after the FIRST attempt began: LAUNCH FAILURE, the job cancels itself (no one
#     has to be watching when it starts);
#   - the run exits before [CONFIG] with no such line (a genuine early crash): no retry, its exit code is returned;
#   - after [CONFIG]: the configuration watcher as before (a mismatch cancels the job).
# Nothing a run keeps is written before [CONFIG], so an attempt is a clean restart (a spectral restart re-reads its checkpoint).
# Returns the run's exit code.  Every decision is printed as a [LAUNCH] line.
lga_launch () {
  local log="$1" gamma="$2" pp="$3" chk="$4" app="$5"; shift 5
  local budget=${LGA_LAUNCH_BUDGET:-1200} pause=${LGA_LAUNCH_PAUSE:-60} poll=${LGA_LAUNCH_POLL:-15}
  local t0 n=0 pid rc el why
  t0=$(date +%s)
  _lga_stop () {   # kill attempt $1 (the launcher and its children; the launcher takes its remote ranks down with it)
    pkill -TERM -P "$1" 2>/dev/null; kill -TERM "$1" 2>/dev/null
    local i; for i in $(seq 1 30); do kill -0 "$1" 2>/dev/null || break; sleep 1; done
    pkill -KILL -P "$1" 2>/dev/null; kill -KILL "$1" 2>/dev/null; wait "$1" 2>/dev/null
  }
  _lga_give_up () {   # the job ends here; Slurm kills anything left in it
    echo "[LAUNCH] $1 -- cancelling job ${SLURM_JOB_ID:-?} ($(date -u +%Y-%m-%dT%H:%M:%SZ))" | tee -a "$log"
    [ -n "$app" ] && cat "$log" >> "$app"
    [ -n "${SLURM_JOB_ID:-}" ] && scancel "$SLURM_JOB_ID"
    exit 4
  }
  while :; do
    n=$((n+1))
    echo "[LAUNCH] attempt $n at $(date -u +%Y-%m-%dT%H:%M:%SZ): $1 ... ($# words)"
    "$@" > "$log" 2>&1 &
    pid=$!
    why=""
    # phase 1: until the run prints [CONFIG]
    while ! grep -q "\[CONFIG\]" "$log" 2>/dev/null; do
      if grep -q "error while loading shared libraries\|Input/output error" "$log" 2>/dev/null; then
        why="start-up I/O error: $(grep -m1 "error while loading shared libraries\|Input/output error" "$log" | cut -c1-220)"; break
      fi
      if ! kill -0 $pid 2>/dev/null; then
        grep -q "\[CONFIG\]" "$log" && break   # printed [CONFIG] just before this check
        # the error line may have landed after the grep above (an attempt whose every rank failed exits at once)
        grep -q "error while loading shared libraries\|Input/output error" "$log" && continue
        wait $pid; rc=$?
        echo "[LAUNCH] the run exited (code $rc) before [CONFIG] with no start-up I/O error: not retried"
        return $rc
      fi
      el=$(( $(date +%s) - t0 ))
      [ $el -ge $budget ] && { _lga_stop $pid; mv "$log" "$log.launch$n"; _lga_give_up "LAUNCH FAILURE: no [CONFIG] ${el} s after the first attempt ($n attempts; logs $log.launch*)"; }
      sleep $poll
    done
    [ -z "$why" ] && break
    echo "[LAUNCH] attempt $n failed: $why"
    _lga_stop $pid; mv "$log" "$log.launch$n"
    el=$(( $(date +%s) - t0 ))
    [ $((el + pause)) -ge $budget ] && _lga_give_up "LAUNCH FAILURE: $n attempts in ${el} s, the budget is $budget s (logs $log.launch*)"
    sleep $pause
  done
  echo "[LAUNCH] started on attempt $n, $(( $(date +%s) - t0 )) s after the first"
  # phase 2: the configuration watcher (cancel at the first [CONFIG] / delta_eff mismatch)
  while kill -0 $pid 2>/dev/null; do
    lga_check_config "$log" "$gamma" "$pp" > "$chk" 2>&1; rc=$?
    [ $rc = 0 ] && break
    if [ $rc = 1 ]; then cat "$chk"; echo "CONFIG MISMATCH -- cancelling job ${SLURM_JOB_ID:-?}"; _lga_stop $pid; [ -n "$app" ] && cat "$log" >> "$app"; [ -n "${SLURM_JOB_ID:-}" ] && scancel "$SLURM_JOB_ID"; exit 1; fi
    sleep 30
  done
  wait $pid
}
