"""Beautiful adult female base body from the CC0 MakeHuman assets -> VRM-bone skinned GLB for GreenLand.
Usage: python mh_build.py <id> [preview]"""
import sys, os, math, json
sys.path.insert(0, os.path.dirname(__file__))
import numpy as np
import bpy, bmesh
from mathutils import Vector as V
import gl_gen as G
import mh_core as M

PRESETS = {
  "lyra": dict(skin="#c58d68", blush="#c9786a", lips="#b9504f", brow="#3a2820", eyes="#4a8a7a", hair="#7a4e30", hair2="#9a6a40", hair3="#c4905a",
               under="#2b2a33",
               targets=[  # (target, weight): shaping the face / body
                  # face: larger open eyes, softer nose, defined cheekbones, fuller but natural lips, slimmer chin
                  ("eyes/l-eye-scale-incr", 0.55), ("eyes/r-eye-scale-incr", 0.55), ("eyes/l-eye-height1-incr", 0.35), ("eyes/r-eye-height1-incr", 0.35),
                  ("eyes/l-eye-height2-incr", 0.3), ("eyes/r-eye-height2-incr", 0.3), ("eyes/l-eye-corner2-up", 0.3), ("eyes/r-eye-corner2-up", 0.3),
                  ("eyes/l-eye-push1-out", 0.2), ("eyes/r-eye-push1-out", 0.2),
                  ("mouth/mouth-upperlip-volume-incr", 0.15), ("mouth/mouth-lowerlip-volume-incr", 0.25), ("mouth/mouth-cupidsbow-incr", 0.35), ("mouth/mouth-scale-horiz-decr", 0.2),
                  ("nose/nose-scale-vert-decr", 0.3), ("nose/nose-scale-horiz-decr", 0.3), ("nose/nose-point-up", 0.25), ("nose/nose-nostrils-width-decr", 0.4), ("nose/nose-width1-decr", 0.3),
                  ("cheek/l-cheek-bones-incr", 0.3), ("cheek/r-cheek-bones-incr", 0.3), ("chin/chin-width-decr", 0.3), ("chin/chin-height-decr", 0.1),
                  ("head/head-oval", 0.4), ("eyebrows/eyebrows-trans-up", 0.3),
                  # body: slim waist, firm shapely hips and glutes, slimmer thighs/calves, elegant arms
                  ("breast/female-young-averagemuscle-averageweight-maxcup-averagefirmness", 0.75), ("breast/breast-volume-vert-up", 0.3), ("breast/breast-dist-incr", 0.15),
                  ("buttocks/buttocks-volume-incr", 0.75), ("pelvis/pelvis-tone-incr", 0.6), ("stomach/stomach-tone-incr", 0.6),
                  ("hip/hip-scale-horiz-incr", 0.3), ("hip/hip-scale-depth-incr", 0.15), ("hip/hip-waist-down", 0.15),
                  ("measure/measure-waist-circ-decr", 1.0), ("measure/measure-thigh-circ-decr", 0.9), ("measure/measure-calf-circ-decr", 0.5), ("measure/measure-knee-circ-decr", 0.4),
                  ("measure/measure-upperarm-circ-decr", 0.35), ("measure/measure-underbust-circ-decr", 0.4), ("torso/torso-vshape-incr", 0.15),
                  ("measure/measure-upperleg-height-incr", 0.3), ("measure/measure-lowerleg-height-incr", 0.3)]),
}
LAYOUT = None

def to_blender(p, off):
    return (p[0], -p[2], p[1] + off)

def build_numpy(P):
    v, vt, faces, fuv, fgroup = M.load_base()
    sk, weights = M.load_rig()
    base = v.copy()
    # macro: young adult woman, average build + the three race blends
    M.apply(v, "macrodetails/universal-female-young-averagemuscle-averageweight", 1.0)
    for r in ("caucasian", "asian", "african"):
        M.apply(v, "macrodetails/%s-female-young" % r, 1.0 / 3)
    for t, w in P["targets"]:
        if w: M.apply(v, t, w)
    return v, vt, faces, fuv, fgroup, sk, weights

