#!/bin/bash
# mkl_ab.sh -- the newer-oneMKL arm of the 1e-3 INDEFINITE_PC diagnosis (2026-10-17; the review in the
# maintainer's notes, not public).  The kept basis U = Q V of the iterate-77 build has a 2e-2
# orthonormality defect (the defl0/defl1 probes) and every long CG solve of the run flags INDEFINITE_PC.  The review's
# leading suspect is MKL 2024.0's pdsyevd: Intel has acknowledged a wrong-result bug in that version's ScaLAPACK P?GEMM
# on offset sub-matrices (Intel Community forum, "ScaLAPACK P?GEMM subroutines return wrong results under specific conditions", Nov 2024 - Jan 2025) (the divide-and-conquer back-transformation inside pdstedc is such calls), and its two-stage
# reduction (pdsyrdb/pdsbrdb, the routine family of the 2026-10-04 crash) runs at this size: TACC's
# libmkl_scalapack_lp64.so.2 is byte-identical to the one examined on the laptop (sha256 d96d738c...), which, as observed
# in a debugger's backtrace, re-grids internally to 36 x 32 / nb 48 and takes the two-stage path at n 48000 on 1152 ranks.  Stampede3 has mkl/25.1 and mkl/26.0.
#
# TWO jobs, the SAME binary (the -M probe binary by default: environment/72-73, tag diag-orth-M; the -L or -K binaries work
# too, with fewer diagnostics), the SAME replay as orth_ab.sh's nb-64 arm (iterate 77, probe seed 20260882, FULL=0, one
# build at 48k, the basis check over all kept columns, ITS 2 Newton iterations with [PC-WATCH] at the run's forcing), each
# under another oneMKL at run time: LD_LIBRARY_PATH is pointed at /opt/intel/oneapi/mkl/2025.1/lib resp. 2026.0/lib after
# env.sh's module chain and before the env check, and the job stops before ibrun unless every libmkl_* line of ldd resolves
# from that directory (env_check.txt records the paths).  24 nodes, skx, 3 h each (~75 SU each).
#
# READ-OUT (R11_rowfit/mkl_verdict.sh after common/sync.sh of the run directories), against the 2024.0 control (the nb-64
# orth probe if it ran, else the defl0 probe: diag max 2.0e-2, off max 2.0e-2 at kept columns ~37-38k):
#   - [GLR-BASIS] diag / off max <= 1e-11 and no INDEFINITE_PC / NEGATIVE at the run's rtol -> MKL 2024.0's pdsyevd is
#     convicted; the production fix is the module swap (rebuild not needed) plus a rerun of the affected sweep points;
#   - the same 2e-2 at the same ranks -> the version-specific candidates are dead; next the pdsyev arm (lgpsf-hessian
#     branch probe-eigsolver) or netlib ScaLAPACK over MKL BLAS;
#   - the env check fails on an unresolved libmkl_* -> that oneMKL lacks a layer the binary links (then relink the
#     antarctica example with that module loaded, or try the other version).
#   bash R11_rowfit/mkl_ab.sh            (the -M binary; WITHOUT it, the -L binary of the defl A/B:
#   MKL_YMIR_REPO=$WORK/ymir-uqice-L MKL_LGH_REPO=$WORK/lgpsf-hessian-L bash R11_rowfit/mkl_ab.sh -- [GLR-BASIS] + [PC-WATCH] decide;
#   the extension deflation is pinned to 0 for either binary, so the run directory is g1e-3_it77_mkl_probe_V4_mkl25.1_defl0)
#                                        (DRY=1 to look first; MKLVERS="25.1" for one arm; MKLLIB_25_1=<dir> etc. override the
#                                         library directory; WALL=, IT=, PSEED=, ITS=, NB= as in run.sh)
# THE LIBRARY DIRECTORIES (Nick, 2026-10-17): /opt/intel/oneapi/mkl holds only 2024.0 (latest -> 2024.0); mkl/25.1 needs gcc/15.1.0
# and mkl/26.0 gcc/16.1.0 (Lmod hierarchy), so the modules are invisible from the job's gcc/13.2.0 chain and the job's
# `module swap` falls over to the explicit path.  Find the directories ON THE LOGIN NODE IN A SUBSHELL (loading gcc/15 would
# unload impi/21.9 in the submitting shell):
#   ( module load gcc/15.1.0 mkl/25.1 >/dev/null 2>&1; echo "25.1: $TACC_MKL_LIB" )
#   ( module load gcc/16.1.0 mkl/26.0 >/dev/null 2>&1; echo "26.0: $TACC_MKL_LIB" )
# and pass them: MKLLIB_25_1=<dir> MKLLIB_26_0=<dir> bash R11_rowfit/mkl_ab.sh (underscores: a dot is not allowed in a variable name).  All five libraries the binary links
# (scalapack_lp64, blacs_intelmpi_lp64, intel_lp64, sequential, core, plus gf_lp64 and gnu_thread pulled in by other libraries)
# must be in the directory, else the job's self-gate refuses to run (the intended outcome).  A GLIBC_/GLIBCXX_ version complaint
# at ibrun launch would mean that version needs a relink under its own gcc module rather than a run-time swap.
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
# the probe binary: the -M trees by default (MKL_YMIR_REPO / MKL_LGH_REPO override; a stale LGA_YMIR_REPO export must not win)
export LGA_YMIR_REPO="${MKL_YMIR_REPO:-$WORK/ymir-uqice-M}" LGA_LGH_REPO="${MKL_LGH_REPO:-$WORK/lgpsf-hessian-M}"
BIN="$LGA_YMIR_REPO/arch-selfbuilt-petsc/example/antarctica/.libs/ant_map_solve"
[ -x "$BIN" ] || { echo "no binary at $BIN -- build the -M trees (environment/72-73) or set MKL_YMIR_REPO / MKL_LGH_REPO to the -L or -K trees" >&2; exit 1; }
echo "mkl_ab: ymir $LGA_YMIR_REPO ($(git -C "$LGA_YMIR_REPO" rev-parse --short=8 HEAD 2>/dev/null)), lgpsf-hessian $LGA_LGH_REPO ($(git -C "$LGA_LGH_REPO" rev-parse --short=7 HEAD 2>/dev/null)); -M = 0bf9810c / e51ac18"
# [GLR-DIAG] only if the binary has it (the -M trees); the -L / -K binaries give [GLR-BASIS] and [PC-WATCH] only
STR="$(mktemp)"; strings "$BIN" > "$STR"
DIAG=0; grep -q "glr-diag-orth" "$STR" && DIAG=1 || echo "note: this binary has no --glr-diag-orth ([GLR-DIAG] off); [GLR-BASIS] and [PC-WATCH] decide"
# the extension deflation PINNED to 0 = tags G-J = the defl0 control (the -L binary's DEFAULT is 1, the -M binary's 0; -K has
# no such option): the arm must differ from the control in the MKL only
DEFL=""; grep -q "glr-extend-deflate" "$STR" && DEFL=0
rm -f "$STR"
# 26.0 (2026-10-17, Nick's ls): /scratch/projects/compilers/intel26.0/mkl/2026.0/lib has scalapack and blacs but NO
# libmkl_gf_lp64 / libmkl_gnu_thread / libmkl_sequential .so.2 -- oneMKL 2026.0 repackaged the layers, so it cannot be a
# run-time swap for a binary that links them (a relink under gcc/16.1.0 would be needed).  Default: 25.1 only
# (/scratch/projects/compilers/intel25.1/mkl/2025.1/lib has every layer).
for v in ${MKLVERS:-25.1}; do
  lib_var="MKLLIB_${v//./_}"; lib="${!lib_var:-/opt/intel/oneapi/mkl/20$v/lib}"   # MKLLIB_25_1 (a dot is not allowed in a variable name)
  [ "$v" = 25.1 ] && [ -z "${!lib_var:-}" ] && lib=/scratch/projects/compilers/intel25.1/mkl/2025.1/lib   # TACC's location (2026-10-17)
  if [ ! -d "$lib" ]; then
    # the login node sees the same /opt/intel as the compute nodes (2026-10-17: Nick's sha256sum of the 2024.0 library there);
    # if the newer oneMKL lives elsewhere, module show tells
    alt="$(module show mkl/$v 2>&1 | grep -o '/[^ ,"]*mkl[^ ,"]*/lib[^ ,"]*' | head -1)"
    if [ -n "$alt" ] && [ -d "$alt" ]; then lib="$alt"; else
      echo "no MKL $v library directory at $lib (module show mkl/$v found: '${alt:-nothing}'); set MKLLIB_${v//./_}=<dir>" >&2; exit 1
    fi
  fi
  [ -e "$lib/libmkl_scalapack_lp64.so.2" ] || { echo "no libmkl_scalapack_lp64.so.2 in $lib" >&2; exit 1; }
  echo "arm MKL $v: $lib ($(sha256sum "$lib/libmkl_scalapack_lp64.so.2" | cut -c1-16)...; 2024.0 is d96d738c4b72af9e...)"
  MODE=probe GAMMA=1e-3 IT="${IT:-77}" PSEED="${PSEED:-20260882}" FULL=0 ITS="${ITS:-2}" DIAG=$DIAG NB="${NB:-}" \
    DEFL="$DEFL" MKLVER=$v MKLLIB="$lib" OUT=g1e-3_it77_mkl WALL="${WALL:-03:00:00}" bash "$HERE/run.sh"
done
