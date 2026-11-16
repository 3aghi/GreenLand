"""Shared helpers for the owner-character pipeline (mesh IO, orientation, decimation)."""
import ctypes, struct
import numpy as np
import meshoptimizer as mo
from meshoptimizer import simplifier as _sp

_c = ctypes
_sp.lib.meshopt_simplifyWithAttributes.argtypes = [
    _c.POINTER(_c.c_uint), _c.POINTER(_c.c_uint), _c.c_size_t, _c.POINTER(_c.c_float), _c.c_size_t, _c.c_size_t,
    _c.POINTER(_c.c_float), _c.c_size_t, _c.POINTER(_c.c_float), _c.c_size_t, _c.POINTER(_c.c_ubyte), _c.c_size_t,
    _c.c_float, _c.c_uint, _c.POINTER(_c.c_float)]
_sp.lib.meshopt_simplifyWithAttributes.restype = _c.c_size_t


def load_bin(path):
    """Reads the file written by export_mesh.gd -> positions, normals, uv, indices (numpy)."""
    b = open(path, 'rb').read()
    nv, ni = struct.unpack('<II', b[:8]); o = 8
    P = np.frombuffer(b, np.float32, nv * 3, o).reshape(-1, 3).copy(); o += nv * 12
    N = np.frombuffer(b, np.float32, nv * 3, o).reshape(-1, 3).copy(); o += nv * 12
    UV = np.frombuffer(b, np.float32, nv * 2, o).reshape(-1, 2).copy(); o += nv * 8
    I = np.frombuffer(b, np.int32, ni, o).copy()
    return P, N, UV, I


def to_game_space(P, N, height):
    """Source models face +X with arms along Z. Game convention: front = -Z, arms along X, character's right = +X.
    Rotation of +90 deg about Y: (x, y, z) -> (z, y, -x). Then uniform scale to `height` metres, feet on y = 0."""
    R = np.array([[0, 0, 1], [0, 1, 0], [-1, 0, 0]], np.float32)
    P2 = P @ R.T
    N2 = N @ R.T
    P2 = P2 - np.array([0, P2[:, 1].min(), 0], np.float32)
    k = height / float(P2[:, 1].max())
    P2 *= k
    # centre on x/z by the torso (median of the central 40 % of the height range), not by the arms/skirt tips
    mid = (P2[:, 1] > 0.3 * height) & (P2[:, 1] < 0.7 * height)
    P2[:, 0] -= np.median(P2[mid, 0])
    P2[:, 2] -= np.median(P2[mid, 2])
    return P2.astype(np.float32), N2.astype(np.float32), k


def simplify(P, N, UV, I, target_tris, uv_weight=2.0, normal_weight=0.5):
    """Attribute-aware quadric simplification (meshoptimizer): vertices stay a subset of the originals, so UVs and
    normals are exact and texture seams are kept. Returns (P, N, UV, I) compacted."""
    attrs = np.concatenate([N, UV], 1).astype(np.float32)
    w = np.array([normal_weight] * 3 + [uv_weight] * 2, np.float32)
    dst = np.zeros(len(I), np.uint32)
    err = np.zeros(1, np.float32)
    n = 0
    for opts, terr in ((8, 1.0), (8, 0.05), (0, 0.05), (0, 1.0)):
        n = mo.simplify_with_attributes(dst, I.astype(np.uint32), P, attrs, w, index_count=len(I), vertex_count=len(P),
                                        vertex_positions_stride=12, vertex_attributes_stride=20, attribute_count=5,
                                        target_index_count=int(target_tris) * 3, target_error=terr, options=opts,
                                        result_error=err)
        if n >= 300:
            break
    idx = dst[:n].astype(np.int64)
    used, inv = np.unique(idx, return_inverse=True)
    P, N, UV, I = P[used], N[used], UV[used], inv.astype(np.int64).reshape(-1)
    if len(I) // 3 > target_tris * 1.15:
        # Seam-locked meshes (lots of UV islands) stall; finish with the topology-free simplifier. Vertices are still
        # a subset of the originals so normals / UVs stay exact.
        d2 = np.zeros(len(I), np.uint32); e2 = np.zeros(1, np.float32)
        n2 = mo.simplify_sloppy(d2, I.astype(np.uint32), P, index_count=len(I), vertex_count=len(P),
                                vertex_positions_stride=12, target_index_count=int(target_tris) * 3,
                                target_error=1.0, result_error=e2)
        idx = d2[:n2].astype(np.int64)
        used, inv = np.unique(idx, return_inverse=True)
        P, N, UV, I = P[used], N[used], UV[used], inv.astype(np.int64).reshape(-1)
    return P, N, UV, I
