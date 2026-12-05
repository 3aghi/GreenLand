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
  "lyra": dict(skin="#c58d68", blush="#c9786a", lips="#b9504f", brow="#2b1b14", eyes="#4a8a7a", hair="#2a1a14", hair2="#4a2f22", hair3="#6b4630",
               under="#2b2a33",
               targets=[  # (target, weight): shaping the face / body
                  ("eyes/l-eye-scale-incr", 0.35), ("eyes/r-eye-scale-incr", 0.35), ("eyes/l-eye-corner2-up", 0.25), ("eyes/r-eye-corner2-up", 0.25),
                  ("mouth/mouth-upperlip-volume-incr", 0.35), ("mouth/mouth-lowerlip-volume-incr", 0.45), ("mouth/mouth-cupidsbow-incr", 0.3),
                  ("nose/nose-scale-vert-decr", 0.2), ("nose/nose-point-up", 0.25), ("nose/nose-nostrils-width-decr", 0.3),
                  ("breast/female-young-averagemuscle-averageweight-maxcup-averagefirmness", 0.8), ("breast/breast-volume-vert-up", 0.25), ("buttocks/buttocks-volume-incr", 1.0), ("hip/hip-scale-horiz-incr", 0.55), ("hip/hip-scale-depth-incr", 0.35), ("hip/hip-waist-down", 0.2)]),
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
    for fs, kind in (([f for f in bm.faces if sel_nip(f)], "nip"), (pan, "pan")):
        geom = bmesh.ops.duplicate(bm, geom=fs)["geom"]
        bm.normal_update()
        if kind == "pan":
            for co, no, kp in (((0, 0, crotch + 0.125), (0, 0, 1), False), ((0, 0, crotch - 0.012), (-0.135, 0, 0.1), True), ((0, 0, crotch - 0.012), (0.135, 0, 0.1), True)):
                cut(geom, co, no, kp); geom = [x for x in geom if x.is_valid]
        fl = [x for x in geom if x.is_valid and isinstance(x, bmesh.types.BMFace)]
        if kind == "pan":      # thong: the back keeps only a narrow strip
            kill = [f for f in fl if f.calc_center_median().y > ymid and abs(f.calc_center_median().x) > 0.016 + 0.05 * max(0.0, f.calc_center_median().z - crotch) / 0.14]
            bmesh.ops.delete(bm, geom=kill, context='FACES_ONLY'); fl = [f for f in fl if f.is_valid]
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
        e = V(to_blender(M.bone_head(sk, v, "eye." + sd), off))
        r = 0.0128
        b.ellipsoid(e, r, r, r, "#f6f3f0", n=20, rings=10, fixed=HEAD)
        b.ellipsoid(e + T(0, -0.0068, 0), 0.0100, 0.0072, 0.0100, "#23483f", n=20, rings=8, fixed=HEAD)
        b.ellipsoid(e + T(0, -0.0078, 0), 0.0084, 0.0064, 0.0084, P["eyes"], n=20, rings=8, fixed=HEAD)
        b.ellipsoid(e + T(0, -0.0105, 0), 0.0050, 0.0042, 0.0050, "#08080b", n=14, rings=6, fixed=HEAD)
        b.ellipsoid(e + T(s * -0.0035, -0.0128, 0.0035), 0.0022, 0.0015, 0.0022, "#ffffff", n=8, rings=4, fixed=HEAD)
        # upper lashes: a dark arc along the lid
        lp = []
        for k in range(7):
            ang = math.radians(168 - k * 21)
            lp.append(e + T(-s * math.cos(ang) * 0.0142 * -1 * -1, -0.0112, math.sin(ang) * 0.0142 + 0.0008))
        rr = [(q, T(0, 0, 0.0016 + 0.0012 * math.sin(i / 6.0 * math.pi)), T(0, 0.0012, 0)) for i, q in enumerate(lp)]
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
                tt = i / (len(pts) - 1); wd = 0.0042 * (1.0 - 0.55 * tt) + 0.0012
                rings.append((p, T(0, 0, wd), T(1 if s > 0 else -1, 0, 0) * 0.0022))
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
        if abs(c.x) > 0.1 or c.z < zt - 0.17: return False
        hl = zt - 0.045 - 0.03 * min(1.0, abs(c.x) / 0.06)
        return c.z > hl if c.y < yfront + 0.04 else c.z > zt - 0.15
    hc = G.rgba(P["hair"]); vm = {}
    for f in bm0.faces:
        if not inside(f): continue
        vs = []
        for vv in f.verts:
            if vv.index not in vm:
                q = b.bm.verts.new(vv.co + vv.normal * 0.0065); b.fixed[q] = HEAD; vm[vv.index] = q
            vs.append(vm[vv.index])
        try:
            nf = b.bm.faces.new(vs)
            for l in nf.loops: l[b.col] = hc
        except ValueError: pass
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
    tie = T(0, yback + 0.02, zt - 0.035)
    # scalp strands, combed from the hairline back to the tie
    for i in range(46):
        a = (i / 45.0 - 0.5) * 2.0; x0 = a * (xside + 0.002)
        z0 = zt - 0.05 - 0.035 * abs(a) ** 1.5
        p = [T(x0, yfront + 0.03 + 0.03 * abs(a), z0), T(x0 * 0.92, yfront + 0.07, zt - 0.012 - 0.02 * abs(a)), T(x0 * 0.7, yc + 0.01, zt + 0.004 - 0.02 * abs(a)),
             T(x0 * 0.35, yback - 0.02, zt - 0.006), T(x0 * 0.1, tie.y - 0.005, tie.z + 0.004)]
        strand(p, 0.0105, 0.004, 0.0024, cols[i % 4], fixed=HEAD)
    # swept fringe over the forehead
    for i in range(16):
        x = -0.062 + i * 0.0072
        p = [T(x * 0.5, yfront + 0.07, zt - 0.006), T(x * 0.95, yfront + 0.025, zt - 0.025), T(x * 1.1 + 0.014, yfront + 0.004, zt - 0.05 - 0.05 * max(0.0, -x) / 0.06 - 0.01),
             T(x * 1.14 + 0.03 + 0.012, yfront + 0.022, zt - 0.082 - 0.035 * max(0.0, x + 0.03) / 0.09)]
        strand(p, 0.0085, 0.0018, 0.0022, cols[i % 4], fixed=HEAD)
    # face-framing locks
    for s_ in (1, -1):
        for k in range(3):
            p = [T(s_ * (xside - 0.003), yc - 0.03 - k * 0.006, zt - 0.06 - k * 0.012), T(s_ * (xside + 0.007 + k * 0.002), yc - 0.036, zt - 0.14), T(s_ * (xside + 0.01 + k * 0.004), yc - 0.03 + k * 0.004, zt - 0.23 - k * 0.01),
                 T(s_ * (xside + 0.004 + k * 0.003), yc - 0.012 + k * 0.005, zt - 0.31 - k * 0.02)]
            strand(p, 0.0075, 0.0018, 0.0022, cols[(k + 1) % 4], fixed=HEAD)
    # the tail: clumps around the tie, layered lengths, waves
    n = 64
    for i in range(n):
        ang = i * 2.399963; rad = 0.006 + 0.03 * ((i * 0.618) % 1.0) ** 0.7
        ox = math.cos(ang) * rad; oy = math.sin(ang) * rad * 0.8
        ph = i * 1.37; L = 0.46 + 0.13 * ((i * 0.37) % 1.0); amp = 0.012 + 0.012 * ((i * 0.53) % 1.0)
        sw = (1 if i % 2 else -1)
        pts = [tie + T(ox * 0.4, oy * 0.4, 0.012), tie + T(ox * 0.5, 0.045 + oy * 0.5, -0.03), tie + T(ox * 1.1 + math.sin(ph) * amp * 0.5, 0.085 + oy, -0.12 + 0.01 * sw)]
        for k, fz in enumerate((0.26, 0.4, 0.55, 0.7)):
            f = min(fz, L / 0.6 * 0.7 / 0.7)
            z = -min(fz * (L / 0.7) + 0.0, L)
            pts.append(tie + T(ox * (1.3 + k * 0.1) + math.sin(ph + k * 1.3) * amp * (1 + k * 0.7), 0.1 + oy * 0.6 - 0.007 * k, z))
        strand(pts, 0.0125 + 0.004 * ((i * 0.29) % 1.0), 0.0016, 0.0036, cols[i % 4], wmid=0.35)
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