def build(pid):
    P = PRESETS[pid]
    v, vt, faces, fuv, fgroup, sk, weights = build_numpy(P)
    off = -float(v[[i for f, g in zip(faces, fgroup) if g == "body" for i in f]][:, 1].min())
    body_f = [(f, u) for f, u, g in zip(faces, fuv, fgroup) if g == "body"]
    used = sorted({i for f, _ in body_f for i in f}); remap = {o: n for n, o in enumerate(used)}
    G.reset()
    me = bpy.data.meshes.new("body")
    co = [to_blender(v[i], off) for i in used]
    me.from_pydata(co, [], [[remap[i] for i in f] for f, _ in body_f])
    me.update()
    ob = bpy.data.objects.new("body", me); bpy.context.collection.objects.link(ob)
    # vertex groups: VRM bones + semantic masks (lips / brows / lids) that survive decimation
    vgw, masks = M.collapse_weights(weights, len(v), ("oris01", "oris02", "oris03", "oris04", "levator"))
    masks["m_lips"] = masks.pop("oris01") + masks.pop("oris02") + masks.pop("oris03") + masks.pop("oris04")
    for name, arr in list(vgw.items()):
        g = ob.vertex_groups.new(name=name)
        for k, i in enumerate(used):
            if arr[i] > 0.001: g.add([k], float(min(1.0, arr[i])), 'REPLACE')
    for name, arr in masks.items():
        g = ob.vertex_groups.new(name=name if name.startswith("m_") else "m_" + name)
        for k, i in enumerate(used):
            if arr[i] > 0.01: g.add([k], float(min(1.0, arr[i])), 'REPLACE')
    # bones
    def jp(name): return V(to_blender(M.joint_pos(sk, v, name), off))
    def bh(b): return V(to_blender(M.bone_head(sk, v, b), off))
    def bt(b): return V(to_blender(M.bone_tail(sk, v, b), off))
    B = [("J_Bip_C_Hips", None, bh("root") + V((0, 0, 0.0)), bt("spine05")),
         ("J_Bip_C_Spine", "J_Bip_C_Hips", bh("spine04"), bt("spine03")),
         ("J_Bip_C_Chest", "J_Bip_C_Spine", bh("spine02"), bt("spine01")),
         ("J_Bip_C_Neck", "J_Bip_C_Chest", bh("neck01"), bt("neck03")),
         ("J_Bip_C_Head", "J_Bip_C_Neck", bh("head"), bt("head"))]
    for sd in ("L", "R"):
        B += [(f"J_Bip_{sd}_UpperArm", "J_Bip_C_Chest", bh(f"upperarm01.{sd}"), bt(f"upperarm02.{sd}")),
              (f"J_Bip_{sd}_LowerArm", f"J_Bip_{sd}_UpperArm", bh(f"lowerarm01.{sd}"), bt(f"lowerarm02.{sd}")),
              (f"J_Bip_{sd}_Hand", f"J_Bip_{sd}_LowerArm", bh(f"wrist.{sd}"), bt(f"finger3-3.{sd}")),
              (f"J_Bip_{sd}_UpperLeg", "J_Bip_C_Hips", bh(f"upperleg01.{sd}"), bt(f"upperleg02.{sd}")),
              (f"J_Bip_{sd}_LowerLeg", f"J_Bip_{sd}_UpperLeg", bh(f"lowerleg01.{sd}"), bt(f"lowerleg02.{sd}")),
              (f"J_Bip_{sd}_Foot", f"J_Bip_{sd}_LowerLeg", bh(f"foot.{sd}"), bt(f"toe3-1.{sd}"))]
    # secondary (jiggle) bones: breasts and glutes, weighted by distance, taken from the bones they replace
    me = ob.data
    bmw = bmesh.new(); bmw.from_mesh(me); dlw = bmw.verts.layers.deform.verify()
    names = {g.name: g.index for g in ob.vertex_groups}
    ymax = max(x.co.y for x in bmw.verts if abs(x.co.x) < 0.2 and -0.2 + off < x.co.z < 0.05 + off + 0.1) if False else None
    crotch0 = -0.0982 + off
    back = [x.co.y for x in bmw.verts if 0.0 < abs(x.co.x) < 0.2 and crotch0 - 0.02 < x.co.z < crotch0 + 0.16]
    yb = max(back)
    sec = []
    for sd, sg in (("L", 1), ("R", -1)):
        h = bh("breast." + sd); t = bt("breast." + sd)
        c = (h + t) * 0.5; c = V((c.x, c.y + 0.012, c.z + 0.004))
        sec.append((f"J_Sec_Breast_{sd}", "J_Bip_C_Chest", c, V((t.x, t.y - 0.03, t.z)), c, 0.125, 1.6, "front"))
        gc = V((sg * 0.083, yb - 0.055, crotch0 + 0.075))
        sec.append((f"J_Sec_Butt_{sd}", "J_Bip_C_Hips", gc, gc + V((0, 0.055, 0)), gc, 0.125, 1.5, "back"))
    for name, par, hd, tl, c, r, pw, side in sec:
        gi = ob.vertex_groups.new(name=name).index
        for vv in bmw.verts:
            d = (vv.co - c).length
            if d >= r: continue
            if side == "front" and vv.co.y > c.y + 0.035: continue
            if side == "back" and vv.co.y < c.y - 0.03: continue
            w = (1.0 - d / r) ** pw * (1.0 if side == "back" else 1.0)
            w = min(0.92, w * 1.35)
            for k in list(vv[dlw].keys()): vv[dlw][k] *= (1.0 - w)
            vv[dlw][gi] = vv[dlw].get(gi, 0.0) + w
        B.append((name, par, hd, tl))
    bmw.to_mesh(me); bmw.free()
    return ob, B, P, v, off, sk

def finish_mesh(ob, ratio):
    bpy.context.view_layer.objects.active = ob
    if ratio < 1.0:
        md = ob.modifiers.new("Decimate", 'DECIMATE'); md.decimate_type = 'COLLAPSE'; md.ratio = ratio; md.use_collapse_triangulate = True
        md.use_symmetry = True; md.symmetry_axis = 'X'
        bpy.ops.object.modifier_apply(modifier="Decimate")

