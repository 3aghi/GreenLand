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
    K = np.zeros(n, np.int64)                       # 0 cloth, 1 skin, 2 hair, 3 boots, 4 trim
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
    K[legs_skin] = 1
    K[boot_m] = 3
    K[hands] = 1
    K[neck] = 1
    K[face] = 1
    K[hair_m] = 2
    # hem trim: lowest band of the skirt/coat gets the trim colour
    hem = (y < (L["skirt_hem_y"] + 0.07) * H) & (y > (L["skirt_hem_y"] - 0.02) * H) & (wd("skirt_f", "skirt_b", "skirt_l", "skirt_r") > 0.3)
    K[hem] = 4
    PAL = np.stack([cloth, skin, hair, boots, trim])
    C = PAL[K]
    paint.last_classes = K
    paint.last_palette = PAL
    C = smooth_on_graph(C, A_w, w, iters=3, lam=0.5)
    return np.concatenate([C, np.ones((n, 1))], 1)
