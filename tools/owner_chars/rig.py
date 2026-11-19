"""Skeleton fitting, automatic skin weights and A-pose baking for the owner characters (see build_character.py)."""
import numpy as np
from scipy.sparse import coo_matrix, csr_matrix, diags
from scipy.sparse.linalg import splu

# bone -> parent. Names follow the existing GreenLand rig contract (tools/rig_scifi_girl.gd): AnimationDriver parts are
# copied onto these bones by RigSync. Extra bones (hand/foot/neck/hair/skirt_*) are optional for RigSync.
BONES = [
    ("root", None), ("pelvis", "root"), ("spine", "pelvis"), ("chest", "spine"), ("neck", "chest"), ("head", "neck"),
    ("hair", "head"),
    ("arm_l", "chest"), ("fore_l", "arm_l"), ("hand_l", "fore_l"),
    ("arm_r", "chest"), ("fore_r", "arm_r"), ("hand_r", "fore_r"),
    ("leg_l", "root"), ("shin_l", "leg_l"), ("foot_l", "shin_l"),
    ("leg_r", "root"), ("shin_r", "leg_r"), ("foot_r", "shin_r"),
    ("skirt_f", "pelvis"), ("skirt_b", "pelvis"), ("skirt_l", "pelvis"), ("skirt_r", "pelvis"),
]
BONE_INDEX = {n: i for i, (n, _) in enumerate(BONES)}


def fit_joints(P, L, arm_down_deg):
    """Joint positions (game space, T-pose) and the A-pose positions after lowering the arms."""
    H = L["height"]
    hx = L["hip_x"] * H
    J = {}
    J["root"] = np.array([0, 0, 0.0])
    J["pelvis"] = np.array([0, L["hip_y"] * H, 0.0])
    J["spine"] = np.array([0, L["waist_y"] * H, 0.0])
    J["chest"] = np.array([0, L["chest_y"] * H, 0.0])
    J["neck"] = np.array([0, L["neck_y"] * H, 0.0])
    J["head"] = np.array([0, L["head_y"] * H, 0.0])
    J["hair"] = J["head"].copy()
    zc = L.get("leg_z", 0.0) * H
    for s, sd in ((-1, "l"), (1, "r")):
        J["leg_" + sd] = np.array([s * hx, L["hip_y"] * H, zc])
        J["shin_" + sd] = np.array([s * hx, L["knee_y"] * H, zc])
        J["foot_" + sd] = np.array([s * hx, L["ankle_y"] * H, zc])
        # arm line from a fit of the arm silhouette (T-pose, arms along +-X)
        m = (s * P[:, 0] > 0.30 * H * 0.9)
        xs = np.abs(P[m, 0]); ys = P[m, 1]
        # median y per x bin, robust against sleeves/cloth hanging below the arm
        bins = np.linspace(xs.min(), xs.max(), 14)
        bx, by = [], []
        for a, b in zip(bins[:-1], bins[1:]):
            q = (xs >= a) & (xs < b)
            if q.sum() > 20:
                bx.append(0.5 * (a + b)); by.append(np.percentile(ys[q], 75))   # upper edge: arm top
        k, c0 = np.polyfit(bx, by, 1)
        tip = float(np.percentile(xs, 99.9))
        ax = L["shoulder_x"] * H
        sh = np.array([s * ax, L["shoulder_y"] * H, 0.0])
        wx = tip - L.get("hand_len", 0.095) * H
        wr = np.array([s * wx, None or (L["shoulder_y"] * H + k * (wx - ax)), 0.0])
        J["arm_" + sd] = sh
        J["wrist_T_" + sd] = wr
        J["elbow_T_" + sd] = 0.5 * (sh + wr)
    # A-pose: rotate each arm (about the shoulder, z axis) so shoulder->wrist points `arm_down_deg` off vertical
    A = {}
    for s, sd in ((-1, "l"), (1, "r")):
        sh = J["arm_" + sd]
        d = J["wrist_T_" + sd] - sh
        ang_now = np.arctan2(d[1], s * d[0])               # angle below/above horizontal (outward = +)
        ang_target = -np.radians(90 - arm_down_deg)        # pointing down, slightly out
        theta = ang_target - ang_now                       # rotation in the x-y plane (outward-positive frame)
        A[sd] = (s, theta)
        ln = np.linalg.norm(d)
        t = np.array([s * np.cos(ang_target), np.sin(ang_target), 0.0])
        J["fore_" + sd] = sh + t * ln * 0.5
        J["hand_" + sd] = sh + t * ln
    return J, A