def set_mats(objs, mats):
    for o in objs:
        o.data.materials.clear()
        for m in mats: o.data.materials.append(m)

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
    for o in (ob, acc, *hairs.values()): set_mats([o], [skin_m, det_m])
    for p in acc.data.polygons: p.material_index = 1
    for h in hairs.values():
        for p in h.data.polygons: p.material_index = 1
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
    set_mats([ob] + list(hairs.values()), gl_m); prev_mats = None
    G.export_glb(os.path.join(out, pid + ".glb"), [ob, arm])
    for st, h in hairs.items():
        h.hide_viewport = False; h.hide_render = False
        G.export_glb(os.path.join(out, "%s_hair_%s.glb" % (pid, st)), [h, arm])
        h.hide_viewport = True; h.hide_render = True
    set_mats([ob] + list(hairs.values()), [skin_m, det_m])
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
        G.preview(os.path.join(out, f"{pid}_face.png"), yaw_deg=15, size=620, target=(0, 0, 1.5), dist=1.1, lens=85)
        for st, h in hairs.items():
            h.hide_viewport = False; h.hide_render = False
            for yaw, nm in ((0, "f"), (160, "b"), (90, "s")):
                G.preview(os.path.join(out, f"{pid}_h_{st}_{nm}.png"), yaw_deg=yaw, size=620, target=(0, 0, 1.35), dist=1.7, lens=70)
            h.hide_viewport = True; h.hide_render = True