def add_underwear(ob, by, crotch, nip):
    """Minimal conforming cover: two nipple pasties + a small thong-style brief. Everything else stays bare skin so any outfit can sit on the real body."""
    me = ob.data
    bm = bmesh.new(); bm.from_mesh(me); bm.normal_update()
    dl = bm.verts.layers.deform.verify()
    gi = ob.vertex_groups.new(name="m_under").index
    def sel_nip(f):
        c = f.calc_center_median()
        return min((c - V((nip.x, nip.y, nip.z))).length, (c - V((-nip.x, nip.y, nip.z))).length) < 0.036 and c.y < nip.y + 0.05
    pan = [f for f in bm.faces if abs(f.calc_center_median().x) < 0.12 and crotch - 0.06 < f.calc_center_median().z < crotch + 0.16]
    ymid = sum(f.calc_center_median().y for f in pan) / max(1, len(pan))
    def cut(geom, co, no, keep_pos=True):
        g = [x for x in geom if x.is_valid]
        bmesh.ops.bisect_plane(bm, geom=g, plane_co=V(co), plane_no=V(no), clear_inner=keep_pos, clear_outer=not keep_pos)
    pan_f = [f for f in pan if f.calc_center_median().y <= ymid]; pan_b = [f for f in pan if f.calc_center_median().y > ymid]
    plans = {"nip": [], "front": (((0, 0, crotch + 0.125), (0, 0, 1), False), ((0, 0, crotch - 0.012), (-0.135, 0, 0.1), True), ((0, 0, crotch - 0.012), (0.135, 0, 0.1), True)),
             "back": (((0, 0, crotch + 0.125), (0, 0, 1), False), ((0.014, 0, crotch - 0.012), (-0.125, 0, 0.016), True), ((-0.014, 0, crotch - 0.012), (0.125, 0, 0.016), True))}
    for fs, kind in (([f for f in bm.faces if sel_nip(f)], "nip"), (pan_f, "front")):
        geom = bmesh.ops.duplicate(bm, geom=fs)["geom"]
        bm.normal_update()
        for co, no, kp in plans[kind]:
            cut(geom, co, no, kp); geom = [x for x in geom if x.is_valid]
        fl = [x for x in geom if x.is_valid and isinstance(x, bmesh.types.BMFace)]
        vs = {v for f in fl for v in f.verts}
        bm.normal_update()
        for g in vs:
            g.co += g.normal * 0.0032; g[dl][gi] = 1.0
    bm.to_mesh(me); bm.free()

def paint(ob, P):
    """Skin = multiplier colours (white = plain skin, tinted by the material colour in game); the cover pieces carry absolute colours."""
    me = ob.data
    ca = me.color_attributes.new("Col", 'FLOAT_COLOR', 'CORNER'); me.color_attributes.active_color = ca
    vg = {g.name: g.index for g in ob.vertex_groups}
    def w(name, vtx):
        i = vg.get(name)
        if i is None: return 0.0
        for g in vtx.groups:
            if g.group == i: return g.weight
        return 0.0
    skin = V(G.rgba(P["skin"])[:3]); lips = V(G.rgba(P["lips"])[:3]); under = V(G.rgba(P["under"])[:3]); blush = V(G.rgba(P["blush"])[:3])
    ratio = lambda c: V((min(1.0, c.x / skin.x), min(1.0, c.y / skin.y), min(1.0, c.z / skin.z)))
    lipm = ratio(lips); blm = ratio(blush); white = V((1.0, 1.0, 1.0))
    for poly in me.polygons:
        isu = sum(1 for vi in poly.vertices if w("m_under", me.vertices[vi]) > 0.5) >= 2
        poly.material_index = 1 if isu else 0
        for li in poly.loop_indices:
            vtx = me.vertices[me.loops[li].vertex_index]
            if isu: c = under
            else:
                c = white.copy()
                lip = max(0.0, min(1.0, (w("m_lips", vtx) - 0.25) * 3.0)); c = c.lerp(lipm, lip)
                c = c.lerp(blm, min(0.45, w("m_levator", vtx) * 0.9))
                c = c.lerp(blm, min(0.3, w("J_Bip_L_Hand", vtx) * 0.25 + w("J_Bip_R_Hand", vtx) * 0.25))
            ca.data[li].color = (c.x, c.y, c.z, 1.0)

def _noop(): pass

def surface_y(bvh, x, z, from_front=True):
    d = V((0, 1, 0)) if from_front else V((0, -1, 0))
    o = V((x, -2.0 if from_front else 2.0, z))
    hit = bvh.ray_cast(o, d)
    return hit[0].y if hit[0] is not None else None