def _rot_xy(theta, s):
    """Rotation in the x-y plane acting on offsets, mirrored for the left side: angle measured outward-positive."""
    c, sn = np.cos(theta), np.sin(theta)
    # outward-positive frame: u = s*x. Rotation by theta in (u, y).
    return np.array([[c, -s * sn, 0], [s * sn, c, 0], [0, 0, 1]])


def weld_adjacency(P, I):
    key = np.round(P / 1e-5).astype(np.int64)
    _, inv = np.unique(key, axis=0, return_inverse=True)
    w = inv.reshape(-1)
    tri = w[I.reshape(-1, 3)]
    nv = int(w.max()) + 1
    r = np.concatenate([tri[:, 0], tri[:, 1], tri[:, 2]]); c = np.concatenate([tri[:, 1], tri[:, 2], tri[:, 0]])
    A = coo_matrix((np.ones(len(r)), (r, c)), shape=(nv, nv)).tocsr()
    A = ((A + A.T) > 0).astype(np.float64)
    return w, nv, A


def seg_dist(P, a, b):
    ab = b - a
    t = np.clip(((P - a) @ ab) / max(float(ab @ ab), 1e-9), 0, 1)
    return np.linalg.norm(P - (a + t[:, None] * ab), axis=1), t


def compute_weights(P, I, J, L, has_skirt=True):
    """Harmonic skin weights: vertices clearly inside a bone's volume are fixed to it; every other vertex gets the
    harmonic interpolation over the (welded) mesh graph, so cloth that hangs from a limb follows that limb."""
    H = L["height"]
    nb = len(BONES)
    w, nv, A = weld_adjacency(P, I)
    # welded vertex positions (mean) for the source tests
    cnt = np.bincount(w, minlength=nv).astype(np.float64)
    Pw = np.zeros((nv, 3))
    for k in range(3):
        Pw[:, k] = np.bincount(w, weights=P[:, k], minlength=nv) / cnt
    src = np.full(nv, -1, np.int64)
    d_best = np.full(nv, 1e9)

    def claim(mask, bone, score):
        nonlocal src, d_best
        sel = mask & (score < d_best)
        src[sel] = BONE_INDEX[bone]; d_best[sel] = score[sel]

    x, y, z = Pw[:, 0], Pw[:, 1], Pw[:, 2]
    ax = np.abs(x)
    # --- torso chain: central vertical cylinder, middle part of each band (gaps blend)
    bands = [("pelvis", L["hip_y"] - 0.03, L["waist_y"] - 0.01), ("spine", L["waist_y"] + 0.012, L["chest_y"] - 0.012),
             ("chest", L["chest_y"] + 0.012, L["neck_y"] - 0.035), ("head", L["head_y"] + 0.03, 2.0)]
    for name, y0, y1 in bands:
        y0 *= H; y1 *= H
        xr = 0.115 if name != "head" else 0.13
        zr = 0.15 if name != "head" else 0.17
        m = (y > y0) & (y < y1) & (ax < xr) & (np.abs(z) < zr)
        if name == "chest":   # arms start at the shoulder: keep the cylinder inside the deltoid
            m &= ax < L["shoulder_x"] * H * 1.15
        claim(m, name, np.zeros(nv))
    # neck: thin cylinder
    m = (y > (L["neck_y"] + 0.005) * H) & (y < (L["head_y"] + 0.005) * H) & (ax < 0.05) & (np.abs(z) < 0.07)
    claim(m, "neck", np.zeros(nv))
    # --- arms
    for s, sd in ((-1, "l"), (1, "r")):
        sh = J["arm_" + sd]; el = J["elbow_T_" + sd]; wr = J["wrist_T_" + sd]
        tip = np.array([s * (np.abs(P[:, 0]).max()), wr[1] - 0.02, 0])
        away = (s * x) > (sh[0] * s + 0.045 * H * 0.9)
        d1, _ = seg_dist(Pw, sh, el); d2, _ = seg_dist(Pw, el, wr); d3, _ = seg_dist(Pw, wr, tip)
        r_up, r_fo, r_ha = 0.085, 0.075, 0.065
        claim(away & (d1 < r_up), "arm_" + sd, d1)
        claim(away & (d2 < r_fo), "fore_" + sd, d2)
        claim(away & (d3 < r_ha), "hand_" + sd, d3)
    # --- legs (vertical cylinders around each leg axis, below the hip)
    zc = L.get("leg_z", 0.0) * H
    for s, sd in ((-1, "l"), (1, "r")):
        hx = s * L["hip_x"] * H
        dist_ax = np.sqrt((x - hx) ** 2 + (z - zc) ** 2)
        side_ok = (s * x) > 0.0
        r_th = 0.092; r_sh = 0.072; r_ft = 0.085
        hy, ky, ay = L["hip_y"] * H, L["knee_y"] * H, L["ankle_y"] * H
        claim(side_ok & (y > ky + 0.035 * H) & (y < hy - 0.015 * H) & (dist_ax < r_th), "leg_" + sd, dist_ax)
        claim(side_ok & (y > ay + 0.02 * H) & (y < ky - 0.035 * H) & (dist_ax < r_sh), "shin_" + sd, dist_ax)
        claim(side_ok & (y < ay - 0.012 * H) & (dist_ax < r_ft + 0.04), "foot_" + sd, dist_ax)
    # --- solve
    is_src = src >= 0
    free = np.where(~is_src)[0]
    srcs = np.where(is_src)[0]
    Wd = np.zeros((nv, nb))
    Wd[srcs, src[srcs]] = 1.0
    if len(free):
        deg = np.asarray(A.sum(1)).ravel()
        Lap = diags(deg) - A
        Luu = Lap[free][:, free].tocsc()
        Lub = Lap[free][:, srcs]
        rhs = -(Lub @ Wd[srcs])
        lu = splu(Luu + diags(np.full(len(free), 1e-9)).tocsc())
        sol = np.zeros((len(free), nb))
        for k in range(nb):
            if np.any(rhs[:, k] != 0):
                sol[:, k] = lu.solve(rhs[:, k])
        Wd[free] = np.clip(sol, 0, None)
    Wd /= np.maximum(Wd.sum(1, keepdims=True), 1e-9)
    Wv = Wd[w]            # back to per-vertex (seam duplicates share weights)
    return Wv


