# The meshes the paper cut itself (the four production meshes ship with ymir-uqice), with ymir-uqice's ymir_meshsheet.
#
#   make discs     the area study's four discs (R4): r300, r500, r1000, r2000 at albmap_40's density (--maxaspect 40),
#                  centred on Pine Island Glacier (EPSG:3031, km)
#   make c150      the mesh study's coarsest mesh (R9, "C150"): the production recipe at --maxaspect 150
#   make check     compare them with the checksums of the meshes the runs used
#
# A disc is the continental mask zeroed outside it (make_region_mesh.py); the outline is traced before --maxaspect
# refines (edge length <= maxaspect x thickness), so the same recipe at --maxaspect 75, 50, 40 regenerates the shipped
# albmap_75, _50 and _40 meshes byte for byte.  Each mesh takes under a minute.  Only the p4est version string in the
# 32-byte header can differ between builds; `check` compares the whole file.
YMIR_REPO ?= $(HOME)/repos/ymir-uqice
PY        ?= python
MESHSHEET := $(YMIR_REPO)/arch-opt/example/meshsheet/ymir_meshsheet
NC        := $(YMIR_REPO)/example/antarctica/velocitydata/ymir_albmap.nc
MSFLAGS   := --thick-name thke1 --minheight 200 --smooth 30 --minarea -1 --maxarea -1
CENTRE    := -1375 -150
RES       := ../../results_h1exp

discs: out/r300.p8c out/r500.p8c out/r1000.p8c out/r2000.p8c
c150: out/albmap150_recipe.p8c

out/r%.nc: make_region_mesh.py
	mkdir -p out && $(PY) make_region_mesh.py --src $(NC) --centre $(CENTRE) --radius $* --out $@
out/r%.p8c: out/r%.nc
	cd out && $(MESHSHEET) --netcdf r$*.nc --mask-name rmask $(MSFLAGS) --maxaspect 40 --conn r$* >/dev/null
out/albmap150_recipe.p8c:
	mkdir -p out && cd out && $(MESHSHEET) --netcdf $(NC) --mask-name mask $(MSFLAGS) --maxaspect 150 --conn albmap150_recipe >/dev/null

check:
	cd out && sha256sum --check ../$(RES)/R4_area/inputs/meshes40/CHECKSUMS.sha256 ../$(RES)/R9_mesh/inputs/meshes/CHECKSUMS.sha256

.PHONY: discs c150 check