def accessories(ob, P, B, arm, v, off, sk):
    """eyes, lashes, brows, hair as one extra mesh (own bone binding), then joined to the body."""
    from mathutils.bvhtree import BVHTree
    dg = bpy.context.evaluated_depsgraph_get()
    bvh = BVHTree.FromObject(ob, dg)
    T = lambda *a: V(a)
    HEAD = "J_Bip_C_Head"
    b = G.Builder()
    # eyes
    for sd, s in (("L", 1), ("R", -1)):
        e = V(to_blender(M.bone_head(sk, v, "eye." + sd), off)) + T(0, 0.0012, 0)
        r = 0.0142
        b.ellipsoid(e, r, r, r, "#f6f3f0", n=20, rings=10, fixed=HEAD)
        b.ellipsoid(e + T(0, -0.0078, 0), 0.0086, 0.0066, 0.0086, "#23483f", n=20, rings=8, fixed=HEAD)
        b.ellipsoid(e + T(0, -0.0090, 0), 0.0084, 0.0062, 0.0084, P["eyes"], n=20, rings=8, fixed=HEAD)
        b.ellipsoid(e + T(0, -0.0104, 0), 0.0036, 0.0032, 0.0036, "#08080b", n=14, rings=6, fixed=HEAD)
        b.ellipsoid(e + T(s * -0.0035, -0.0140, 0.0038), 0.0022, 0.0015, 0.0022, "#ffffff", n=8, rings=4, fixed=HEAD)
        # upper lashes: a dark arc along the lid
        lp = []
        for k in range(7):
            ang = math.radians(168 - k * 21)
            lp.append(e + T(-s * math.cos(ang) * 0.0142 * -1 * -1, -0.0112, math.sin(ang) * 0.0142 + 0.0008))
        rr = [(q, T(0, 0, 0.0030 + 0.0016 * math.sin(i / 6.0 * math.pi)), T(0, 0.0016, 0)) for i, q in enumerate(lp)]
        b.loft(rr, "#120c0c", cap0=True, cap1=True, n=4, fixed=HEAD)
        # brows: follow the face surface
        pts = []
        for t in (0.0, 0.25, 0.5, 0.75, 1.0):
            x = s * (0.012 + 0.047 * t); z = e.z + 0.0225 + 0.008 * math.sin(t * math.pi * 0.85) - 0.0105 * t * t
            y = surface_y(bvh, x, z)
            if y is not None: pts.append(T(x, y - 0.0012, z))
        if len(pts) >= 3:
            hh = G.rgba(P["brow"])
            rings = []
            for i, p in enumerate(pts):
                tt = i / (len(pts) - 1); wd = 0.0024 * (1.0 - 0.7 * tt ** 1.5) * (0.55 + 0.9 * min(tt * 4, 1.0)) + 0.0004
                rings.append((p, T(0, 0, wd), T(1 if s > 0 else -1, 0, 0) * 0.0011))
            b.loft(rings, P["brow"], cap0=True, cap1=True, n=6, fixed=HEAD)
    acc = b.finish("acc")
    G.skin_by_distance(acc, arm, b, B)
    return acc

def head_dims(ob):
    from mathutils.bvhtree import BVHTree
    bvh = BVHTree.FromObject(ob, bpy.context.evaluated_depsgraph_get())
    hit = bvh.ray_cast(V((0, 0, 2.2)), V((0, 0, -1)))[0]; zt = hit.z if hit else 1.69
    yb = bvh.ray_cast(V((0, 2, zt - 0.07)), V((0, -1, 0)))[0]; xs = bvh.ray_cast(V((2, 0, zt - 0.08)), V((-1, 0, 0)))[0]
    yf = bvh.ray_cast(V((0, -2, zt - 0.09)), V((0, 1, 0)))[0]
    return dict(zt=zt, yback=yb.y if yb else 0.05, yfront=yf.y if yf else -0.13, xside=xs.x if xs else 0.067)

