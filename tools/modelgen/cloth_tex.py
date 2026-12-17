"""Procedural fabric textures for Lyra's garments (numpy). Every pattern is f(U, V) in metres -> (rgb 0..1 HxWx3, height HxW, alpha HxW).
Garments are skins: colour + normal map baked here, UVs generated in outfits.py. Patterns are periodic in the wrap length of their garment
so the back seam is invisible."""
import numpy as np
from scipy.ndimage import gaussian_filter
from PIL import Image

def hexc(h):
    h = h.lstrip("#"); return np.array([int(h[i:i+2], 16) / 255.0 for i in (0, 2, 4)])

def _noise(shape, sigma, seed):
    r = np.random.RandomState(seed).randn(*shape); r = gaussian_filter(r, sigma, mode="wrap"); return r / (r.std() + 1e-9)

def grid(umin, umax, vmin, vmax, ppm):
    w, h = int((umax - umin) * ppm), int((vmax - vmin) * ppm)
    u = umin + (np.arange(w) + 0.5) / ppm; v = vmin + (np.arange(h) + 0.5) / ppm       # row 0 = vmin (Blender image origin is bottom-left)
    return np.meshgrid(u, v)

def knit(U, V):
    """Black ribbed knit: vertical ribs 4 mm, purl stitches, fibre fuzz."""
    rib = 0.5 + 0.5 * np.cos(2 * np.pi * U / 0.004)
    par = np.floor(U / 0.004) % 2
    st = 0.5 + 0.5 * np.cos(2 * np.pi * V / 0.0032 + par * np.pi)
    h = 0.75 * rib + 0.25 * rib * st
    n = _noise(U.shape, 0.8, 1)
    base = hexc("#1b171c")
    b = (0.55 + 0.55 * h) * (1 + 0.07 * n)
    rgb = base[None, None, :] * b[..., None] + 0.02
    return np.clip(rgb, 0, 1), h, None

def tartan(U, V, period=0.96 / 18):
    sett = [(0.36, "#7c1735"), (0.10, "#140f18"), (0.04, "#d9708f"), (0.10, "#140f18"), (0.04, "#ece3dc"), (0.10, "#140f18"), (0.26, "#4d0e24")]
    cum = np.cumsum([s[0] for s in sett]); cum = cum / cum[-1]
    cols = np.array([hexc(s[1]) for s in sett])
    def band(x):
        f = (x / period) % 1.0
        idx = np.searchsorted(cum, f, side="right").clip(0, len(sett) - 1)
        return cols[idx]
    cu, cv = band(U), band(V)
    th = 0.0018
    tw = ((np.floor(U / th) + np.floor(V / th)) % 4) < 2              # 2/2 twill diagonal
    h = tw.astype(float) * 0.7 + 0.3 * _noise(U.shape, 0.7, 2).clip(-1, 1) * 0.5
    rgb = np.where(tw[..., None], cu, cv) * 0.62 + 0.38 * (cu + cv) / 2
    n = _noise(U.shape, 0.9, 3)
    rgb = rgb * (0.9 + 0.12 * tw[..., None]) * (1 + 0.06 * n[..., None])
    return np.clip(rgb, 0, 1), h, None

def denim(U, V, top, hem):
    """Indigo twill denim with a waistband (top = z of the top edge, hem = z of the bottom edge) and orange topstitching."""
    th = 0.0016
    tw = ((np.floor(U / th) + np.floor(V / th)) % 4) < 2
    ind, wh = hexc("#2c4672"), hexc("#7d9bbf")
    n = _noise(U.shape, 0.7, 4); st = _noise(U.shape, (0.3, 6.0), 5)
    rgb = np.where(tw[..., None], ind[None, None, :] * (0.95 + 0.07 * n[..., None]), (0.8 * ind + 0.2 * wh)[None, None, :] * (0.95 + 0.08 * n[..., None]))
    rgb = rgb * (1 + 0.06 * st[..., None])
    wear = np.clip((_noise(U.shape, (2.5, 14), 6) - 1.2) * 0.5, 0, 1) * 0.22
    rgb = rgb * (1 - wear[..., None]) + wh * wear[..., None]
    h = tw.astype(float)
    d_top, d_hem = top - V, V - hem
    band = d_top < 0.026
    rgb = np.where(band[..., None], rgb * 0.82, rgb)
    # seams: stitched lines
    stitch = hexc("#d79a43")
    dash = (np.floor(U / 0.0035) % 2) == 0
    for d, w in ((d_top - 0.026, 0.0011), (d_top - 0.003, 0.0010), (d_hem - 0.012, 0.0010)):
        m = (np.abs(d) < w) & dash
        rgb = np.where(m[..., None], stitch, rgb); h = np.where(m, 1.4, h)
    fray = d_hem < 0.006
    rgb = np.where(fray[..., None], rgb * 0.7 + 0.3 * wh * (0.8 + 0.4 * n[..., None]), rgb)
    return np.clip(rgb, 0, 1), h * 0.7, None

