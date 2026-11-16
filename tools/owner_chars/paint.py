"""Provisional vertex colours for characters whose texture files were not supplied (flat stylised palette by body region).
When real textures exist (textures/<Name>/*_basecolor.jpg ...) build_character.py uses them instead and skips this."""
import numpy as np
from rig import BONE_INDEX


def smooth_on_graph(C, A_w, w, iters=6, lam=0.5):
    """Averages colours over welded-graph neighbours so region borders are soft, not hard stair-steps."""
    nv = A_w.shape[0]
    cnt = np.bincount(w, minlength=nv).astype(np.float64)
    Cw = np.zeros((nv, C.shape[1]))
    for k in range(C.shape[1]):
        Cw[:, k] = np.bincount(w, weights=C[:, k], minlength=nv) / cnt
    deg = np.maximum(np.asarray(A_w.sum(1)).ravel(), 1)
    for _ in range(iters):
        Cw = (1 - lam) * Cw + lam * (A_w @ Cw) / deg[:, None]
    return Cw[w]


def hexc(h):
    h = h.lstrip('#'); return np.array([int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)])


def srgb_to_lin(c): return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def paint(P, N, Wv, J, L, pal, A_w, w):
    H = L["height"]
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    n = len(P)
    cloth = srgb_to_lin(hexc(pal["cloth"])); skin = srgb_to_lin(hexc(pal["skin"])); hair = srgb_to_lin(hexc(pal["hair"]))
    boots = srgb_to_lin(hexc(pal["boots"])); trim = srgb_to_lin(hexc(pal.get("trim", pal["cloth"])))
    C = np.tile(cloth, (n, 1))
    wd = lambda *bs: sum(Wv[:, BONE_INDEX[b]] for b in bs)
    head_w = wd("head", "hair", "neck")
    # hair: everything bound to the head/hair bones above the jaw that is not the face
    jaw = (L["head_y"] + 0.012) * H
    face = (y > jaw) & (y < (L["head_y"] + 0.105) * H) & (z < 0.0) & (np.abs(x) < 0.062 * H / 1.7 * 1.0)
    neck = (y > (L["neck_y"] - 0.01) * H) & (y <= jaw) & (np.abs(x) < 0.06) & (z > -0.07)
    hair_m = (head_w > 0.5) & (y > L["neck_y"] * H) & ~face & ~neck
    # hands, legs (girls), feet
    hands = wd("hand_l", "hand_r") > 0.5
    shin_leg = wd("leg_l", "leg_r", "shin_l", "shin_r") > 0.5
    legs_skin = shin_leg & (y < L.get("skin_leg_top", 0.0) * H) & (y > (L["ankle_y"] + 0.04) * H) if L["gender"] == "female" else np.zeros(n, bool)
    boot_m = (wd("foot_l", "foot_r") > 0.5) | (shin_leg & (y < (L["ankle_y"] + (0.10 if L["gender"] == "female" else 0.22)) * H))
    C[legs_skin] = skin
    C[boot_m] = boots
    C[hands] = skin
    C[neck] = skin
    C[face] = skin
    C[hair_m] = hair
    # hem trim: lowest band of the skirt/coat gets the trim colour
    hem = (y < (L["skirt_hem_y"] + 0.07) * H) & (y > (L["skirt_hem_y"] - 0.02) * H) & (wd("skirt_f", "skirt_b", "skirt_l", "skirt_r") > 0.3)
    C[hem] = trim
    C = smooth_on_graph(C, A_w, w, iters=3, lam=0.5)
    return np.concatenate([C, np.ones((n, 1))], 1)