def build_hair(style, ob, P, arm, B, D):
    """High ponytail: combed-back scalp strands over a lifted scalp cap, a layered wavy tail (skinned to the J_Sec_Hair chain so it swings),
    side-swept fringe, loose face-framing locks and a hair tie."""
    T = lambda *a: V(a)
    HEAD = "J_Bip_C_Head"; zt, yback, yfront, xside = D["zt"], D["yback"], D["yfront"], D["xside"]
    yc = (yback + yfront) / 2
    b = G.Builder(); cols = [P["hair"], P["hair2"], P["hair3"], P["hair2"]]
    bm0 = bmesh.new(); bm0.from_mesh(ob.data); bm0.normal_update()
    def inside(f):
        c = f.calc_center_median()
        if abs(c.x) > 0.1 or c.z < zt - 0.095: return False
        hl = zt - 0.02 - 0.02 * min(1.0, abs(c.x) / 0.06)
        return c.z > hl if c.y < yfront + 0.05 else c.z > zt - 0.095
    hc = G.rgba("#7a4e30"); vm = {}
    for f in bm0.faces:
        if not inside(f): continue
        vs = []
        for vv in f.verts:
            if vv.index not in vm:
                q = b.bm.verts.new(vv.co + vv.normal * 0.0015); b.fixed[q] = HEAD; vm[vv.index] = q
            vs.append(vm[vv.index])
        try:
            nf = b.bm.faces.new(vs)
            for l in nf.loops: l[b.col] = hc
        except ValueError: pass
    from mathutils.bvhtree import BVHTree
    skull = BVHTree.FromBMesh(bm0)
    bm0.free()
    def strand(pts, w0, w1, d, col, tag="hairtail", fixed=None, wmid=None):
        up = []
        for i in range(len(pts) - 1):
            p0 = pts[max(i - 1, 0)]; p1 = pts[i]; p2 = pts[i + 1]; p3 = pts[min(i + 2, len(pts) - 1)]
            for k in range(3):
                t = k / 3.0
                up.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (-p0 + 3 * p1 - 3 * p2 + p3) * t ** 3))
        up.append(pts[-1]); pts = up; m = len(pts); rings = []
        for i, p in enumerate(pts):
            t = i / (m - 1); wd = (w0 + (w1 - w0) * t) * (1.0 + (wmid or 0.0) * math.sin(t * math.pi))
            tan = (pts[min(i + 1, m - 1)] - pts[max(i - 1, 0)]).normalized()
            side = tan.cross(V((0, 1, 0))).normalized() if abs(tan.y) < 0.9 else V((1, 0, 0))
            rings.append((p, side * wd, tan.cross(side).normalized() * d))
        vs = b.loft(rings, col, cap0=False, cap1=True, n=6, tag=None if fixed else tag)
        if fixed:
            for q in vs: b.fixed[q] = fixed
    tie = T(0, yback + 0.022, zt - 0.03)
    hcen = T(0, yc, zt - 0.088); rx, ry, rz = xside + 0.0125, (yback - yfront) / 2 + 0.0125, 0.104
    def rgb(c): return G.rgba(c)
    def mixc(c0, c1, t):
        a_, b_ = rgb(c0), rgb(c1); return tuple(a_[i] + (b_[i] - a_[i]) * t for i in range(4))
    def paint_strand(vs, root, tip, z0, span):
        for q in vs:
            t = max(0.0, min(1.0, (z0 - q.co.z) / span))
            col = mixc(root, tip, t)
            for l in q.link_loops: l[b.col] = col
    def dome(a, sgn):   # point on the skull ellipsoid (top-down parameters a = lateral, s = front(-1) .. back(+1))
        z_f = math.sqrt(max(0.0, 1.0 - a * a - sgn * sgn))
        return T(rx * a, hcen.y + ry * sgn, hcen.z + rz * z_f)
    # combed-back scalp ribbons: overlapping, root-dark to lighter ends, converging on the tie
    # scalp: one continuous sheet over the skull (polar angle from the crown, azimuth around), hairline cut irregularly, strand streaks painted per column
    NA, NT = 260, 30
    def noise(x):
        return 0.5 + 0.28 * math.sin(x * 1.0 + 1.3) + 0.14 * math.sin(x * 2.7 + 0.4) + 0.08 * math.sin(x * 6.1 + 2.0)
    dark, light = (0x4a, 0x2a, 0x18), (0xb4, 0x7c, 0x4a)
    def hexmix(t):
        t = max(0.0, min(1.0, t)); return tuple(((dark[k] + (light[k] - dark[k]) * t) / 255.0) for k in range(3))
    def hairline(al):   # polar-angle limit around the head: 0 = front (face), pi = back
        ar = abs(math.atan2(math.sin(al), math.cos(al)))
        base = 0.84 + 0.8 * min(1.0, ar / 1.25) ** 1.3          # forehead high, temples lower
        if ar > 1.25: base = 1.64 + 0.55 * ((ar - 1.25) / (math.pi - 1.25)) ** 0.8
        peak = -0.06 * math.exp(-(ar / 0.18) ** 2)                # widow's peak
        ear = -0.13 * math.exp(-((ar - 1.66) / 0.15) ** 2)        # keep the ears clear
        jag = 0.012 * math.sin(al * 23.0) + 0.008 * math.sin(al * 51.0)
        return base + peak + ear + jag
    grow = 0.0075
    rows = []
    for i in range(NA):
        al = -math.pi + 2 * math.pi * i / NA            # al = 0 -> front (-y), pi -> back (+y)
        col = []
        lim = hairline(al)
        for j in range(NT + 1):
            th = lim * j / NT
            dx = math.sin(th) * math.sin(al); dy = -math.sin(th) * math.cos(al); dz = math.cos(th)
            dirv = T(dx, dy, dz).normalized()
            hit = skull.ray_cast(hcen + dirv * 0.2, -dirv, 0.2) if j > 0 else (None, None, None, None)
            if hit[0] is None:
                q = T(rx * dx, hcen.y + ry * dy, hcen.z + rz * dz); nrm = T(dx / rx, dy / ry, dz / rz).normalized(); pos = q - nrm * 0.012 + nrm * grow
            else:
                pos = hit[0] + hit[1].normalized() * grow
            col.append(b.bm.verts.new(pos)); b.fixed[col[-1]] = HEAD
        rows.append(col)
    for i in range(NA):
        i2 = (i + 1) % NA
        shade = noise(i * 0.5) * 0.6 + 0.4 * (((i * 2654435761) % 1000) / 1000.0)
        for j in range(NT):
            tt = (j + 0.5) / NT
            c = hexmix(0.12 + 0.55 * shade + 0.25 * tt * tt)
            try:
                f = b.bm.faces.new((rows[i][j], rows[i2][j], rows[i2][j + 1], rows[i][j + 1]))
                for l in f.loops: l[b.col] = (c[0], c[1], c[2], 1.0)
            except ValueError: pass
    uvl = b.bm.loops.layers.uv.verify()
    def card(pts, hw0, hw1, hint, tag=None, fixed=None):
        """Alpha-cut hair card (strand texture): a ribbon along pts, flat to the surface (hint = outward normal)."""
        up = []
        for i in range(len(pts) - 1):
            p0 = pts[max(i - 1, 0)]; p1 = pts[i]; p2 = pts[i + 1]; p3 = pts[min(i + 2, len(pts) - 1)]
            for k in range(3):
                t = k / 3.0
                up.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (-p0 + 3 * p1 - 3 * p2 + p3) * t ** 3))
        up.append(pts[-1]); pts = up; m = len(pts); L = []; R = []
        for i, q in enumerate(pts):
            t = i / (m - 1); tan = (pts[min(i + 1, m - 1)] - pts[max(i - 1, 0)]).normalized()
            hv = hint(q) if callable(hint) else hint
            side = tan.cross(hv); side = side.normalized() if side.length > 1e-6 else V((1, 0, 0))
            w = hw0 + (hw1 - hw0) * t
            L.append(b.bm.verts.new(q - side * w)); R.append(b.bm.verts.new(q + side * w))
        for v_ in L + R:
            if fixed: b.fixed[v_] = fixed
            if tag: b.tags[v_] = tag
        for i in range(m - 1):
            try: f = b.bm.faces.new((L[i], R[i], R[i + 1], L[i + 1]))
            except ValueError: continue
            f.material_index = 1
            for l, (u_, v_) in zip(f.loops, ((0, i / (m - 1)), (1, i / (m - 1)), (1, (i + 1) / (m - 1)), (0, (i + 1) / (m - 1)))):
                l[uvl].uv = (u_, 1.0 - v_); l[b.col] = (1.0, 1.0, 1.0, 1.0)
    out_n = lambda q: (q - hcen).normalized()
    # volume cards over the scalp: grown from the crown, combed back to the tie (two layers)
    for layer, (grow, NS) in enumerate(((0.004, 150), (0.008, 110))):
        for i in range(NS):
            a = (i / (NS - 1.0) - 0.5) * 2.0 * 0.95 + 0.012 * math.sin(i * 9.1 + layer)
            s0 = -math.sqrt(max(0.05, 1.0 - a * a - 0.55 - 0.1 * layer)); s1 = math.sqrt(max(0.05, 1.0 - a * a - 0.30))
            def dm(aa, ss):
                q = dome(aa, ss) - out_n(dome(aa, ss)) * 0.0  ; return q + out_n(q) * grow
            p = [dm(a, s0), dm(a * 0.97, s0 * 0.4), dm(a * 0.9, 0.1), dm(a * 0.75, s1 * 0.7), dm(a * 0.5, s1), T(a * 0.05, tie.y - 0.003, tie.z + 0.006)]
            card(p, 0.011 + 0.003 * ((i * 0.37) % 1.0), 0.006, out_n, fixed=HEAD)
    # soft hairline: cards running down every meridian of the scalp sheet and overhanging its lower edge
    for i in range(0, NA, 3):
        col = rows[i]; al = -math.pi + 2 * math.pi * i / NA; ar = abs(math.atan2(math.sin(al), math.cos(al)))
        js = [3, 9, 16, 22, NT]
        p = [col[j].co.copy() for j in js]
        tan = (p[-1] - p[-2]).normalized(); ext = 0.03 if ar > 1.0 else 0.012
        p.append(p[-1] + tan * ext + V((0, 0.004 if ar > 1.0 else 0.0, -ext * 0.5)))
        card(p, 0.0105 + 0.003 * ((i * 0.37) % 1.0), 0.005, out_n, fixed=HEAD)
    # side-swept fringe: roots at the parting, falling across the forehead
    for i in range(18):
        f_ = i / 17.0; x = 0.024 - 0.095 * f_
        p = [T(0.024 + x * 0.1, yfront + 0.09, zt - 0.002), T(x * 0.8 + 0.016, yfront + 0.034, zt - 0.02),
             T(x * 1.0 + 0.002, yfront + 0.012, zt - 0.05 - 0.02 * f_), T(x * 1.04 - 0.012 - 0.012 * f_, yfront + 0.026, zt - 0.088 - 0.03 * f_),
             T(x * 1.0 - 0.02 - 0.02 * f_, yc - 0.03, zt - 0.115 - 0.02 * f_)]
        card(p, 0.0085, 0.004, out_n, fixed=HEAD)
    # face-framing locks
    for s_ in (1, -1):
        for k in range(3):
            p = [T(s_ * (xside - 0.006), yc - 0.045 - k * 0.005, zt - 0.062 - k * 0.012), T(s_ * (xside + 0.007 + k * 0.002), yc - 0.05, zt - 0.14), T(s_ * (xside + 0.01 + k * 0.003), yc - 0.045, zt - 0.23 - k * 0.012),
                 T(s_ * (xside + 0.003 + k * 0.002), yc - 0.03 + k * 0.004, zt - 0.32 - k * 0.02)]
            card(p, 0.011, 0.002, T(s_, 0, 0), fixed=HEAD)
    # the tail: cards fanned around the tie, shared S-wave, inner ones longer; they swing with the J_Sec_Hair chain
    n = 70
    for i in range(n):
        ang = i * 2.399963; rad = 0.004 + 0.032 * ((i + 0.5) / n) ** 0.6
        ox = math.cos(ang) * rad; oy = math.sin(ang) * rad * 0.75
        Ln = (0.52 + 0.1 * (1.0 - rad / 0.036)) * (0.95 + 0.1 * math.sin(i * 1.7))
        ph = ox * 28.0 + oy * 9.0; pts = []
        for k in range(8):
            t = k / 7.0; ease = t * t * (3 - 2 * t)
            wave = 0.016 * math.sin(2 * math.pi * (t * 1.15) + ph) * (0.3 + t)
            y = 0.012 + 0.092 * math.sin(min(t * 1.5, 1.0) * math.pi * 0.5) - 0.008 * t
            pts.append(tie + T(ox * (0.5 + 1.1 * t) + wave, oy * 0.7 + y, 0.01 - Ln * ease - 0.02 * t))
        card(pts, 0.021 + 0.007 * ((i * 0.29) % 1.0), 0.005, T(math.cos(ang), math.sin(ang), 0), tag="hairtail")
    # hair tie
    b.ellipsoid(tie + T(0, 0.012, -0.004), 0.034, 0.03, 0.014, "#7a2630", n=14, rings=8, fixed=HEAD)
    h = b.finish("hair_" + style)
    G.TAGS.update({"hairtail": ["J_Bip_C_Head", "J_Sec_Hair_1", "J_Sec_Hair_2", "J_Sec_Hair_3", "J_Sec_Hair_4"]})
    G.skin_by_distance(h, arm, b, B)
    return h