def _lace(U, V, cell):
    """Floral lace motif: rosettes joined by a fine net -> 0..1 coverage."""
    fu, fv = (U / cell) % 1.0 - 0.5, (V / cell) % 1.0 - 0.5
    r = np.hypot(fu, fv); a = np.arctan2(fv, fu)
    petals = np.abs(r - (0.20 + 0.07 * np.cos(6 * a))) < 0.045
    core = r < 0.07
    fu2, fv2 = ((U / cell + 0.5) % 1.0) - 0.5, ((V / cell + 0.5) % 1.0) - 0.5
    r2 = np.hypot(fu2, fv2)
    bud = r2 < 0.09
    net = (np.abs(((fu + fv) * 4) % 1.0 - 0.5) > 0.44) | (np.abs(((fu - fv) * 4) % 1.0 - 0.5) > 0.44)
    return np.clip(petals * 1.0 + core + bud + net * 0.45, 0, 1)

def bra(U, V, zb):
    """Plum satin cups with black floral lace overlay; plain elastic underband (V = z)."""
    sat = hexc("#6a2142"); blk = hexc("#0f0b10"); pink = hexc("#d8708e")
    sheen = _noise(U.shape, (6, 14), 7)
    rgb = sat[None, None, :] * (1 + 0.07 * sheen[..., None]) + 0.03
    lace = _lace(U, V, 0.84 / 54)
    lm = np.clip((lace - 0.35) * 2.2, 0, 1)
    rgb = rgb * (1 - 0.94 * lm[..., None]) + blk * 0.94 * lm[..., None]
    band = V < zb - 0.06
    rgb = np.where(band[..., None], blk[None, None, :] * (1 + 0.1 * sheen[..., None]) + 0.02, rgb)
    line = band & (np.abs(V - (zb - 0.075)) < 0.0012)
    rgb = np.where(line[..., None], pink, rgb)
    # picot edge along the bottom of the band
    return np.clip(rgb, 0, 1), np.where(band, 0.2, lace * 0.8), None

def briefs(U, V, zt):
    """Plum satin briefs with a black floral-lace waistband and a thin pink piping (V = z, zt = top edge)."""
    sat = hexc("#6a2142"); blk = hexc("#0f0b10"); pink = hexc("#d8708e")
    sheen = _noise(U.shape, (6, 14), 11)
    rgb = sat[None, None, :] * (1 + 0.07 * sheen[..., None]) + 0.03
    d = zt - V
    lace = _lace(U, V, 0.5 / 32); lm = np.clip((lace - 0.35) * 2.2, 0, 1)
    band = d < 0.036
    rgb = np.where(band[..., None], rgb * (1 - 0.94 * lm[..., None]) + blk * 0.94 * lm[..., None], rgb)
    line = np.abs(d - 0.036) < 0.0012
    rgb = np.where(line[..., None], pink, rgb)
    return np.clip(rgb, 0, 1), np.where(band, lace * 0.8, 0.0 * d), None

def stocking(U, V, zt, zb):
    """Sheer black thigh-highs: fine knit, reinforced toe-less cuff, wide lace garter band with a scalloped edge (alpha-cut)."""
    n = _noise(U.shape, 0.7, 8)
    w = 0.5 + 0.5 * np.cos(2 * np.pi * U / 0.0022) * np.cos(2 * np.pi * V / 0.0022)
    base = hexc("#1e171b")
    rgb = base[None, None, :] * (0.75 + 0.5 * w[..., None]) * (1 + 0.05 * n[..., None]) + 0.015
    h = w * 0.4
    alpha = np.ones(U.shape)
    lace_h = 0.075
    d = zt - V                                           # distance below the top edge
    in_lace = d < lace_h
    lace = _lace(U, V, 0.5 / 32)
    lrgb = hexc("#14100f")[None, None, :] * (0.5 + 0.5 * lace[..., None]) + hexc("#4a3d44")[None, None, :] * (lace[..., None] ** 2) * 0.9
    # scallops: edge radius varies along U (period 0.5/32*2)
    sc = 0.0075 + 0.0065 * np.cos(2 * np.pi * U / (0.5 / 16))
    alpha = np.where(d < sc * 0.9, 0.0, 1.0)
    rgb = np.where(in_lace[..., None], lrgb, rgb)
    h = np.where(in_lace, lace * 0.9, h)
    trim = (np.abs(d - lace_h) < 0.0018)
    rgb = np.where(trim[..., None], hexc("#050304"), rgb)
    return np.clip(rgb, 0, 1), h, alpha

