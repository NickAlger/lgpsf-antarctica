#!/bin/bash
# coords40.sh -- the basal coordinates of the albmap_40-density discs in --save-beta order (2026-10-30; lgpsf-antarctica
# dev/AREA-MESH-PREP-2026-10-30.md step 2).  ant_map_solve writes --write-beta-x/y at setup, before anything is solved; the run is
# stopped as soon as both files are complete.  n = 4 on the laptop (the order is rank-count independent; the R4 jobs re-check).
#   bash coords40.sh            (DISCS="r300 r500" to pick)   -> <disc>_{x,y}.petsc here (untracked; CHECKSUMS.sha256)
# Paths: YMIR_REPO, PETSC_DIR, SUITESPARSE_LIB, ELPA_LIB (defaults under $HOME/repos).
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"; M=$HERE; MESH=$HERE/../meshes40   # outputs here, the disc meshes from ../meshes40
YM=${YMIR_REPO:-$HOME/repos/ymir-uqice}; X=$YM/arch-opt/example/antarctica/.libs/ant_map_solve; LGA=${LGA:-$(cd "$HERE" && git rev-parse --show-toplevel)}
PD=${PETSC_DIR:-$HOME/repos/petsc}; MPI=$PD/arch-linux-c-debug/bin/mpiexec
INI=$(mktemp); sed "s#@YMIR_REPO@#$YM#g" "$LGA/results_h1exp/common/ini/antarctica_options_real_h1exp_albmap75.ini" > $INI   # the ini's data-file path
export OMP_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1 MKL_NUM_THREADS=1
export LD_LIBRARY_PATH="$PD/arch-linux-c-opt/lib:$PD/arch-linux-c-debug/lib:${SUITESPARSE_LIB:-$HOME/repos/suitesparse-install/lib}:${ELPA_LIB:-$HOME/repos/elpa-install/lib}:$YM/arch-opt/src/.libs:$YM/arch-opt/mangll/src/.libs:$YM/arch-opt/p4est/src/.libs:$YM/arch-opt/sc/src/.libs:${LD_LIBRARY_PATH:-}"
cd $YM/arch-opt/example/antarctica
for d in ${DISCS:-r300 r500 r1000 r2000}; do
  rm -f $M/${d}_x.petsc* $M/${d}_y.petsc*
  $MPI -n ${NP:-4} $X -o "$INI" \
    --PETSc:file "$LGA/results_h1exp/common/ini/petsc.neumann_opt_local_tightface_cg" --connfile $MESH/$d.p8c --reg-alpha 1e-2 \
    --lbfgs 0 --full-hessian 0 --optim-maxiter 1 --cg-maxiter 1 --strategy 0 --sfn 0 --pencil-prec 0 --pencil-engine 0 \
    --write-beta-x $M/${d}_x.petsc --write-beta-y $M/${d}_y.petsc > $M/${d}_coords.log 2>&1 &
  pid=$!; t0=$(date +%s)
  # done when both .info files exist and the vectors stop growing
  while kill -0 $pid 2>/dev/null; do
    if [ -f $M/${d}_x.petsc.info ] && [ -f $M/${d}_y.petsc.info ]; then
      s1=$(stat -c %s $M/${d}_x.petsc $M/${d}_y.petsc | tr '\n' ' '); sleep 5; s2=$(stat -c %s $M/${d}_x.petsc $M/${d}_y.petsc | tr '\n' ' ')
      [ "$s1" = "$s2" ] && { kill $pid 2>/dev/null; pkill -P $pid 2>/dev/null; break; }
    fi
    sleep 3
  done
  wait $pid 2>/dev/null
  echo "$d: $(stat -c %s $M/${d}_x.petsc 2>/dev/null) bytes x ($(( ($(stat -c %s $M/${d}_x.petsc 2>/dev/null || echo 8) - 8) / 8 )) nodes) in $(( $(date +%s) - t0 )) s; peak log: $(grep -m1 -i 'basal\|beta dofs' $M/${d}_coords.log | cut -c1-100)"
done