def make_mats(pid, P, tinted):
    out = []
    for nm, tint in (("skin", True), ("detail", False)):
        mat = bpy.data.materials.new(f"{pid}_{nm}"); mat.use_nodes = True
        nt = mat.node_tree; bsdf = nt.node_tree if False else nt.nodes["Principled BSDF"]; bsdf.inputs["Roughness"].default_value = 0.55 if nm == "skin" else 0.5
        vc = nt.nodes.new("ShaderNodeVertexColor"); vc.layer_name = "Col"; src = vc.outputs["Color"]
        if tint and tinted:
            mx = nt.nodes.new("ShaderNodeMix"); mx.data_type = 'RGBA'; mx.blend_type = 'MULTIPLY'; mx.inputs[0].default_value = 1.0
            mx.inputs[7].default_value = G.rgba(P["skin"]); nt.links.new(src, mx.inputs[6]); src = mx.outputs[2]
        nt.links.new(src, bsdf.inputs["Base Color"])
        out.append(mat)
    return out

def make_hair_mat(pid):
    import hair_tex
    out = os.path.join(os.path.dirname(__file__), "out"); path = os.path.join(out, "hair_strands.png")
    if not os.path.exists(path): hair_tex.make(path)
    mat = bpy.data.materials.new(pid + "_hair"); mat.use_nodes = True
    nt = mat.node_tree; bsdf = nt.nodes["Principled BSDF"]; bsdf.inputs["Roughness"].default_value = 0.45
    tx = nt.nodes.new("ShaderNodeTexImage"); tx.image = bpy.data.images.load(path); tx.image.alpha_mode = 'STRAIGHT'
    nt.links.new(tx.outputs["Color"], bsdf.inputs["Base Color"]); nt.links.new(tx.outputs["Alpha"], bsdf.inputs["Alpha"])
    try: mat.surface_render_method = 'DITHERED'
    except Exception: pass
    try: mat.blend_method = 'CLIP'
    except Exception: pass
    return mat