def normal_from_height(h, ppm, strength=1.0):
    """Tangent-space normal map from a height field (metres/pixel = 1/ppm; height 0..1 ≈ 0.35 mm)."""
    gy, gx = np.gradient(gaussian_filter(h, 0.6))
    s = strength * 0.00035 * ppm
    nx, ny = -gx * s, -gy * s
    nz = np.ones_like(nx); L = np.sqrt(nx ** 2 + ny ** 2 + nz ** 2)
    n = np.stack([nx / L, ny / L, nz / L], -1)
    return (n * 0.5 + 0.5)

def save(path, rgb, alpha=None):
    a = np.clip(rgb, 0, 1)
    if alpha is not None: a = np.concatenate([a, alpha[..., None]], -1)
    a = np.flipud(a)
    Image.fromarray((a * 255 + 0.5).astype(np.uint8)).save(path)

def bake(path, fn, bbox, ppm, normal_strength=1.0):
    U, V = grid(*bbox, ppm)
    rgb, h, alpha = fn(U, V)
    save(path + ".png", rgb, alpha)
    save(path + "_n.png", normal_from_height(h, ppm, normal_strength))
    return path + ".png", path + "_n.png"


def boots(U, V, zt):
    """Black platform lace-up boots: glossy leather grain, white-stitched seams, front lacing, two buckled straps, pale chunky sole (V = z)."""
    n = _noise(U.shape, 0.8, 21)
    grain = _noise(U.shape, 1.1, 22)
    base = hexc("#17141a")
    rgb = base[None, None, :] * (1 + 0.10 * n[..., None]) + 0.012
    h = 0.35 * (grain > 0.4)
    sole = V < 0.026
    rgb = np.where(sole[..., None], hexc("#cfc6bd")[None, None, :] * (0.9 + 0.1 * n[..., None]), rgb)
    h = np.where(sole, 0.1, h)
    welt = (V >= 0.026) & (V < 0.032)
    rgb = np.where(welt[..., None], hexc("#2a2530"), rgb)
    # front lacing: tongue strip + criss-cross laces
    fu = np.abs(U) < 0.016
    rgb = np.where((fu & (V > 0.07))[..., None], hexc("#0d0b0f"), rgb)
    lace = ((np.abs(((U + V) * 70) % 1.0 - 0.5) < 0.1) | (np.abs(((U - V) * 70) % 1.0 - 0.5) < 0.1)) & (np.abs(U) < 0.013) & (V > 0.075)
    rgb = np.where(lace[..., None], hexc("#9b8f86"), rgb); h = np.where(lace, 1.0, h)
    for ez in (0.075, ):
        pass
    # buckled straps (around the leg, two heights below the top edge)
    for zc_ in (zt - 0.05, zt - 0.13):
        strap = np.abs(V - zc_) < 0.011
        rgb = np.where(strap[..., None], hexc("#26212b"), rgb); h = np.where(strap, 0.8, h)
        buckle = (np.abs(U - 0.0) < 0.011) & (np.abs(V - zc_) < 0.0085) & ~(np.abs(U) < 0.0065) | ((np.abs(U) < 0.011) & (np.abs(V - zc_) < 0.0025))
        rgb = np.where(buckle[..., None], hexc("#c9c4bd"), rgb); h = np.where(buckle, 1.6, h)
    # stitching along the top edge
    st = (np.abs(zt - V - 0.008) < 0.0007) & ((np.floor(U / 0.0035) % 2) == 0)
    rgb = np.where(st[..., None], hexc("#9b8f86"), rgb)
    return np.clip(rgb, 0, 1), h, None
