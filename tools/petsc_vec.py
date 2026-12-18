"""Read/write PETSc binary Vec files -- the format ymir's --save-beta,
--load-beta and --write-beta-x/y use, and ymir_ant_beta_interp's I/O.

Layout (all big-endian):
    int32   VEC_FILE_CLASSID = 1211214
    int32   N
    float64 x[N]

The file carries NO coordinates and NO mesh metadata: it is node values in the
basal DOF order, the concatenation of each rank's owned range.  That order is
MEASURED to be the same at every rank count (r300, n = 1/2/3/4, bitwise), because
p8est_partition cuts the Morton-ordered element list without reordering it -- see
verify_order.py.  Either way the file is meaningless without the matching
coordinate vectors from --write-beta-x / --write-beta-y, which is what makes
cross-mesh transfer possible at all.
"""
import numpy as np

VEC_FILE_CLASSID = 1211214


def read_vec(path):
    with open(path, 'rb') as f:
        head = np.frombuffer(f.read(8), dtype='>i4')
        if head[0] != VEC_FILE_CLASSID:
            raise ValueError(f'{path}: classid {head[0]}, expected {VEC_FILE_CLASSID}')
        n = int(head[1])
        v = np.frombuffer(f.read(8 * n), dtype='>f8')
    if v.size != n:
        raise ValueError(f'{path}: header says {n} entries, file holds {v.size}')
    return v.astype(np.float64)


def write_vec(path, v):
    v = np.asarray(v, dtype=np.float64)
    with open(path, 'wb') as f:
        f.write(np.array([VEC_FILE_CLASSID, v.size], dtype='>i4').tobytes())
        f.write(v.astype('>f8').tobytes())
    return path


if __name__ == '__main__':
    import sys
    for p in sys.argv[1:]:
        v = read_vec(p)
        print(f'{p.split("/")[-1]:24s} n={v.size:8d}  '
              f'min {v.min():14.6e}  max {v.max():14.6e}  mean {v.mean():14.6e}')