def set_mats(objs, mats):
    for o in objs:
        idx = [q.material_index for q in o.data.polygons]       # clear() resets the per-face slots
        o.data.materials.clear()
        for m in mats: o.data.materials.append(m)
        for q, i in zip(o.data.polygons, idx): q.material_index = min(i, len(mats) - 1)

def export(pid, ob, B, v, off, sk, P):
    out = os.path.join(os.path.dirname(__file__), "out"); os.makedirs(out, exist_ok=True)
    D = head_dims(ob); print("head", {k: round(x, 3) for k, x in D.items()})
    tie = V((0, D["yback"] + 0.02, D["zt"] - 0.035)); hb = tie; prev = "J_Bip_C_Head"
    for i, (dy, dz) in enumerate(((0.075, -0.10), (0.105, -0.26), (0.105, -0.42), (0.095, -0.58))):
        nxt = V((0, D["yback"] + dy + 0.02 * (i == 0), D["zt"] - 0.035 + dz))
        B.append((f"J_Sec_Hair_{i+1}", prev, hb.copy(), nxt)); prev = f"J_Sec_Hair_{i+1}"; hb = nxt
    arm = G.make_armature(B, "Armature")
    paint(ob, P)
    ob.parent = arm; mod = ob.modifiers.new("Armature", 'ARMATURE'); mod.object = arm
    acc = accessories(ob, P, B, arm, v, off, sk)
    hairs = {"ponytail": build_hair("ponytail", ob, P, arm, B, D)}
    skin_m, det_m = make_mats(pid, P, True)
    hair_m = make_hair_mat(pid)
    for h in hairs.values(): print('HAIRDBG', len(h.data.uv_layers), sum(1 for q in h.data.polygons if q.material_index == 1), len(h.data.polygons), hair_m.node_tree.nodes['Image Texture'].image.size[:], hair_m.node_tree.nodes['Image Texture'].image.has_data)
    for o in (ob, acc): set_mats([o], [skin_m, det_m])
    for q in acc.data.polygons: q.material_index = 1
    for h in hairs.values(): set_mats([h], [det_m, hair_m])
    for o in [ob, acc] + list(hairs.values()):
        for p in o.data.polygons: p.use_smooth = True
    for h in hairs.values():
        h.parent = arm; m2 = h.modifiers.new("Armature", 'ARMATURE'); m2.object = arm; h.hide_render = True; h.hide_viewport = True
    for g in [g for g in ob.vertex_groups if g.name.startswith("m_")]: ob.vertex_groups.remove(g)
    bpy.ops.object.select_all(action='DESELECT'); ob.select_set(True); acc.select_set(True); bpy.context.view_layer.objects.active = ob
    bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active; ob.name = pid
    # GLB: untinted materials (the game multiplies the skin material by the player's chosen tone)
    gl_m = make_mats(pid, P, False)
    set_mats([ob], gl_m)
    for h in hairs.values(): set_mats([h], [gl_m[1], hair_m])
    G.export_glb(os.path.join(out, pid + ".glb"), [ob, arm])
    for st, h in hairs.items():
        h.hide_viewport = False; h.hide_render = False
        G.export_glb(os.path.join(out, "%s_hair_%s.glb" % (pid, st)), [h, arm])
        h.hide_viewport = True; h.hide_render = True
    set_mats([ob], [skin_m, det_m])
    for h in hairs.values(): set_mats([h], [det_m, hair_m])
    return ob, arm, hairs

