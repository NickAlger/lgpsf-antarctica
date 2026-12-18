#!/bin/bash
#SBATCH -J tagM-gate
#SBATCH -p skx-dev
#SBATCH -N 1
#SBATCH -n 4
#SBATCH -t 02:00:00
# The allocation: export SBATCH_ACCOUNT=<allocation> before sbatch (sbatch reads it; no account is named in this repository).
#SBATCH -o slurm_%j.out
#SBATCH -e slurm_%j.err
#
# G0 -- the tag gate (TAG K since 2026-10-20, after environment/77-79; earlier tags: git history).  Submit FROM THIS DIRECTORY:
#     export SBATCH_ACCOUNT=<allocation>; cd $WORK/lgpsf-antarctica/results_h1exp/G0_gate && sbatch gate.slurm
# then on the laptop:  results_h1exp/common/sync.sh G0_gate   (Claude compares).
# ONE run (since tag K; Nick, 2026-10-20: the gate modernized to the production configuration): the PAPER's flag block
# (flags.sh FLAGS_COMMON + the B1 sweep's per-run flags) end to end on the ninth-continent mesh, gamma 1e-2, to rel_g 1e-5,
# n = 4, with the economic rebuild rule on its DETERMINISTIC clock (--rebuild-clock 1: a CG iteration costs 1, a build 60),
# so the rebuild schedule and the Newton path are comparable across machines.  It exercises the whole production path under TACC's library mix: the
# CHOLMOD prior, the table fit, ELPA, the own CG, the rule, the line search.  Compared with the laptop run of the same
# command (gate_laptop_n4.ref here) -- see verdict.sh for the criteria.  It replaces tag J's two runs (the PIG golden run
# in an old configuration and a 3-iteration CHOLMOD run).
# VERDICT: verdict.txt, first word RUNNING / PASS / FAIL, read by every Newton job at its start (FAIL -> it exits).
# An early death (env check, crash, walltime) leaves FAIL (the EXIT trap), never RUNNING.
HERE="$WORK/lgpsf-antarctica/results_h1exp/G0_gate"   # NOT $(pwd): Slurm starts the job in the SUBMISSION directory, and job 3589006
                                                       # (2026-10-11), submitted from elsewhere, wrote its verdict and logs there, not here
[ "$(pwd)" = "$HERE" ] || echo "gate: submitted from $(pwd); writing to $HERE (only slurm_*.out stays in the submission directory)"
cd "$HERE" || exit 1
V="$HERE/verdict.txt"
echo "RUNNING job ${SLURM_JOB_ID:-none} since $(date -u +%Y-%m-%dT%H:%M:%SZ)" > "$V"
FINISHED=0
failtrap () { [ "$FINISHED" = 1 ] || echo "FAIL gate job ended early (job ${SLURM_JOB_ID:-none}, $(date -u +%Y-%m-%dT%H:%M:%SZ)): see slurm_*.out" > "$V"; rm -f "${LGA_STRINGS:-}"; }
trap failtrap EXIT
source "$WORK/lgpsf-antarctica/results_h1exp/common/env.sh"    # the tag tree (H since 2026-10-11), modules, checks
trap failtrap EXIT      # env.sh sets its own EXIT trap (strings-file cleanup): re-install ours, which also cleans up
source "$LGA_RES/common/flags.sh"
export OMP_NUM_THREADS=1 MKL_NUM_THREADS=1
cd "$BUILD_DIR/example/antarctica" && mkdir -p data
lga_env_check "$HERE" || exit 1

ibrun -n 4 ./ant_map_solve -o "$(lga_ini antarctica_options_real_h1exp_albmap75.ini)" \
  --PETSc:file "$LGA_RES/common/ini/petsc.neumann_opt_local_tightface_cg" \
  --connfile "$ANT/meshes/ymir_albmap_75_noshelves_ninth.p8c" --reg-alpha 1e-2 $FLAGS_COMMON \
  --pencil-prec 1 --sfn 0 --strategy-stage3-relg 1e-1 --optim-rtol 1e-5 --pencil-seed 20260805 --rebuild-clock 1 \
  > "$HERE/gate_n4.log" 2>&1
FINISHED=1
source "$HERE/verdict.sh"      # sourced: it needs lga_check_config from env.sh
