# The area study (R4 discs, F3) and the mesh study (R9, T5) on albmap_40 -- preparation plan (2026-10-30)

Status: PLAN RECORDED, work starting (laptop).  Decisions (Nick, 2026-10-30): R9's meshes albmap_150 / 75 / 50 with albmap_40's
column from R4c; T5's LGPSF kappa at N = 55 (was 100: the same build then gives T5's build wall and its kappa, and 55 is a rung of
the production ladder; T4 already covers 55 vs 100 on albmap_40); the interpolated beta inputs (~17 MB) may be committed; the
r2000 disc's coordinates on the laptop first, a short TACC job only if it does not fit.  All runs on TACC (the Bebop port is deferred).

## Why the old inputs cannot be used

The discs (results/R4_area/inputs: r300 / r500 / r1000 / r2000 meshes and betas) and R9's inputs (results_h1exp/R9_mesh/inputs,
2026-10-06) were made in the albmap_75 era from the tag G anchor MAP.  Production is now albmap_40 and the MAP of record is the
tag K sweep's gamma 1e-2 run (B1_sweep/g1e-2, 1152 ranks).

## Facts established 2026-10-30

- ymir_meshsheet with the production parameters (`--thick-name thke1 --minheight 200 --smooth 30 --maxaspect A --minarea -1
  --maxarea -1`, mask `mask`) regenerates ymir_albmap_40_noshelves.p8c (A = 40) and ymir_albmap_75_noshelves.p8c (A = 75) byte for
  byte past the 32-byte header, on the laptop.  So the discs at albmap_40's density = the area_scaling recipe with --maxaspect 40.
- The continental albmap_40 coordinates in --save-beta order at the MAP run's rank count: results_h1exp/B3_coords/albmap40/{x,y}.petsc
  (24 nodes, 1152 ranks).  Coordinates of the R9 targets: B3_coords/albmap150 (3 nodes), B3_coords/albmap50 (16 nodes);
  albmap75 in results/R4_area/inputs/coords/albmap75_n192_{x,y}.petsc (192 ranks; the order is rank-count independent, measured on
  r300 and albmap_75; every consuming run re-checks with --write-beta-x/y + tools/verify_order.py).

## Steps

Area study (discs r300 / r500 / r1000 / r2000, centre (-1375, -150) km as before):
1. Cut the four disc meshes at --maxaspect 40 (maintainer's notes, not public: make_region_mesh.py + ymir_meshsheet; the Makefile's MSFLAGS
   with 75 -> 40).  Laptop, seconds.  Record checksums.
2. Their basal coordinates in --save-beta order: ant_map_solve on each disc mesh with --write-beta-x/y (setup only), laptop
   (r2000 ~430 k nodes: TACC 1-2 nodes if the laptop runs out of memory).
3. Restrict the MAP (B1_sweep/g1e-2/beta/beta.petsc) to each disc: tools/restrict_beta.py with B3_coords/albmap40 as the source.
   Check its QC.  -> results_h1exp/R4_area/inputs/ (new meshes + betas; commit, Nick's OK given).
4. R4_area/run.sh: the disc rungs from the new inputs (mesh paths, betas), ranks proportional to size at R4c's load (1,190,403 rows
   on 1152 ranks ~ 1,033 rows per rank), probe counts 10 / 25 / 55 / 100.
5. Laptop smoke on r300 (the sweep at small counts), then the TACC commands.  ~10 SU.

Mesh study (R9: albmap_150 / 75 / 50; albmap_40 = R4c):
6. Interpolate the MAP to the three meshes (restrict_beta.py, source B3_coords/albmap40, targets as above); QC; commit.
7. R9_mesh/run.sh: meshes 150 / 75 / 50 (drop 40: R4c), probe counts 10 / 25 / 55 / 100, MODE lg55 in place of lg100 (kappa of
   LGPSF55 on the GN Hessian by the T4 rule) and reg, node counts proportional to size at R4c's load (~3-4 / 8 / 16), the
   inputs of step 6, --write-beta-x/y in every job (verify_order.py at read-out).  dev/PLAN.md T5: kappa(LGPSF55).
8. Laptop smoke on albmap_150 if it fits (or the ninth mesh for the script path), then the TACC commands.  ~100-200 SU.

## Afterwards

Read-out: F3 (discs + R4c), T5 (the four meshes; build walls by component at N = 55, kappa(REG) / kappa(LGPSF55), qcE, kept rank).

## Progress (2026-10-30)