if __name__ == "__main__":
    pid = sys.argv[1]
    ob, B, P, v, off, sk = build(pid)
    by = float(M.bone_tail(sk, v, "breast.L")[1] + off); crotch = -0.0982 + off
    from mathutils.bvhtree import BVHTree
    bm0 = bmesh.new(); bm0.from_mesh(ob.data); bm0.verts.ensure_lookup_table()
    ztop = max(x.co.z for x in bm0.verts); yfront = min(x.co.y for x in bm0.verts if x.co.z > ztop - 0.09); bm0.free()
    nipt = V(to_blender(M.bone_tail(sk, v, "breast.L"), off))
    add_underwear(ob, by, crotch, nipt)
    bpy.context.view_layer.objects.active = ob; bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.mesh.separate(type='LOOSE'); bpy.ops.object.mode_set(mode='OBJECT')
    parts = [o for o in bpy.context.scene.objects if o.type == 'MESH' and o.vertex_groups.get("m_under")]
    big = max(parts, key=lambda o: len(o.data.vertices))
    r = float(os.environ.get("RATIO", "0.45"))
    for o in parts:
        finish_mesh(o, r if o is big else 1.0)
    bpy.ops.object.select_all(action='DESELECT')
    for o in parts: o.select_set(True)
    bpy.context.view_layer.objects.active = big; bpy.ops.object.join(); ob = big
    ob, arm, hairs = export(pid, ob, B, v, off, sk, P)
    print("tris", sum(len(p.vertices) - 2 for p in ob.data.polygons))
    if len(sys.argv) > 2:
        out = os.path.join(os.path.dirname(__file__), "out")
        G.preview(os.path.join(out, f"{pid}_bald.png"), yaw_deg=25, size=620, target=(0, 0, 0.9), dist=3.2)
        G.preview(os.path.join(out, f"{pid}_torso.png"), yaw_deg=25, size=620, target=(0, 0, 1.15), dist=1.5, lens=60)
        G.preview(os.path.join(out, f"{pid}_face.png"), yaw_deg=12, size=620, target=(0, 0, 1.505), dist=0.75, lens=85, elev=0.02)
        for st, h in hairs.items():
            h.hide_viewport = False; h.hide_render = False
            for yaw, nm in ((0, "f"), (160, "b"), (90, "s")):
                G.preview(os.path.join(out, f"{pid}_full_{nm}.png"), yaw_deg=yaw, size=620, target=(0, 0, 0.9), dist=3.0)
            G.preview(os.path.join(out, f"{pid}_h_top.png"), yaw_deg=35, size=620, target=(0, 0, 1.55), dist=0.7, lens=70, elev=0.28)
            for yaw, nm in ((0, "f"), (160, "b"), (90, "s")):
                G.preview(os.path.join(out, f"{pid}_h_{st}_{nm}.png"), yaw_deg=yaw, size=620, target=(0, 0, 1.35), dist=1.7, lens=70)
            h.hide_viewport = True; h.hide_render = True
