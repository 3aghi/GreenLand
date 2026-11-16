"""Tangent-space normal-map bake: hi-res mesh (975K tris) -> the decimated low-poly mesh's own UV layout.
The low-poly vertices are a subset of the original ones, so the UV islands are the artists' islands.
glTF convention: +X = increasing u, +Y = image-up (decreasing v), +Z = surface normal."""
import numpy as np
from scipy.spatial import cKDTree
from scipy import ndimage


def bake_normal_map(Pl, Nl, UVl, Il, Ph, Nh, size=2048, extra=None):
    tri = Il.reshape(-1, 3)
    uv = UVl.astype(np.float64)
    px = np.stack([uv[:, 0] * size, uv[:, 1] * size], 1)           # texel coords (row = v * size, glTF top-left origin)
    pos = np.zeros((size, size, 3), np.float32)
    nrm = np.zeros((size, size, 3), np.float32)
    tan = np.zeros((size, size, 3), np.float32)
    btn = np.zeros((size, size, 3), np.float32)
    filled = np.zeros((size, size), bool)
    ex = np.zeros((size, size, extra.shape[1]), np.float32) if extra is not None else None
    for t in tri:
        a, b, c = px[t[0]], px[t[1]], px[t[2]]
        x0 = max(int(np.floor(min(a[0], b[0], c[0]))), 0); x1 = min(int(np.ceil(max(a[0], b[0], c[0]))), size - 1)
        y0 = max(int(np.floor(min(a[1], b[1], c[1]))), 0); y1 = min(int(np.ceil(max(a[1], b[1], c[1]))), size - 1)
        if x1 < x0 or y1 < y0: continue
        den = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(den) < 1e-12: continue
        gx, gy = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
        l1 = ((b[1] - c[1]) * (gx - c[0]) + (c[0] - b[0]) * (gy - c[1])) / den
        l2 = ((c[1] - a[1]) * (gx - c[0]) + (a[0] - c[0]) * (gy - c[1])) / den
        l3 = 1 - l1 - l2
        m = (l1 >= -0.001) & (l2 >= -0.001) & (l3 >= -0.001)
        if not m.any(): continue
        P0, P1, P2 = Pl[t[0]], Pl[t[1]], Pl[t[2]]
        # tangent frame of the triangle (u -> +X, image-up -> +Y)
        d1, d2 = P1 - P0, P2 - P0
        du1, du2 = uv[t[1], 0] - uv[t[0], 0], uv[t[2], 0] - uv[t[0], 0]
        dv1, dv2 = -(uv[t[1], 1] - uv[t[0], 1]), -(uv[t[2], 1] - uv[t[0], 1])   # image-up
        r = du1 * dv2 - du2 * dv1
        if abs(r) < 1e-14: continue
        T = (d1 * dv2 - d2 * dv1) / r
        B = (d2 * du1 - d1 * du2) / r
        ys, xs = np.nonzero(m)
        w1, w2, w3 = l1[m][:, None], l2[m][:, None], l3[m][:, None]
        pos[y0 + ys, x0 + xs] = w1 * P0 + w2 * P1 + w3 * P2
        nrm[y0 + ys, x0 + xs] = w1 * Nl[t[0]] + w2 * Nl[t[1]] + w3 * Nl[t[2]]
        tan[y0 + ys, x0 + xs] = T
        btn[y0 + ys, x0 + xs] = B
        filled[y0 + ys, x0 + xs] = True
        if ex is not None:
            ex[y0 + ys, x0 + xs] = w1 * extra[t[0]] + w2 * extra[t[1]] + w3 * extra[t[2]]
    idx = np.nonzero(filled)
    p = pos[idx]
    n = nrm[idx]; n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
    T = tan[idx]; T = T - n * np.sum(T * n, 1, keepdims=True); T /= np.maximum(np.linalg.norm(T, axis=1, keepdims=True), 1e-9)
    B = np.cross(n, T)
    Bref = btn[idx]
    B *= np.where(np.sum(B * Bref, 1) < 0, -1.0, 1.0)[:, None]          # keep the UV handedness (mirrored islands)
    tree = cKDTree(Ph)
    _, nn = tree.query(p, k=3, workers=-1)
    nh = Nh[nn].mean(axis=1)                                           # 3 nearest hi-res normals: less noise
    nh /= np.maximum(np.linalg.norm(nh, axis=1, keepdims=True), 1e-9)
    ts = np.stack([np.sum(nh * T, 1), np.sum(nh * B, 1), np.sum(nh * n, 1)], 1)
    ts[:, 2] = np.maximum(ts[:, 2], 0.2)
    ts /= np.linalg.norm(ts, axis=1, keepdims=True)
    img = np.zeros((size, size, 3), np.float32)
    img[..., 2] = 1.0
    img[..., 0] = 0.0; img[..., 1] = 0.0
    out = np.zeros((size, size, 3), np.float32); out[..., 2] = 1.0
    out[idx] = ts
    # dilate into the gutters so mip-mapping / filtering never bleeds the empty value
    _, (iy, ix) = ndimage.distance_transform_edt(~filled, return_indices=True)
    out = out[iy, ix]
    rgb = ((out * 0.5 + 0.5) * 255.0 + 0.5).astype(np.uint8)
    if ex is not None:
        ex = ex[iy, ix]
        return rgb, float(filled.mean()), ex
    return rgb, float(filled.mean())
