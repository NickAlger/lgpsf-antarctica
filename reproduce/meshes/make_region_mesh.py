"""Write the netCDF that `ymir_meshsheet` needs to mesh one sub-region of Antarctica.

`ymir_meshsheet` reads exactly four variables -- x1, y1, a thickness field, and a
mask -- and meshes the footprint the mask marks as grounded.  A region is therefore
nothing more than the continental mask zeroed outside it; the netCDF this writes is
`ymir_albmap.nc`'s mask restricted to a disc, alongside the unmodified thickness.

This is the same mechanism `pimask` uses inside `ymir_albmap.nc` for the Pine Island
box, which is how the shipped `ymir_pi_noshelves_*.p8c` meshes were made -- see the
Makefile here.

The solver itself never sees this file: it reads the full continental
`ymir_albmap.nc` and takes the region only from the `.p8c` connectivity.

Usage:
    python make_region_mesh.py --centre -1375 -150 --radius 500 --out r500.nc [--src ymir_albmap.nc]
"""
import argparse
import os
import numpy as np
from scipy.io import netcdf_file

SRC = os.path.join(os.environ.get('YMIR_REPO', os.path.expanduser('~/repos/ymir-uqice')),
                   'example/antarctica/velocitydata/ymir_albmap.nc')
GROUNDED = 1.0


def main():
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--centre', nargs=2, type=float, required=True,
                    metavar=('X', 'Y'), help='disc centre, km (EPSG:3031)')
    ap.add_argument('--radius', type=float, required=True, help='disc radius, km')
    ap.add_argument('--out', required=True, help='output netCDF path')
    ap.add_argument('--src', default=SRC, help='source continental netCDF')
    ap.add_argument('--thickness', default='thke1', help='thickness variable')
    ap.add_argument('--mask', default='mask', help='source mask variable')
    args = ap.parse_args()

    s = netcdf_file(args.src, 'r', mmap=False)
    x = np.array(s.variables['x1'][:], dtype='f4')
    y = np.array(s.variables['y1'][:], dtype='f4')
    thk = np.array(s.variables[args.thickness][:], dtype='f4')
    mask = np.array(s.variables[args.mask][:], dtype='f4')

    cx, cy = args.centre[0] * 1e3, args.centre[1] * 1e3
    X, Y = np.meshgrid(x.astype(float), y.astype(float))
    inside = np.hypot(X - cx, Y - cy) <= args.radius * 1e3
    rmask = np.where(inside, mask, 0.0).astype('f4')

    d = netcdf_file(args.out, 'w')
    d.createDimension('x1', len(x))
    d.createDimension('y1', len(y))
    for name, arr, dims in [('x1', x, ('x1',)), ('y1', y, ('y1',)),
                            ('thke1', thk, ('y1', 'x1')),
                            ('rmask', rmask, ('y1', 'x1'))]:
        v = d.createVariable(name, 'f', dims)
        v[:] = arr
    d.close()

    n = int((rmask == GROUNDED).sum())
    dx = float(np.diff(x[:2])[0])
    cell = (dx / 1e3) ** 2
    print(f'{args.out}: centre ({args.centre[0]:.0f},{args.centre[1]:.0f}) km  '
          f'radius {args.radius:.0f} km  '
          f'{n} grounded cells = {n * cell / 1e6:.3f} Mkm^2')


if __name__ == '__main__':
    main()