DONE (area study, steps 1-4): the four discs cut at --maxaspect 40 (checksums;
results_h1exp/R4_area/inputs/meshes40/ holds copies + CHECKSUMS.sha256, the .p8c untracked: copy them to TACC); areas as the
albmap_75 discs (0.279 / 0.703 / 1.781 / 4.328 Mkm2), 5,458 / 16,543 / 43,365 / 162,129 cells; basal nodes 22,285 / 67,383 / 176,339 /
656,211 (coordinates on the LAPTOP, r2000 in 56 s); the MAP restricted (restrict_beta.py; 0-15
nodes outside the hull at <= 0.3 km, bridging 0.1-0.6%, median |interp - nearest| 1e-3 std) -> results_h1exp/R4_area/inputs/beta_r*.petsc
(replacing the albmap_75-era ones; tracked by the existing exception); R4_area/run.sh: the new meshes and betas, ranks 22 / 66 / 171 /
635 on 1 / 2 / 4 / 14 nodes.  NEXT for the discs: a laptop smoke (r300), then copy meshes40/*.p8c to TACC and submit.

BLOCKED (mesh study, step 6) -- Nick decides: the shipped meshes do NOT share a footprint.  Distance from each target node to the
nearest albmap_40 node: albmap_150 >5 km for 20,115 of 170,494 nodes, >20 km for 4,138, max 88.5 km; albmap_75 >5 km 7,312 of
409,545, max 15.9 km; albmap_50 >5 km 14,982 of 805,011, max 16.6 km.  restrict_beta.py blends nodes outside the source hull
against a sentinel (the source min, -10.26): errors up to 12.6 in beta's units at 1,210 albmap_150 nodes (48 on albmap_50, 33 on
albmap_75).  So T5's "fixed domain" premise fails for these meshes as shipped, and the MAP of record cannot define beta on the parts
the albmap_40 mesh does not cover.  Options to weigh: (a) re-generate the coarser meshes with ymir_meshsheet from the SAME footprint
as albmap_40 (only the density parameter changing -- as the discs do; check what --maxaspect does to the footprint); (b) keep the
shipped meshes and fill the uncovered nodes by nearest value (a modelling choice T5 must state); (c) T5 restricted to the common
footprint.  The flawed interpolated inputs were NOT kept (R9_mesh/inputs restored to the 2026-10-06 files).

REVISED the same day (Nick: try (a), (b) as fallback; show him the meshes first).  The footprint diagnosis above was too strong:
the recipe (ymir_meshsheet, mask `mask`, minheight 200, smooth 30) at --maxaspect 150 / 75 / 50 / 40 gives the SAME area,
11.949 Mkm2, and regenerates the shipped albmap_75, _50 and _40 byte for byte -- --maxaspect only refines (edge length <=
maxaspect x thickness), the outline is traced before.  Large node distances in the thick interior are coarse cells (up to 3,300
km2 even on albmap_40), not missing area: measured against the local albmap_40 spacing, albmap_75 / _50 nodes sit at median 0.45,
99% 0.9 spacings; their 33 / 48 outside-hull nodes are boundary nodes <= 1.3 km out (the sentinel blend, not the mesh, made the
errors).  ONLY the shipped albmap_150 differs from the recipe (38,662 cells regenerated vs 40,585 shipped; ~13,000 nodes > 5
spacings away, up to 74 km).  Plan: (a) for albmap_150 = regenerate it from the recipe (same outline); restrict_beta.py to give
outside-hull nodes their nearest source value (instead of the sentinel blend); figures of the meshes for Nick before sign-off.

PAUSED (Nick, 2026-10-30): the figures (maintainer's notes, not public; notation A40 =
production, B<N> = shipped, C<N> = the production recipe at --maxaspect N; C75 = B75 and C50 = B50 byte for byte; only B150 differs,
12.124 vs 11.949 Mkm2) show B150 carrying coastal features that A40 / C150 lack.  Using C150 deletes them, which is also
undesirable.  Nick decides the mesh study's meshes later.  NOT started: the restrict_beta.py nearest-value fill, the disc betas'
redo, C150's coordinates, R9's interpolation and script.  The discs (area study) are ready as committed in bc7f5f9 (smoke + TACC
copy of meshes40/*.p8c still to do); they do not depend on this decision.

RESUMED and DONE (Nick approved the interpolated fields, 2026-10-30; figures in the maintainer's notes, not public):
R9 = C150 (the recipe's albmap_150, results_h1exp/R9_mesh/inputs/meshes/
albmap150_recipe.p8c, untracked + checksum: copy to TACC), B75, B50; the MAP interpolated with restrict_beta.py --outside nearest
(17 / 33 / 48 boundary nodes outside the source hull take their nearest value; |interp - nearest| median ~5e-3 std) ->
R9_mesh/inputs/beta_albmap{150,75,50}.petsc (beta_albmap40 removed: R4c covers albmap_40); R9_mesh/run.sh: these meshes, 3 / 8 /
16 nodes, counts 10 / 25 / 55 / 100, modes sweep reg lg55; PLAN.md T5 kappa(LGPSF55).  The disc betas redone with --outside nearest
too.  NEXT: a laptop smoke of the disc job (r300), then copy the meshes (R4_area/inputs/meshes40/*.p8c, R9_mesh/inputs/meshes/*.p8c)
to TACC and submit (discs ~10-40 SU, R9 ~100-200 SU).

APPROVED (Nick, 2026-10-30): the disc meshes and their restricted MAPs, and
the R9 meshes C150 / B75 / B50 with their interpolated MAPs.  Remaining: the r300 laptop smoke, then
the TACC block (copy the .p8c files, pull, submit).