def add_secondary(P, Wv, J, L, kind):
    """Moves part of the pelvis (and head) weights onto skirt_* / hair bones so cloth and hair can swing independently."""
    H = L["height"]
    n = len(P)
    ip = BONE_INDEX["pelvis"]
    y = P[:, 1]; x = P[:, 0]; z = P[:, 2]
    top = L["skirt_top_y"] * H; hem = L["skirt_hem_y"] * H
    if kind in ("skirt", "coat"):
        depth = np.clip((top - y) / max(top - hem, 1e-6), 0, 1)
        depth = depth * depth * (3 - 2 * depth)
        if kind in ("skirt", "coat"):
            # Cloth outside the leg cylinders must not be dragged by a single leg (streaks / sheets stretched between
            # the legs): hand most of the leg weight to the pelvis, which the depth term then gives to the skirt bones.
            hx = L["hip_x"] * H
            dist = np.minimum(np.hypot(x - hx, z), np.hypot(x + hx, z))
            long_skirt = L.get("skirt_hem_y", 0.3) < 0.25
            # Long gowns need a wider cloth-to-leg clearance zone: move nearby cloth weights toward
            # the pelvis/skirt panels while retaining the narrow inner leg cylinder itself.
            clearance = 0.075 if long_skirt else 0.12
            transition = 0.085 if long_skirt else 0.10
            transfer = 0.97 if long_skirt else 0.85
            outside = np.clip((dist - clearance) / transition, 0, 1) * np.clip((top - y) / 0.05, 0, 1)
            for b in ("leg", "shin", "foot"):
                for sd in ("l", "r"):
                    ib = BONE_INDEX[b + "_" + sd]
                    mv = Wv[:, ib] * outside * transfer
                    Wv[:, ib] -= mv
                    Wv[:, ip] += mv
        # sectors around the vertical axis through the hip: front (-Z), back (+Z), left (-X), right (+X)
        ang = np.arctan2(x, -z)                     # 0 = front, +90deg = right
        sec = np.stack([np.cos(ang) ** 2 * (np.cos(ang) > 0), np.cos(ang) ** 2 * (np.cos(ang) < 0),
                        np.sin(ang) ** 2 * (np.sin(ang) < 0), np.sin(ang) ** 2 * (np.sin(ang) > 0)], 1)
        sec /= np.maximum(sec.sum(1, keepdims=True), 1e-9)
        moved = Wv[:, ip] * depth
        Wv[:, ip] -= moved
        for k, nm in enumerate(["skirt_f", "skirt_b", "skirt_l", "skirt_r"]):
            Wv[:, BONE_INDEX[nm]] += moved * sec[:, k]
    ih = BONE_INDEX["head"]
    ihair = BONE_INDEX["hair"]
    neck = L["neck_y"] * H
    hang = np.clip((neck - y) / (0.22 * H), 0, 1)
    hang = hang * hang * (3 - 2 * hang) * (z > -0.02)         # only hair behind/under the head
    moved = Wv[:, ih] * hang
    Wv[:, ih] -= moved
    Wv[:, ihair] += moved
    return Wv


