"""Beautiful adult female base body from the CC0 MakeHuman assets -> VRM-bone skinned GLB for GreenLand.
Usage: python mh_build.py <id> [preview]"""
import random, sys, os, math, json
sys.path.insert(0, os.path.dirname(__file__))
import numpy as np
import bpy, bmesh
from mathutils import Vector as V
import gl_gen as G
import mh_core as M

PRESETS = {
  "lyra": dict(skin="#c58d68", blush="#c9786a", lips="#c0606a", brow="#7a5236", eyes="#9fb8bd", hair="#7a4e30", hair2="#9a6a40", hair3="#c4905a",
               under="#2b2a33", sculpt=dict(nose_slim=0.46, lips_out=0.015, lips_tall=0.32, cheek_out=0.006, cheek_fwd=0.010, jaw_slim=0.28, chin_back=0.012, chin_up=0.008, socket=0.005, face_narrow=0.07),
               targets=[  # (target, weight): shaping the face / body
                  # face: larger open eyes, softer nose, defined cheekbones, fuller but natural lips, slimmer chin
                  ("eyes/l-eye-scale-incr", 0.55), ("eyes/r-eye-scale-incr", 0.55), ("eyes/l-eye-height1-incr", 0.35), ("eyes/r-eye-height1-incr", 0.35),
                  ("eyes/l-eye-height2-incr", 0.3), ("eyes/r-eye-height2-incr", 0.3), ("eyes/l-eye-corner2-up", 0.3), ("eyes/r-eye-corner2-up", 0.3),
                  ("eyes/l-eye-push1-out", 0.2), ("eyes/r-eye-push1-out", 0.2),
                  ("mouth/mouth-upperlip-volume-incr", 0.3), ("mouth/mouth-lowerlip-volume-incr", 0.4), ("mouth/mouth-cupidsbow-incr", 0.35), ("mouth/mouth-scale-horiz-incr", 0.35),
                  ("nose/nose-scale-vert-decr", 0.3), ("nose/nose-scale-horiz-decr", 0.3), ("nose/nose-point-up", 0.25), ("nose/nose-nostrils-width-decr", 0.4), ("nose/nose-width1-decr", 0.3),
                  ("cheek/l-cheek-bones-incr", 0.5), ("cheek/r-cheek-bones-incr", 0.5), ("chin/chin-width-decr", 0.6), ("chin/chin-height-decr", 0.45), ("chin/chin-prognathism-decr", 0.6), ("chin/chin-jaw-drop-decr", 0.3),
                  ("head/head-oval", 0.5), ("head/head-fat-decr", 0.15), ("eyes/l-eye-corner1-down", 0.2), ("eyes/r-eye-corner1-down", 0.2), ("eyes/l-eye-bag-decr", 0.2), ("eyes/r-eye-bag-decr", 0.2), ("eyebrows/eyebrows-trans-up", 0.1),
                  ("forehead/forehead-scale-vert-decr", 0.45), ("forehead/forehead-temple-decr", 0.2),
                  ("cheek/l-cheek-volume-incr", 0.3), ("cheek/r-cheek-volume-incr", 0.3), ("cheek/l-cheek-inner-incr", 0.15), ("cheek/r-cheek-inner-incr", 0.15),
                  ("eyes/l-eye-eyefold-convex", 0.4), ("eyes/r-eye-eyefold-convex", 0.4), ("eyes/l-eye-eyefold-up", 0.25), ("eyes/r-eye-eyefold-up", 0.25),
                  ("mouth/mouth-lowerlip-height-incr", 0.3), ("mouth/mouth-upperlip-height-incr", 0.2), ("mouth/mouth-philtrum-volume-incr", 0.25), ("mouth/mouth-angles-up", 0.2),
                  ("nose/nose-volume-decr", 0.2), ("nose/nose-point-width-decr", 0.25), ("chin/chin-prominent-decr", 0.5),
                  # body: slim waist, firm shapely hips and glutes, slimmer thighs/calves, elegant arms
                  ("breast/female-young-averagemuscle-averageweight-maxcup-averagefirmness", 1.0), ("breast/breast-volume-vert-up", 0.4), ("breast/breast-dist-incr", 0.25),
                  ("buttocks/buttocks-volume-incr", 1.35), ("pelvis/pelvis-tone-incr", 0.6), ("stomach/stomach-tone-incr", 0.6),
                  ("hip/hip-scale-horiz-incr", 0.75), ("hip/hip-scale-depth-incr", 0.3), ("hip/hip-waist-down", 0.15),
                  ("measure/measure-waist-circ-decr", 1.0), ("measure/measure-thigh-circ-decr", 0.3), ("measure/measure-calf-circ-decr", 0.3), ("measure/measure-knee-circ-decr", 0.4),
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
    if P.get("sculpt"): sculpt_face(v, sk, P["sculpt"])
    return v, vt, faces, fuv, fgroup, sk, weights

def sculpt_face(v, sk, k):
    """Hand-tuned face sculpt on top of the MakeHuman targets (smooth gaussian falloffs around landmarks): slimmer nose, fuller lips, higher cheekbones, tapered jaw."""
    ec = np.asarray(M.bone_head(sk, v, "eye.L"), dtype=float)
    ex, ey, ez = abs(ec[0]), ec[1], ec[2]
    g = lambda d, r: np.exp(-(d / r) ** 2)
    x, y, z = v[:, 0], v[:, 1], v[:, 2]
    head = (y > ey - 0.20) & (y < ey + 0.25)
    front = np.clip((z - (ez - 0.055)) / 0.04, 0.0, 1.0)                    # only the face side, fading toward the ears
    # nose: narrower bridge and wings, a little longer/finer
    wn = head * front * g(y - (ey - 0.040), 0.035) * g(x, 0.032)
    v[:, 0] = x * (1 - k["nose_slim"] * wn)
    # lips: fuller, slightly pushed out, upper lip a bit taller
    ly = ey - 0.083
    wl = head * front * g(y - ly, 0.017) * g(x, 0.034)
    v[:, 2] = z + k["lips_out"] * wl
    v[:, 1] = y + (y - ly) * k["lips_tall"] * wl
    # cheekbones: up/out/forward
    wc = head * front * g(y - (ey - 0.022), 0.030) * g(abs(x) - ex * 1.05, 0.030)
    v[:, 0] = v[:, 0] + np.sign(x) * k["cheek_out"] * wc
    v[:, 2] = v[:, 2] + k["cheek_fwd"] * wc
    # jaw / chin: tapered, softly pointed
    wj = head * np.clip((ey - 0.085 - y) / 0.04, 0.0, 1.0) * np.clip((y - (ey - 0.215)) / 0.03, 0.0, 1.0)
    v[:, 0] = v[:, 0] * (1 - k["jaw_slim"] * wj)
    wch = head * front * g(y - (ey - 0.185), 0.032) * g(x, 0.05)
    v[:, 2] = v[:, 2] - k["chin_back"] * wch
    v[:, 1] = v[:, 1] + k["chin_up"] * wch
    # overall face width a little narrower (front of the head only) so the eyes/lips read larger
    wf = head * front * np.clip((ey + 0.06 - y) / 0.12, 0.0, 1.0)
    v[:, 0] = v[:, 0] * (1 - k["face_narrow"] * wf)
    # eye sockets slightly deeper (brow ridge reads stronger)
    for sx in (1, -1):
        we = head * front * g(y - (ey + 0.012), 0.016) * g(x - sx * ex, 0.028)
        v[:, 2] = v[:, 2] - k["socket"] * we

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
    uvl = me.uv_layers.new(name="UVMap")
    for poly, (f, u) in zip(me.polygons, body_f):
        for li, ui in zip(poly.loop_indices, u):
            uvl.data[li].uv = (float(vt[ui][0]), float(vt[ui][1])) if ui >= 0 else (0.0, 0.0)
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
        keep = ob.vertex_groups.new(name="tmp_keep")      # the head keeps its full resolution (face detail), the body is decimated
        for q in ob.data.vertices:
            keep.add([q.index], max(0.05, min(1.0, (q.co.z - 1.30) / 0.09)), 'REPLACE')
        md.vertex_group = "tmp_keep"; md.vertex_group_factor = 1.0; md.invert_vertex_group = True
        md.use_symmetry = True; md.symmetry_axis = 'X'
        bpy.ops.object.modifier_apply(modifier="Decimate")
        ob.vertex_groups.remove(ob.vertex_groups["tmp_keep"])
    if os.environ.get("HEADSUB", "1") != "0":
        # one extra level of smooth subdivision on the head only: rounder lips/nose/lids, more room for the sculpt and the face texture
        bm = bmesh.new(); bm.from_mesh(ob.data)
        edges = [e for e in bm.edges if e.verts[0].co.z > 1.40 and e.verts[1].co.z > 1.40]
        bmesh.ops.subdivide_edges(bm, edges=edges, cuts=1, use_grid_fill=True, smooth=0.35, use_smooth_even=True)
        bmesh.ops.triangulate(bm, faces=bm.faces[:], quad_method='BEAUTY')
        bm.to_mesh(ob.data); bm.free(); ob.data.update()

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
    for fs, kind in (([f for f in bm.faces if sel_nip(f)], "nip"),):     # the brief is a real garment now (outfits.py "briefs"); the bare body stays skin-coloured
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

def paint(ob, P, lm=None):
    """Skin = multiplier colours (white = plain skin, tinted by the material colour in game); the cover pieces carry absolute colours."""
    me = ob.data
    for a_ in list(me.color_attributes): me.color_attributes.remove(a_)      # exactly one colour attribute, so the GLB has just COLOR_0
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
    lipw = [(me.vertices[i].co, w("m_lips", me.vertices[i])) for i in range(len(me.vertices))]
    lz = [c.z for c, ww in lipw if ww > 0.5]; zm = sum(lz) / len(lz) if lz else None
    dark_lip = ratio(V((0.40, 0.17, 0.18))); nostril = V((0.50, 0.36, 0.34)); socket = V((0.90, 0.86, 0.86)); lidc = V((0.93, 0.86, 0.85))
    for poly in me.polygons:
        isu = sum(1 for vi in poly.vertices if w("m_under", me.vertices[vi]) > 0.5) >= 2
        poly.material_index = 1 if isu else 0
        for li in poly.loop_indices:
            vtx = me.vertices[me.loops[li].vertex_index]
            if isu: c = under
            else:
                c = white.copy()
                c = c.lerp(blm, min(0.3, w("J_Bip_L_Hand", vtx) * 0.25 + w("J_Bip_R_Hand", vtx) * 0.25))      # face detail lives in the UV texture (face_tex.py)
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
    lid_faces = []
    for sd, s in (("L", 1), ("R", -1)):
        e = V(to_blender(M.bone_head(sk, v, "eye." + sd), off)) + T(0, -0.0042, 0)
        r = 0.0172
        b.ellipsoid(e, r, r, r, "#f4f0ec", n=22, rings=12, fixed=HEAD)
        b.ellipsoid(e + T(0, -0.0104, 0), 0.0119, 0.0066, 0.0119, "#2a1c10", n=22, rings=8, fixed=HEAD)
        b.ellipsoid(e + T(0, -0.0117, 0), 0.0109, 0.0062, 0.0109, P["eyes"], n=22, rings=8, fixed=HEAD)
        ir = G.rgba(P["eyes"])
        b.ellipsoid(e + T(0, -0.0122, 0), 0.0082, 0.0058, 0.0082, "#d9c7a0", n=22, rings=6, fixed=HEAD)     # warm collarette ring around the pupil
        b.ellipsoid(e + T(0, -0.0126, 0), 0.0064, 0.0056, 0.0064, "#8fa3a3", n=22, rings=6, fixed=HEAD)
        b.ellipsoid(e + T(0, -0.0132, 0), 0.0048, 0.0032, 0.0048, "#08080b", n=14, rings=6, fixed=HEAD)
        b.ellipsoid(e + T(s * -0.0035, -0.0172, 0.0044), 0.0022, 0.0015, 0.0022, "#fefefe", n=8, rings=4, fixed=HEAD)
        # eyelids: skin-coloured shells over the top and bottom of the ball (skin material, so they follow the skin tone)
        rl = r * 1.11
        def lp_(phi, th): return e + T(s * rl * math.cos(th) * math.sin(phi), -rl * math.cos(th) * math.cos(phi), rl * math.sin(th))
        def edge_up(phi): return math.radians(27 - 20 * (phi / 1.35) ** 2 + 5 * (phi / 1.35))      # upper lid edge: arched, a bit lower at the inner corner
        def edge_lo(phi): return math.radians(-19 + 10 * (phi / 1.35) ** 2)
        NU, NV = 16, 5
        for up in (True, False):
            grid = []
            for i in range(NU + 1):
                phi = -1.35 + 2.7 * i / NU; col = []
                for j in range(NV + 1):
                    t = j / NV
                    th = edge_up(phi) + (math.radians(95) - edge_up(phi)) * t if up else edge_lo(phi) + (math.radians(-95) - edge_lo(phi)) * t
                    q = b.bm.verts.new(lp_(phi, th)); b.fixed[q] = HEAD; col.append(q)
                grid.append(col)
            for i in range(NU):
                for j in range(NV):
                    try: f = b.bm.faces.new((grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]) if up else (grid[i][j], grid[i][j + 1], grid[i + 1][j + 1], grid[i + 1][j]))
                    except ValueError: continue
                    for l in f.loops: l[b.col] = (1.0, 1.0, 1.0, 1.0)
                    lid_faces.append(f)
        # eyeliner along the upper lid edge + lashes that fan out from it
        edge = [lp_(phi, edge_up(phi) + 0.02) for phi in [-1.25 + 2.5 * k / 14 for k in range(15)]]
        rr = [(q, T(0, 0, 0.0011), T(0, -0.0009, 0)) for q in edge]
        b.loft(rr, "#150e0e", cap0=True, cap1=True, n=4, fixed=HEAD)
        rl_ = random.Random(31 + s)
        for k in range(26):
            phi = -1.15 + 2.4 * k / 25; q0 = lp_(phi, edge_up(phi) + 0.025)
            outw = (q0 - e).normalized(); L_ = (0.0050 + 0.0046 * max(0.0, phi / 1.35) + 0.0018 * math.sin(k * 2.3)) * rl_.uniform(0.85, 1.15)
            q1 = q0 + outw * L_ * 0.55 + T(s * 0.0005 * phi, -0.0004, 0.0016); q2 = q0 + outw * L_ + T(s * 0.0016 * phi, -0.0010, 0.0036)
            b.loft([(q0, T(s * 0.00045, 0, 0), T(0, 0.0002, 0)), (q1, T(s * 0.00032, 0, 0), T(0, 0.00014, 0)), (q2, T(s * 0.00008, 0, 0), T(0, 0.00006, 0))], "#120c0c", cap0=False, cap1=True, n=3, fixed=HEAD)
        for k in range(10):     # short, sparse lower lashes
            phi = -0.9 + 2.0 * k / 9; q0 = lp_(phi, edge_lo(phi) - 0.02); outw = (q0 - e).normalized(); L_ = 0.0028 * rl_.uniform(0.8, 1.2)
            q2 = q0 + outw * L_ + T(0, -0.0003, -0.0012)
            b.loft([(q0, T(s * 0.0003, 0, 0), T(0, 0.00015, 0)), (q2, T(s * 0.00006, 0, 0), T(0, 0.00005, 0))], "#2a1a16", cap0=False, cap1=True, n=3, fixed=HEAD)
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
                tt = i / (len(pts) - 1); wd = 0.0027 * (1.0 - 0.75 * tt ** 1.4) * (0.5 + 0.9 * min(tt * 4, 1.0)) + 0.0003
                rings.append((p, T(0, 0, wd), T(1 if s > 0 else -1, 0, 0) * 0.0011))
            b.loft(rings, P["brow"], cap0=True, cap1=True, n=6, fixed=HEAD)
            rb = random.Random(77 + s)
            for k in range(46):     # individual brow hairs: sweep up and outward, thicker toward the inner end
                t = rb.uniform(0.0, 0.97); i = min(len(pts) - 2, int(t * (len(pts) - 1))); fr = t * (len(pts) - 1) - i
                base = pts[i] * (1 - fr) + pts[i + 1] * fr
                base = base + T(0, 0, rb.uniform(-0.0020, 0.0021) * (1.0 - 0.6 * t))
                tip = base + T(s * 0.0042 * rb.uniform(0.7, 1.2), -0.0004, 0.0026 * rb.uniform(0.2, 1.0) * (1 if base.z > pts[i].z else 0.35))
                mid_ = (base + tip) * 0.5 + T(0, -0.0003, 0.0004)
                b.loft([(base, T(0, 0, 0.00034), T(0, 0.0002, 0)), (mid_, T(0, 0, 0.00022), T(0, 0.00016, 0)), (tip, T(0, 0, 0.00006), T(0, 0.00005, 0))], rb.choice([P["brow"], "#5f4129", "#8c6446"]), cap0=False, cap1=True, n=3, fixed=HEAD)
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
    dark, light = (0x8a, 0x5c, 0x32), (0xec, 0xc8, 0x8c)
    def hexmix(t):
        t = max(0.0, min(1.0, t)); return tuple(((dark[k] + (light[k] - dark[k]) * t) / 255.0) for k in range(3))
    def hairline(al):   # polar-angle limit around the head: 0 = front (face), pi = back
        ar = abs(math.atan2(math.sin(al), math.cos(al)))
        u_ = min(1.0, ar / 1.25); base = 0.97 + 0.73 * u_ ** 1.5 * (3 - 2 * u_)     # a rounded arch over the forehead, lower at the temples
        if ar > 1.25: base = 1.70 + 0.62 * ((ar - 1.25) / (math.pi - 1.25)) ** 0.8
        peak = 0.0
        ear = -0.16 * math.exp(-((ar - 1.62) / 0.17) ** 2)        # keep the ears clear
        nape = 0.20 * math.exp(-((ar - math.pi) / 0.55) ** 2)       # soft rounded hairline at the nape (hair reaches a bit lower in the middle)
        jag = 0.0
        return base + peak + ear + jag + nape
    grow = 0.0018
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
            col.append(pos)
        rows.append(col)
    uvl = b.bm.loops.layers.uv.verify()
    def card(pts, hw0, hw1, hint, tag=None, fixed=None, wfun=None, vr=(0.0, 1.0)):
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
            w = (hw0 * wfun(t)) if wfun else hw0 + (hw1 - hw0) * t
            L.append(b.bm.verts.new(q - side * w)); R.append(b.bm.verts.new(q + side * w))
        for v_ in L + R:
            if fixed: b.fixed[v_] = fixed
            if tag: b.tags[v_] = tag
        for i in range(m - 1):
            try: f = b.bm.faces.new((L[i], R[i], R[i + 1], L[i + 1]))
            except ValueError: continue
            f.material_index = 1
            va = vr[0] + (vr[1] - vr[0]) * i / (m - 1); vb = vr[0] + (vr[1] - vr[0]) * (i + 1) / (m - 1)
            for l, (u_, v_) in zip(f.loops, ((0.3, va), (0.45, va), (0.45, vb), (0.3, vb))):
                l[uvl].uv = (u_, 1.0 - v_); l[b.col] = (1.0, 1.0, 1.0, 1.0)
    # ONE continuous hair surface: columns run from the hairline over the skull to the tie and on down a tapered tube (the ponytail)
    NC = 132; UR = 3.0
    def crom(pts, sub):
        up = []
        for i in range(len(pts) - 1):
            p0 = pts[max(i - 1, 0)]; p1 = pts[i]; p2 = pts[i + 1]; p3 = pts[min(i + 2, len(pts) - 1)]
            for k in range(sub):
                t = k / float(sub)
                up.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (-p0 + 3 * p1 - 3 * p2 + p3) * t ** 3))
        up.append(pts[-1]); return up
    def onskull(q, g):
        d_ = (q - hcen); d_ = d_.normalized()
        hit = skull.ray_cast(hcen + d_ * 0.25, -d_, 0.25)
        return (hit[0] + hit[1].normalized() * g) if hit[0] is not None else q + d_ * g
    def rprof(t):
        return (0.033 + 0.009 * math.sin(min(t / 0.25, 1.0) * math.pi * 0.5)) * (1.0 - 0.70 * t ** 2.0)
    cols_v = []; NS = None
    for i in range(NC):
        al = -math.pi + 2 * math.pi * i / NC
        P0 = rows[int(i * NA / NC) % NA][NT]
        grow_ = 0.0090 + 0.004 * abs(math.sin(al)) + 0.0015 * math.sin(al * 5.0) + 0.0008 * math.sin(al * 37.0 + 0.7) + 0.0004 * math.sin(al * 91.0 + 2.1)
        r0 = rprof(0.0)
        tie_p = tie + T(math.sin(al) * r0 * 0.75, -math.cos(al) * r0 * 0.6, 0.010)
        pts = [P0]
        for fr, gm in ((0.22, 0.75), (0.45, 1.45), (0.7, 1.8), (0.88, 1.2)):
            pq = onskull(P0.lerp(tie_p, fr), grow_ * gm)
            pq = pq + T(0.011 * max(0.0, math.cos(al)) * math.sin(fr * math.pi), 0, 0)
            pts.append(pq)
        pts.append(tie_p)
        Ln = 0.56 * (0.97 + 0.05 * math.sin(al * 3.0 + 1.0))
        for k in range(1, 9):
            t = k / 8.0; ease = t * t * (3 - 2 * t) * 0.35 + t * 0.65
            wave = 0.012 * math.sin(2 * math.pi * (t * 1.1) + 0.6) * (0.3 + t)
            y = 0.012 + 0.092 * math.sin(min(t * 1.5, 1.0) * math.pi * 0.5) - 0.008 * t
            r = rprof(t) * (1.0 + 0.05 * math.sin(al * 7.0 + t * 4.0) + 0.05 * math.sin(al * 19.0 + t * 3.0) + 0.03 * math.sin(al * 43.0))
            pts.append(tie + T(math.sin(al) * r * 1.12 + wave, y - math.cos(al) * r * 0.82, 0.01 - Ln * ease - 0.02 * t))
        sm = crom(pts, 4)
        for idx in range(1, 21):      # the spline chords across the convex skull: lift any sample that sank below a safe clearance
            q = sm[idx]; d_ = (q - hcen).normalized()
            hit = skull.ray_cast(hcen + d_ * 0.25, -d_, 0.25)
            if hit[0] is not None:
                gap = (q - hcen).length - (hit[0] - hcen).length
                if gap < 0.0055: sm[idx] = hit[0] + d_ * 0.0055
        cols_v.append(sm)
    NS = len(cols_v[0])
    vv = []
    for i in range(NC):
        sm = cols_v[i]; col = []
        for q in sm:
            v_ = b.bm.verts.new(q); b.tags[v_] = "hairtail"; col.append(v_)
            if len(col) <= 21: b.fixed[v_] = HEAD
        vv.append(col)
    # arc-length v per column
    vpar = []
    for i in range(NC):
        sm = cols_v[i]; cum = [0.0]
        for k in range(1, NS): cum.append(cum[-1] + (sm[k] - sm[k - 1]).length)
        vpar.append([c_ / cum[-1] for c_ in cum])
    for i in range(NC):
        i2 = (i + 1) % NC
        ua, ub = i / NC * UR, (i + 1) / NC * UR
        for k in range(NS - 1):
            try: f = b.bm.faces.new((vv[i][k], vv[i2][k], vv[i2][k + 1], vv[i][k + 1]))
            except ValueError: continue
            f.material_index = 1
            uvs = ((ua, vpar[i][k]), (ub, vpar[i2][k]), (ub, vpar[i2][k + 1]), (ua, vpar[i][k + 1]))
            for l, (u_, v_) in zip(f.loops, uvs):
                l[uvl].uv = (u_, 1.0 - v_); l[b.col] = (1.0, 1.0, 1.0, 1.0)
    # close the tail tip
    tipc = b.bm.verts.new(sum((cols_v[i][-1] for i in range(NC)), V((0, 0, 0))) / NC + T(0, 0, -0.012)); b.tags[tipc] = "hairtail"
    for i in range(NC):
        try: f = b.bm.faces.new((vv[i][-1], vv[(i + 1) % NC][-1], tipc))
        except ValueError: continue
        f.material_index = 1
        for l in f.loops: l[uvl].uv = (0.0, 0.0); l[b.col] = (1.0, 1.0, 1.0, 1.0)
    # a few fine loose wisps along the hairline and temples (breaks the cap-like outline)
    out_n = lambda q: (q - hcen).normalized()
    rng = random.Random(5)
    for k in range(9):
        al_i = rng.choice((-1, 1)) * rng.uniform(0.7, 1.3)
        jj = int((al_i + math.pi) / (2 * math.pi) * NA) % NA
        P0 = rows[jj][NT]
        dirs = T(math.sin(al_i) * 0.03, -math.cos(al_i) * 0.012, 0)
        Lw = rng.uniform(0.025, 0.05)
        p = [onskull(P0 + T(0, 0, 0.004), 0.007), onskull(P0 + dirs * 0.3 + T(0, 0, -0.012), 0.009),
             P0 + dirs * 0.6 + T(rng.uniform(-0.01, 0.01), rng.uniform(-0.004, 0.004), -Lw * 0.6),
             P0 + dirs * 0.8 + T(rng.uniform(-0.016, 0.016), rng.uniform(-0.006, 0.006), -Lw)]
        card(p, 0.0022 + rng.uniform(0, 0.0016), 0.0006, out_n, tag="hairtail", vr=(0.35, 0.75))
    # frayed tip: a few fine strands that extend past the blunt end
    for k in range(34):
        i = rng.randrange(NC); sm = cols_v[i]
        dx = rng.uniform(-0.012, 0.012); dy = rng.uniform(-0.01, 0.01); Lx = rng.uniform(0.02, 0.07)
        p = [sm[int(NS * 0.82)], sm[NS - 6], sm[-1] + T(dx * 0.5, dy * 0.5, -Lx * 0.4), sm[-1] + T(dx, dy, -Lx)]
        card(p, 0.0026 + rng.uniform(0, 0.0014), 0.0005, T(1, 0, 0), tag="hairtail", vr=(0.78, 0.95))
    # two long face-framing locks (round bundles of crossed ribbons) that hang in front of the ears and swing on their own bones
    for s_, nm in ((1, "L"), (-1, "R")):
        for k in range(8):
            th = 2 * math.pi * k / 8.0; ox_ = math.cos(th) * 0.006; oy_ = math.sin(th) * 0.006
            hint = T(s_, 0, 0) if k % 2 == 0 else T(0, -1, 0)
            p = [T(s_ * (xside - 0.022) + ox_, yc - 0.030 + oy_, zt - 0.06),
                 T(s_ * (xside - 0.004) + ox_, yc - 0.048 + oy_, zt - 0.11),
                 T(s_ * (xside + 0.006) + ox_ * 0.8, yc - 0.074 + oy_ * 0.8 + 0.002 * k, zt - 0.22 - 0.005 * (k % 3)),
                 T(s_ * (xside + 0.008) + ox_ * 0.5, yc - 0.100 + oy_ * 0.5 + 0.003 * k, zt - 0.29 - 0.008 * (k % 3)),
                 T(s_ * (xside + 0.007), yc - 0.112 + 0.003 * k, zt - 0.335 - 0.012 * (k % 4))]
            p = [q + T(s_ * 0.0042 * math.sin(i_ * 1.9 + k * 0.9) * (i_ >= 2), 0, 0) for i_, q in enumerate(p)]     # gentle S-wave, like the reference's loose waves
            card(p, 0.0118, 0.0020, hint, tag="lock" + nm, vr=(0.22, 0.85))
        G.TAGS["lock" + nm] = ["J_Bip_C_Head", "J_Sec_Lock%s_1" % nm, "J_Sec_Lock%s_2" % nm]
    # hair tie
    b.ellipsoid(tie + T(0, 0.012, -0.006), 0.039, 0.033, 0.0075, "#4a2d26", n=14, rings=8, fixed=HEAD)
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
    out = os.path.join(os.path.dirname(__file__), "out"); path = os.path.join(out, "hair_solid.png")
    if not os.path.exists(path): hair_tex.make_solid(path)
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

