"""Reader for p4est/p8est connectivity files (`.p8c`), the mesh format ymir loads.

Format, from `p4est_connectivity_sink` (ymir-uqice/p4est/src/p4est_connectivity.c:826):

    char   magic8[8]          "p8est\0\0\0"
    char   pkgversion24[24]   p4est version string -- the ONLY build-dependent bytes
    uint64 array10[10]        {ondisk_format, sizeof(topidx), num_vertices, num_trees,
                               num_edges, num_ett, num_corners, num_ctt,
                               tree_attr_bytes, 0}
    double vertices[3*num_vertices]
    topidx tree_to_edge[12*num_trees]      (only if num_edges > 0)
    topidx tree_to_vertex[8*num_trees]
    ...                                    (corners etc.; not needed here)

Two meshes agree iff they agree past byte 32 -- the version string is the only
part that moves between p4est builds.  That is the generator gate in README.md.
"""
import struct
import numpy as np


def read_p8c(path):
    """Return dict with vertices (nv,3) and tree_to_vertex (nt,8)."""
    with open(path, 'rb') as f:
        buf = f.read()
    magic = buf[0:8].rstrip(b'\x00').decode()
    if magic != 'p8est':
        raise ValueError(f'{path}: not a p8est connectivity (magic {magic!r})')
    ver = buf[8:32].rstrip(b'\x00').decode()
    fmt, topsize, nv, nt, ne, nett, nc, nctt, tab, _ = struct.unpack('<10Q', buf[32:112])

    off = 112
    verts = np.frombuffer(buf, dtype='<f8', count=3 * nv, offset=off).reshape(nv, 3)
    off += 24 * nv
    dt = '<i4' if topsize == 4 else '<i8'
    if ne > 0:
        off += 12 * nt * topsize                      # tree_to_edge, skipped
    ttv = np.frombuffer(buf, dtype=dt, count=8 * nt, offset=off).reshape(nt, 8)

    return dict(path=path, version=ver, nv=nv, nt=nt, ne=ne, nc=nc,
                verts=verts, ttv=ttv)


def cell_areas(m):
    """Footprint area of each tree, in m^2 (the sheet is one tree thick)."""
    # p8est local vertex order: the bottom face is 0,1,3,2 counter-clockwise
    q = m['verts'][m['ttv'][:, [0, 1, 3, 2]]][:, :, :2]
    x, y = q[:, :, 0], q[:, :, 1]
    xn, yn = np.roll(x, -1, axis=1), np.roll(y, -1, axis=1)
    return 0.5 * np.abs(np.sum(x * yn - xn * y, axis=1))


def boundary_edges(m):
    """(nb,2,2) array of boundary edge endpoints, in metres.

    An edge of the quad footprint is on the boundary iff exactly one tree owns it.
    """
    from collections import Counter
    q = m['ttv'][:, [0, 1, 3, 2]]
    counts = Counter()
    for k in range(4):
        a, b = q[:, k], q[:, (k + 1) % 4]
        for i, j in zip(a, b):
            counts[(min(i, j), max(i, j))] += 1
    be = np.array([e for e, c in counts.items() if c == 1])
    return m['verts'][be][:, :, :2]


def main(argv):
    print(f'{"mesh":34s} {"cells":>7s} {"verts":>7s} {"area Mkm2":>10s} '
          f'{"cells/Mkm2":>10s} {"cell km2 min":>12s} {"max":>9s}')
    for p in argv:
        m = read_p8c(p)
        a = cell_areas(m)
        A = a.sum() / 1e12
        print(f'{p.split("/")[-1]:34s} {m["nt"]:7d} {m["nv"]:7d} {A:10.3f} '
              f'{m["nt"] / A:10.0f} {a.min() / 1e6:12.2f} {a.max() / 1e6:9.1f}')


if __name__ == '__main__':
    import sys
    main(sys.argv[1:])
