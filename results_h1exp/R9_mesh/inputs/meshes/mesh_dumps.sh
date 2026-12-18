#!/bin/bash
# mesh_dumps.sh -- the basal plotting meshes of R9's C150 and B50 (2026-11-02, for the paper's mesh figure): coordinates in
# --save-beta order and the basal element dump (--dump-basal-mesh), from a setup-only ant_map_solve run stopped as soon as both
# are written (as R4_area/inputs/coords40/coords40.sh); then tools/make_basal_npz.py -> results_h1exp/common/mesh/<mesh>_basal.npz.
#   bash mesh_dumps.sh          (MESHES="albmap150" to pick; outputs in ./dump_<mesh>/, untracked)
# Paths: YMIR_REPO, PETSC_DIR, SUITESPARSE_LIB, ELPA_LIB (defaults under $HOME/repos); memory capped (CAP_GB per process).
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
YM=${YMIR_REPO:-$HOME/repos/ymir-uqice}; X=$YM/arch-opt/example/antarctica/.libs/ant_map_solve; LGA=${LGA:-$(cd "$HERE" && git rev-parse --show-toplevel)}
PD=${PETSC_DIR:-$HOME/repos/petsc}; MPI=$PD/arch-linux-c-debug/bin/mpiexec
INI=$(mktemp); sed "s#@YMIR_REPO@#$YM#g" "$LGA/results_h1exp/common/ini/antarctica_options_real_h1exp_albmap75.ini" > $INI   # the ini's data-file path
export OMP_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1 MKL_NUM_THREADS=1
export LD_LIBRARY_PATH="$PD/arch-linux-c-opt/lib:$PD/arch-linux-c-debug/lib:${SUITESPARSE_LIB:-$HOME/repos/suitesparse-install/lib}:${ELPA_LIB:-$HOME/repos/elpa-install/lib}:$YM/arch-opt/src/.libs:$YM/arch-opt/mangll/src/.libs:$YM/arch-opt/p4est/src/.libs:$YM/arch-opt/sc/src/.libs:${LD_LIBRARY_PATH:-}"
ulimit -v $(( ${CAP_GB:-2} * 1024 * 1024 ))      # per process; NP processes
cd $YM/arch-opt/example/antarctica
for m in ${MESHES:-albmap150 albmap50}; do
  CONN=$YM/example/antarctica/meshes/ymir_${m/albmap/albmap_}_noshelves.p8c
  [ "$m" = albmap150 ] && CONN=$HERE/albmap150_recipe.p8c
  D=$HERE/dump_$m; rm -rf $D; mkdir -p $D/mesh
  $MPI -n ${NP:-4} $X -o "$INI" \
    --PETSc:file "$LGA/results_h1exp/common/ini/petsc.neumann_opt_local_tightface_cg" --connfile $CONN --reg-alpha 1e-2 \
    --dump-basal-mesh $D/mesh/basal --lbfgs 0 --full-hessian 0 --optim-maxiter 1 --cg-maxiter 1 --strategy 0 --sfn 0 --pencil-prec 0 \
    --pencil-engine 0 --write-beta-x $D/coords_x.petsc --write-beta-y $D/coords_y.petsc > $D/setup.log 2>&1 &
  pid=$!; t0=$(date +%s)
  while kill -0 $pid 2>/dev/null; do
    if [ -f $D/coords_x.petsc.info ] && [ -f $D/coords_y.petsc.info ] && ls $D/mesh/basal* >/dev/null 2>&1; then
      s1=$(du -sb $D | cut -f1); sleep 8; s2=$(du -sb $D | cut -f1)
      [ "$s1" = "$s2" ] && { kill $pid 2>/dev/null; pkill -P $pid 2>/dev/null; break; }
    fi
    sleep 3
  done
  wait $pid 2>/dev/null
  echo "$m: $(( ($(stat -c %s $D/coords_x.petsc 2>/dev/null || echo 8) - 8) / 8 )) nodes, $(ls $D/mesh | wc -l) element files, $(( $(date +%s) - t0 )) s"
done