def write_collision(ob, pid):
    """Torso/neck/head occupancy table in rest space (x = |lateral|, y up) -> z interval, used by RigSync so hair never sinks into the body."""
    from mathutils.bvhtree import BVHTree
    dg = bpy.context.evaluated_depsgraph_get(); bvh = BVHTree.FromObject(ob, dg)
    xs = [0.02 * i for i in range(0, 10)]; ys = [0.9 + 0.02 * j for j in range(0, 41)]
    zmin, zmax = [], []
    for x in xs:
        for y in ys:
            lo = bvh.ray_cast(V((x, -2.0, y)), V((0, 1, 0))); hi = bvh.ray_cast(V((x, 2.0, y)), V((0, -1, 0)))
            if lo[0] is None or hi[0] is None: zmin.append(9.0); zmax.append(-9.0)      # nothing here (empty)
            else: zmin.append(round(-hi[0].y, 4)); zmax.append(round(-lo[0].y, 4))       # glTF z = -blender y
    path = os.path.join(os.path.dirname(__file__), "..", "..", "src", "client", "lyra_collision.gd")
    f = lambda a: "PackedFloat32Array([" + ", ".join(str(q) for q in a) + "])"
    open(path, "w").write("# STATUS: DONE\n# PHASE: 6\n# DEPENDS: none\n# SPEC: Generated by tools/modelgen/mh_build.py (write_collision) - do not edit. Torso/neck/head occupancy of Lyra in rest space for RigSync hair collision.\nclass_name LyraCollision\nextends RefCounted\n\nconst X0 := 0.0\nconst DX := 0.02\nconst NX := %d\nconst Y0 := 0.9\nconst DY := 0.02\nconst NY := %d\nstatic var ZMIN := %s\nstatic var ZMAX := %s\n" % (len(xs), len(ys), f(zmin), f(zmax)))

