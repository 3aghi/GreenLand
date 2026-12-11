"""Face detail texture for Lyra: a multiplier texture (white = plain skin; Godot tints it with the skin-tone colour) painted in UV space
from analytic features evaluated per pixel in 3D (lips, lip line, eye shadow, nostrils, cheeks, pores) - far crisper than vertex colours."""
import math
import numpy as np
from PIL import Image, ImageFilter

def _smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0); return t * t * (3 - 2 * t)

def _noise(n, scale, seed):
    r = np.random.RandomState(seed).rand(scale, scale).astype(np.float32)
    im = Image.fromarray((r * 255).astype(np.uint8)).resize((n, n), Image.BICUBIC)
    return np.asarray(im, dtype=np.float32) / 255.0

def paint(me, vgmasks, lm, skin_rgb, lip_rgb, blush_rgb, path, N=2048, zmin=1.36):
    """me: bpy Mesh with a UV layer; vgmasks: dict name -> per-vertex weight arrays (m_lips); lm: landmarks (eyes list, nostrils list, lip z)."""
    uvl = me.uv_layers.active.data
    co = np.array([v.co[:] for v in me.vertices], dtype=np.float64)
    lips = vgmasks["m_lips"]
    P = np.zeros((N, N, 3), np.float32); L = np.zeros((N, N), np.float32); valid = np.zeros((N, N), bool)
    for poly in me.polygons:
        vs = list(poly.vertices); li = list(poly.loop_indices)
        if co[vs][:, 2].mean() < zmin: continue
        for k in range(1, len(vs) - 1):
            ids = (0, k, k + 1)
            uv = np.array([[uvl[li[i]].uv[0] * (N - 1), (1.0 - uvl[li[i]].uv[1]) * (N - 1)] for i in ids])
            x0, y0 = np.floor(uv.min(0)).astype(int) - 1; x1, y1 = np.ceil(uv.max(0)).astype(int) + 1
            x0 = max(x0, 0); y0 = max(y0, 0); x1 = min(x1, N - 1); y1 = min(y1, N - 1)
            if x1 <= x0 or y1 <= y0: continue
            gx, gy = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
            a, b_, c = uv
            den = (b_[1] - c[1]) * (a[0] - c[0]) + (c[0] - b_[0]) * (a[1] - c[1])
            if abs(den) < 1e-9: continue
            w0 = ((b_[1] - c[1]) * (gx - c[0]) + (c[0] - b_[0]) * (gy - c[1])) / den
            w1 = ((c[1] - a[1]) * (gx - c[0]) + (a[0] - c[0]) * (gy - c[1])) / den
            w2 = 1.0 - w0 - w1
            m = (w0 >= -0.02) & (w1 >= -0.02) & (w2 >= -0.02)
            if not m.any(): continue
            p3 = w0[..., None] * co[vs[ids[0]]] + w1[..., None] * co[vs[ids[1]]] + w2[..., None] * co[vs[ids[2]]]
            lw = w0 * lips[vs[ids[0]]] + w1 * lips[vs[ids[1]]] + w2 * lips[vs[ids[2]]]
            sl = (slice(y0, y1 + 1), slice(x0, x1 + 1))
            P[sl][m] = p3[m]; L[sl][m] = lw[m]; valid[sl][m] = True
    skin = np.array(skin_rgb, np.float32); ratio = lambda c: np.minimum(1.0, np.array(c, np.float32) / skin)
    lipm = ratio(lip_rgb); lipl = np.minimum(1.0, lipm * 1.18 + 0.04); blm = ratio(blush_rgb)
    darklip = ratio((0.40, 0.17, 0.18)); nostril = ratio((0.22, 0.14, 0.14)); shadow = np.array([0.91, 0.84, 0.82], np.float32); lidc = np.array([0.90, 0.78, 0.80], np.float32)
    col = np.ones((N, N, 3), np.float32)
    def mix(c, k, tgt): return c * (1 - k[..., None]) + tgt * k[..., None]
    X, Y, Z = P[..., 0], P[..., 1], P[..., 2]
    zm = lm["lip_z"]
    # cheeks and a little warmth on the nose tip
    for s in (1, -1):
        d = np.sqrt((X - s * 0.046) ** 2 + (Z - (lm["eyes"][0][2] - 0.034)) ** 2)
        col = mix(col, 0.50 * np.clip(1 - d / 0.040, 0, 1) ** 1.3, blm)
    # eyes: socket shading, lid shadow, shade under the eye
    for pe in lm["eyes"]:
        dx = X - pe[0]; dz = Z - pe[2]; d = np.sqrt(dx * dx + dz * dz + (Y - pe[1]) ** 2 * 0.3)
        col = mix(col, 0.30 * np.clip(1 - d / 0.030, 0, 1) ** 1.6, shadow)
        up = _smooth(0.004, 0.009, dz) * (1 - _smooth(0.016, 0.026, dz)) * (1 - _smooth(0.014, 0.026, np.abs(dx)))
        col = mix(col, 0.55 * up, lidc)
        un = _smooth(-0.004, -0.010, dz) * (1 - _smooth(-0.022, -0.030, dz)) * (1 - _smooth(0.012, 0.024, np.abs(dx)))
        col = mix(col, 0.25 * un, shadow)
    # nostrils
    for pn in lm["nostrils"]:
        d = np.sqrt((X - pn[0]) ** 2 + (Y - pn[1]) ** 2 + (Z - pn[2]) ** 2)
        col = mix(col, 0.55 * np.clip(1 - d / 0.0050, 0, 1) ** 1.4, nostril)
    # lips
    xr = np.clip(np.abs(X) / 0.027, 0, 1.6)
    zl = zm + 0.0028 * xr ** 2                      # the mouth line curves up toward the corners
    dzr = Z - zl
    hu = 0.0088 * (1 - 0.30 * xr ** 2) + 0.0014 * np.exp(-(X / 0.0045) ** 2)      # upper lip with a small cupid's-bow lift
    hl = 0.0150 * (1 - 0.55 * xr ** 2)
    f = np.where(dzr >= 0, (dzr / np.maximum(hu, 1e-4)) ** 2, (dzr / np.maximum(hl, 1e-4)) ** 2) + xr ** 2 * 0.9
    lw = (1 - _smooth(0.78, 1.0, f)) * (Y < lm["lip_y"] + 0.03)
    win = lw; L = lw        # reuse as the shape mask for the rim / line effects
    col = mix(col, 0.82 * lw, lipm)
    hl = np.exp(-((X / 0.010) ** 2 + ((Z - (zm - 0.0065)) / 0.0042) ** 2)) * lw
    col = mix(col, 0.95 * hl, np.minimum(1.0, lipl * 1.12 + 0.05))
    edge = _smooth(0.0, 0.25, lw) * (1 - _smooth(0.25, 0.6, lw))
    col *= (1 - 0.10 * edge)[..., None]
    nz = _noise(N, 64, 3)
    lines = 0.5 + 0.5 * np.sin(X * 2400.0 + nz * 6.0)
    col *= (1 - 0.04 * lines * lw)[..., None]
    k = np.exp(-((Z - zl) / 0.0010) ** 2) * np.clip(1 - np.abs(X) / 0.027, 0, 1) ** 0.7 * win
    col = mix(col, 0.88 * k, darklip)
    # a scatter of fine freckles across nose and cheeks
    fr = _noise(N, 520, 9)
    fm = np.clip((fr - 0.74) / 0.12, 0, 1)
    area = np.zeros_like(X)
    for s_ in (1, -1):
        area = np.maximum(area, np.clip(1 - np.sqrt((X - s_ * 0.030) ** 2 + (Z - (lm["eyes"][0][2] - 0.030)) ** 2) / 0.034, 0, 1))
    col = mix(col, 0.22 * fm * area, ratio((0.62, 0.40, 0.32)))
    # pores / fine skin variation (darkens only; white stays plain skin)
    fine = _noise(N, 700, 5) * 0.6 + _noise(N, 180, 6) * 0.4
    col *= (0.975 + 0.025 * fine)[..., None]
    col = np.clip(col, 0, 1)
    img = np.ones((N, N, 3), np.float32); img[valid] = col[valid]
    out = Image.fromarray((img * 255 + 0.5).astype(np.uint8))
    # padding: grow the painted islands a few pixels so mip-mapping never bleeds white into the seams
    mask = Image.fromarray((valid * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(9))
    grown = out.filter(ImageFilter.MinFilter(1))
    for _ in range(4):
        blur = out.filter(ImageFilter.MaxFilter(3)); grown = Image.composite(out, blur, Image.fromarray((valid * 255).astype(np.uint8)))
    out.save(path)