def bake_apose(P, N, Wv, J, A, L, cloth_gravity=0.6):
    """Rotates the arm-weighted vertices (about the shoulder) from the T-pose into the A-pose. Cloth that hangs far from
    the arm axis (flared sleeves) rotates less so it keeps hanging down instead of folding into the body."""
    P2 = P.copy(); N2 = N.copy()
    for s, sd in ((-1, "l"), (1, "r")):
        _, theta = A[sd]
        wa = sum(Wv[:, BONE_INDEX[b + "_" + sd]] for b in ("arm", "fore", "hand"))
        sh = J["arm_" + sd]
        wr = J["wrist_T_" + sd]
        d_ax, _ = seg_dist(P, sh, wr)
        far = np.clip((d_ax - 0.11) / 0.22, 0, 1) * cloth_gravity       # 0 on the limb, up to cloth_gravity for hanging cloth
        eff = wa * (1.0 - far)
        c, sn = np.cos(theta), np.sin(theta)
        off = P - sh
        u = s * off[:, 0]; yv = off[:, 1]
        # rotate (u, y) by theta*eff (per vertex angle)
        a = theta * eff
        ca, sa = np.cos(a), np.sin(a)
        un = ca * u - sa * yv; yn = sa * u + ca * yv
        newoff = np.stack([s * un, yn, off[:, 2]], 1)
        P2 = np.where((eff > 1e-4)[:, None], sh + newoff, P2)
        nu = s * N[:, 0]; ny = N[:, 1]
        nun = ca * nu - sa * ny; nyn = sa * nu + ca * ny
        N2 = np.where((eff > 1e-4)[:, None], np.stack([s * nun, nyn, N[:, 2]], 1), N2)
    N2 /= np.maximum(np.linalg.norm(N2, axis=1, keepdims=True), 1e-9)
    return P2, N2