def export(pid, ob, B, v, off, sk, P):
    out = os.path.join(os.path.dirname(__file__), "out"); os.makedirs(out, exist_ok=True)
    D = head_dims(ob); print("head", {k: round(x, 3) for k, x in D.items()})
    tie = V((0, D["yback"] + 0.02, D["zt"] - 0.035)); hb = tie; prev = "J_Bip_C_Head"
    for i, (dy, dz) in enumerate(((0.075, -0.10), (0.105, -0.26), (0.105, -0.42), (0.095, -0.58))):
        nxt = V((0, D["yback"] + dy + 0.02 * (i == 0), D["zt"] - 0.035 + dz))
        B.append((f"J_Sec_Hair_{i+1}", prev, hb.copy(), nxt)); prev = f"J_Sec_Hair_{i+1}"; hb = nxt
    for s_, nm in ((1, "L"), (-1, "R")):
        hb2 = V((s_ * (D["xside"] - 0.004), (D["yback"] + D["yfront"]) / 2 - 0.045, D["zt"] - 0.06)); prev2 = "J_Bip_C_Head"
        for i, dz in enumerate((-0.17, -0.31)):
            nx = V((s_ * (D["xside"] + 0.012), (D["yback"] + D["yfront"]) / 2 - (0.075 if i == 0 else 0.10), D["zt"] + dz))
            B.append((f"J_Sec_Lock{nm}_{i+1}", prev2, hb2.copy(), nx)); prev2 = f"J_Sec_Lock{nm}_{i+1}"; hb2 = nx
    arm = G.make_armature(B, "Armature")
    eyesL = [V(to_blender(M.bone_head(sk, v, "eye." + sd), off)) for sd in ("L", "R")]
    xs = [(q.co, 0) for q in ob.data.vertices if abs(q.co.x) < 0.012 and eyesL[0].z - 0.065 < q.co.z < eyesL[0].z - 0.012 and q.co.y < D["yfront"] + 0.06]
    tipv = min(xs, key=lambda t: t[0].y)[0] if xs else V((0, D["yfront"], eyesL[0].z - 0.04))
    nost = [tipv + V((sx * 0.0095, 0.012, -0.011)) for sx in (1, -1)]
    paint(ob, P)
    import face_tex
    vgi = {g.name: g.index for g in ob.vertex_groups}
    lipsw = [next((g.weight for g in q.groups if g.group == vgi["m_lips"]), 0.0) for q in ob.data.vertices]
    lz = [ob.data.vertices[i].co.z for i, ww in enumerate(lipsw) if ww > 0.5]
    lm = {"eyes": [tuple(e) for e in eyesL], "nostrils": [tuple(n) for n in nost], "lip_z": sum(lz) / len(lz), "lip_y": min(ob.data.vertices[i].co.y for i, ww in enumerate(lipsw) if ww > 0.5)}
    tex_path = os.path.join(os.path.dirname(__file__), "out", pid + "_skin.png")
    face_tex.paint(ob.data, {"m_lips": np.array(lipsw)}, lm, G.rgba(P["skin"])[:3], G.rgba(P["lips"])[:3], G.rgba(P["blush"])[:3], tex_path)
    write_collision(ob, pid)
    ob.parent = arm; mod = ob.modifiers.new("Armature", 'ARMATURE'); mod.object = arm
    acc = accessories(ob, P, B, arm, v, off, sk)
    hairs = {"ponytail": build_hair("ponytail", ob, P, arm, B, D)}
    skin_m, det_m = make_mats(pid, P, True)
    hair_m = make_hair_mat(pid)
    for o in (ob, acc): set_mats([o], [skin_m, det_m])
    for q in acc.data.polygons: q.material_index = 1
    cl = acc.data.color_attributes.get("Col")
    if cl is not None:      # eyelids carry the exact white sentinel -> they use the skin material (tinted with the skin tone)
        for q in acc.data.polygons:
            if all(min(cl.data[li].color[:3]) > 0.9999 for li in q.loop_indices): q.material_index = 0
    for h in hairs.values(): set_mats([h], [det_m, hair_m])
    for o in [ob, acc] + list(hairs.values()):
        for p in o.data.polygons: p.use_smooth = True
    for h in hairs.values():
        h.parent = arm; m2 = h.modifiers.new("Armature", 'ARMATURE'); m2.object = arm; h.hide_render = True; h.hide_viewport = True
    for g in [g for g in ob.vertex_groups if g.name.startswith("m_")]: ob.vertex_groups.remove(g)
    # the accessory colours come as BYTE_COLOR: convert to FLOAT_COLOR 'Col' first, or join() keeps two attributes and the GLB gets the wrong COLOR_0
    ca_ = acc.data.color_attributes["Col"]; flat_ = np.empty(len(acc.data.loops) * 4, np.float32); ca_.data.foreach_get("color", flat_)
    for a_ in list(acc.data.color_attributes): acc.data.color_attributes.remove(a_)
    cf_ = acc.data.color_attributes.new("Col", 'FLOAT_COLOR', 'CORNER'); cf_.data.foreach_set("color", flat_); acc.data.color_attributes.active_color = cf_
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
    if os.environ.get("OUTFITS", "1") != "0":
        import outfits
        outfits.make(ob, arm, B, gl_m[1], out)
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
    if os.environ.get("DEBUGCLIP"):
        from mathutils.bvhtree import BVHTree
        dgc = bpy.context.evaluated_depsgraph_get(); bvc = BVHTree.FromObject(ob, dgc)
        for st, h in hairs.items():
            inside = []
            for q in h.data.vertices:
                loc, nrm, idx, dist = bvc.find_nearest(q.co)
                if loc is not None and (q.co - loc).dot(nrm) < 0.0012: inside.append((round(q.co.x, 3), round(q.co.y, 3), round(q.co.z, 3), round(dist, 4)))
            print("CLIP count", len(inside), "of", len(h.data.vertices))
            zs = sorted(inside, key=lambda t: -t[2])
            for t in zs[:: max(1, len(zs) // 25)]: print("CLIP", t)
    tpath = os.path.join(os.path.dirname(__file__), "out", pid + "_skin.png")
    if os.path.exists(tpath):      # previews only: show the painted face texture in the Blender renders (the game applies it in owner_heroes.gd)
        for mt in ob.data.materials:
            if mt and mt.name.endswith("_skin"):
                nt = mt.node_tree; tx = nt.nodes.new("ShaderNodeTexImage"); tx.image = bpy.data.images.load(tpath)
                mx = nt.nodes.new("ShaderNodeMix"); mx.data_type = 'RGBA'; mx.blend_type = 'MULTIPLY'; mx.inputs[0].default_value = 1.0
                bsdf = nt.nodes["Principled BSDF"]; link = bsdf.inputs["Base Color"].links[0]
                nt.links.new(link.from_socket, mx.inputs[6]); nt.links.new(tx.outputs["Color"], mx.inputs[7]); nt.links.new(mx.outputs[2], bsdf.inputs["Base Color"])
    if len(sys.argv) > 2:
        out = os.path.join(os.path.dirname(__file__), "out")
        G.preview(os.path.join(out, f"{pid}_bald.png"), yaw_deg=25, size=620, target=(0, 0, 0.9), dist=3.2)
        G.preview(os.path.join(out, f"{pid}_torso.png"), yaw_deg=25, size=620, target=(0, 0, 1.15), dist=1.5, lens=60)
        G.preview(os.path.join(out, f"{pid}_face.png"), yaw_deg=12, size=620, target=(0, 0, 1.505), dist=0.75, lens=85, elev=0.02)
        G.preview(os.path.join(out, f"{pid}_eye_f.png"), yaw_deg=0, size=620, target=(0.03, 0, 1.545), dist=0.32, lens=85, elev=0.0)
        G.preview(os.path.join(out, f"{pid}_eye_s.png"), yaw_deg=70, size=620, target=(0.03, -0.1, 1.545), dist=0.32, lens=85, elev=0.0)
        for st, h in hairs.items():
            h.hide_viewport = False; h.hide_render = False
            for yaw, nm in ((0, "f"), (160, "b"), (90, "s")):
                G.preview(os.path.join(out, f"{pid}_full_{nm}.png"), yaw_deg=yaw, size=620, target=(0, 0, 0.9), dist=3.0)
            G.preview(os.path.join(out, f"{pid}_h_top.png"), yaw_deg=35, size=620, target=(0, 0, 1.55), dist=0.7, lens=70, elev=0.28)
            for yaw, nm in ((-40, "ta"), (0, "tb"), (-80, "tc")):
                G.preview(os.path.join(out, f"{pid}_h_{nm}.png"), yaw_deg=yaw, size=620, target=(0, 0, 1.55), dist=0.7, lens=70, elev=0.35)
            for yaw, nm in ((0, "f"), (160, "b"), (90, "s")):
                G.preview(os.path.join(out, f"{pid}_h_{st}_{nm}.png"), yaw_deg=yaw, size=620, target=(0, 0, 1.35), dist=1.7, lens=70)
            h.hide_viewport = True; h.hide_render = True