def _write_uv_atlas(UV, I, values, path, resolution=2048, add_fabric_grain=False):
    """Rasterise per-vertex material values into a deterministic UV atlas (v=0 is the bottom in glTF)."""
    from PIL import Image, ImageDraw
    uv = np.asarray(UV, dtype=np.float64)
    idx = np.asarray(I, dtype=np.int64).reshape(-1, 3)
    val = np.asarray(values, dtype=np.float64)
    image = Image.new("RGB", (resolution, resolution), (24, 24, 24))
    draw = ImageDraw.Draw(image)
    covered = 0
    for tri in idx:
        tri_uv = uv[tri]
        if not np.isfinite(tri_uv).all():
            continue
        pts = [(int(np.clip(u, 0.0, 1.0) * (resolution - 1)),
                int((1.0 - np.clip(v, 0.0, 1.0)) * (resolution - 1))) for u, v in tri_uv]
        area = abs((pts[1][0] - pts[0][0]) * (pts[2][1] - pts[0][1]) -
                   (pts[1][1] - pts[0][1]) * (pts[2][0] - pts[0][0]))
        if area < 0.5:
            continue
        colour = np.clip(np.mean(val[tri], axis=0), 0.0, 1.0)
        rgb = tuple(int(round(float(c) * 255.0)) for c in colour[:3])
        draw.polygon(pts, fill=rgb)
        covered += 1
    if covered == 0:
        raise ValueError("source mesh has no usable UV triangles; refusing to emit a blank atlas")
    if add_fabric_grain:
        arr = np.asarray(image, dtype=np.int16)
        rng = np.random.default_rng(20261116)
        noise = rng.normal(0.0, 1.6, (resolution, resolution, 1))
        yy, xx = np.indices((resolution, resolution))
        weave = (((xx % 9) == 0) | ((yy % 9) == 0)).astype(np.float32) * -1.0
        arr = np.clip(arr + noise + weave[:, :, None], 0, 255).astype(np.uint8)
        image = Image.fromarray(arr, "RGB")
    image.save(path, format="PNG", optimize=True)
    return covered


def write_albedo_atlas(UV, I, COL, path, resolution=2048):
    """Write a 2K albedo atlas from the rig-aware colour regions, with subtle deterministic fabric grain."""
    # COL is linear vertex colour; PNG albedo values are sRGB.
    c = np.clip(np.asarray(COL, dtype=np.float64)[:, :3], 0.0, 1.0)
    srgb = np.where(c <= 0.0031308, c * 12.92, 1.055 * np.power(c, 1.0 / 2.4) - 0.055)
    return _write_uv_atlas(UV, I, srgb, path, resolution, True)


def write_orm_atlas(P, UV, I, Wv, L, path, resolution=2048):
    """Write glTF ORM channels: R=AO, G=roughness, B=metallic; only Golden Lady's cloth is metallic."""
    H = float(L["height"])
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    wd = lambda *bs: sum(Wv[:, BONE_INDEX[b]] for b in bs)
    head_w = wd("head", "hair", "neck")
    jaw = (L["head_y"] + 0.012) * H
    face = (y > jaw) & (y < (L["head_y"] + 0.105) * H) & (z < 0.0) & (np.abs(x) < 0.062 * H / 1.7)
    neck = (y > (L["neck_y"] - 0.01) * H) & (y <= jaw) & (np.abs(x) < 0.06) & (z > -0.07)
    hair = (head_w > 0.5) & (y > L["neck_y"] * H) & ~face & ~neck
    hands = wd("hand_l", "hand_r") > 0.5
    shin_leg = wd("leg_l", "leg_r", "shin_l", "shin_r") > 0.5
    legs_skin = shin_leg & (y < L.get("skin_leg_top", 0.0) * H) & (y > (L["ankle_y"] + 0.04) * H) if L["gender"] == "female" else np.zeros(len(P), bool)
    boots = (wd("foot_l", "foot_r") > 0.5) | (shin_leg & (y < (L["ankle_y"] + (0.10 if L["gender"] == "female" else 0.22)) * H))
    skin = face | neck | hands | legs_skin
    excluded = np.maximum.reduce([skin.astype(np.float32), hair.astype(np.float32), boots.astype(np.float32)])
    cloth = np.clip(1.0 - excluded, 0.0, 1.0)
    metallic = cloth * 0.74 if L.get("uid") == "golden_girl" else np.zeros(len(P), np.float32)
    roughness = np.full(len(P), 0.48, np.float32)
    roughness[cloth > 0.5] = 0.42
    roughness[skin] = 0.56
    roughness[hair] = 0.62
    roughness[boots] = 0.78
    ao = np.ones(len(P), np.float32)
    orm = np.stack([ao, roughness, metallic], axis=1)
    return _write_uv_atlas(UV, I, orm, path, resolution, False)
