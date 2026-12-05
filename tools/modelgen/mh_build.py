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
  "lyra": dict(skin="#cf9a76", blush="#c9786a", lips="#b9504f", brow="#2b1b14", eyes="#4a8a7a", hair="#2a1a14", hair2="#4a2f22", hair3="#6b4630",
               under="#efe7e0",
               targets=[  # (target, weight): shaping the face / body
                  ("eyes/l-eye-scale-incr", 0.35), ("eyes/r-eye-scale-incr", 0.35), ("eyes/l-eye-corner2-up", 0.25), ("eyes/r-eye-corner2-up", 0.25),
                  ("mouth/mouth-upperlip-volume-incr", 0.35), ("mouth/mouth-lowerlip-volume-incr", 0.45), ("mouth/mouth-cupidsbow-incr", 0.3),
                  ("nose/nose-scale-vert-decr", 0.2), ("nose/nose-point-up", 0.25), ("nose/nose-nostrils-width-decr", 0.3),
                  ("breast/female-young-averagemuscle-averageweight-maxcup-averagefirmness", 0.35), ("buttocks/buttocks-volume-incr", 0.3)]),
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
    return ob, B, P, v, off, sk

def finish_mesh(ob, ratio):
    bpy.context.view_layer.objects.active = ob
    if ratio < 1.0:
        md = ob.modifiers.new("Decimate", 'DECIMATE'); md.decimate_type = 'COLLAPSE'; md.ratio = ratio; md.use_collapse_triangulate = True
        md.use_symmetry = True; md.symmetry_axis = 'X'
        bpy.ops.object.modifier_apply(modifier="Decimate")

def add_underwear(ob, by, crotch, hair_top, hair_front):
    """Conforming underwear shell duplicated from the body surface (copies the bone weights); marked with group m_under."""
    me = ob.data
    bm = bmesh.new(); bm.from_mesh(me); bm.normal_update()
    dl = bm.verts.layers.deform.verify()
    gi = ob.vertex_groups.new(name="m_under").index
    zt_h = hair_top
    def sel_hair(f):
        c = f.calc_center_median()
        if c.z < zt_h - 0.17 or abs(c.x) > 0.1: return False
        hl = zt_h - 0.045 - 0.02 * min(1.0, abs(c.x) / 0.06)
        if c.y < hair_front + 0.035: return c.z > hl
        return c.z > zt_h - 0.14 and c.y > hair_front + 0.035
    def sel_bra(f):
        c = f.calc_center_median(); return abs(c.x) < 0.17 and by - 0.075 < c.z < by + 0.085
    def sel_pan(f):
        c = f.calc_center_median(); return abs(c.x) < 0.23 and crotch - 0.06 < c.z < crotch + 0.26
    sel = lambda f: sel_bra(f) or sel_pan(f)
    gh = ob.vertex_groups.new(name="m_hair").index
    def cut(geom, co, no, keep_pos=True):
        g = [x for x in geom if x.is_valid]
        r = bmesh.ops.bisect_plane(bm, geom=g, plane_co=V(co), plane_no=V(no), clear_inner=keep_pos, clear_outer=not keep_pos)
    for fs, grp, d, kind in (([f for f in bm.faces if sel_bra(f)], gi, 0.0032, "bra"), ([f for f in bm.faces if sel_pan(f)], gi, 0.0032, "pan"), ([f for f in bm.faces if sel_hair(f)], gh, 0.0045, "hair")):
        geom = bmesh.ops.duplicate(bm, geom=fs)["geom"]
        if kind != "hair":
            if kind == "bra":
                for co, no, kp in (((0, 0, by - 0.05), (0, 0, 1), True), ((0, 0, by + 0.062), (0, 0, 1), False)):
                    cut(geom, co, no, kp); geom = [x for x in geom if x.is_valid]
            else:
                for co, no, kp in (((0, 0, crotch + 0.2), (0, 0, 1), False), ((0.03, 0, crotch), (-0.17, 0, 0.14), True), ((-0.03, 0, crotch), (0.17, 0, 0.14), True)):
                    cut(geom, co, no, kp); geom = [x for x in geom if x.is_valid]
            geom = [x for x in geom if x.is_valid]
            # bisect adds new verts into geom lists only via returned "geom_cut"; rebuild from valid faces
            fl = [x for x in geom if isinstance(x, bmesh.types.BMFace)]
            vs = {v for f in fl for v in f.verts}
            geom = list(vs) + fl
        for g in geom:
            if isinstance(g, bmesh.types.BMVert):
                g.co += g.normal * d; g[dl][grp] = 1.0
    bm.to_mesh(me); bm.free()

def paint(ob, P):
    me = ob.data
    ca = me.color_attributes.new("Col", 'FLOAT_COLOR', 'CORNER'); me.color_attributes.active_color = ca
    vg = {g.name: g.index for g in ob.vertex_groups}
    def w(name, vtx):
        i = vg.get(name)
        if i is None: return 0.0
        for g in vtx.groups:
            if g.group == i: return g.weight
        return 0.0
    skin = V(G.rgba(P["skin"])[:3]); lips = V(G.rgba(P["lips"])[:3]); under = V(G.rgba(P["under"])[:3]); hairc = V(G.rgba(P["hair2"])[:3]); blush = V(G.rgba(P["blush"])[:3])
    nh = [0]
    for poly in me.polygons:
        for li in poly.loop_indices:
            vtx = me.vertices[me.loops[li].vertex_index]
            if w("m_under", vtx) > 0.5: c = under
            elif w("m_hair", vtx) > 0.05: c = hairc; nh[0] += 1
            else:
                c = skin.copy()
                lip = max(0.0, min(1.0, (w("m_lips", vtx) - 0.25) * 3.0)); c = c.lerp(lips, lip)
                c = c.lerp(blush, min(0.45, w("m_levator", vtx) * 0.9))
                c = c.lerp(blush, min(0.35, w("J_Bip_L_Hand", vtx) * 0.3 + w("J_Bip_R_Hand", vtx) * 0.3))
            ca.data[li].color = (c.x, c.y, c.z, 1.0)
    print("hairpaint", nh[0], [g.name for g in ob.vertex_groups][-6:])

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
        b.ellipsoid(e + T(0, -0.0072, 0), 0.0098, 0.0072, 0.0098, P["eyes"], n=20, rings=8, fixed=HEAD)
        b.ellipsoid(e + T(0, -0.0105, 0), 0.0050, 0.0042, 0.0050, "#08080b", n=14, rings=6, fixed=HEAD)
        b.ellipsoid(e + T(s * -0.0035, -0.0128, 0.0035), 0.0022, 0.0015, 0.0022, "#ffffff", n=8, rings=4, fixed=HEAD)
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
    # hair: fit to the skull measured with rays
    top = V((0, 0, 2.2)); hit = bvh.ray_cast(top, V((0, 0, -1)))[0]
    ztop = hit.z if hit else 1.69
    yb = bvh.ray_cast(V((0, 2, ztop - 0.07)), V((0, -1, 0)))[0]; yback = yb.y if yb else 0.1
    xs = bvh.ray_cast(V((2, 0, ztop - 0.08)), V((-1, 0, 0)))[0]; xside = xs.x if xs else 0.078
    yf = bvh.ray_cast(V((0, -2, ztop - 0.09)), V((0, 1, 0)))[0]; yfront = yf.y if yf else -0.1
    hc = T(0, (yback + yfront) / 2, ztop - 0.105); rx, ry, rz = xside + 0.006, (yback - yfront) / 2 + 0.008, 0.108
    print("skull", [round(x, 3) for x in (ztop, yback, yfront, xside)])
    cols = [P["hair"], P["hair2"], P["hair3"]]
    def strand(pts, w0, w1, d, col, tag="hairlong", fixed=None):
        rings = []
        up = []
        for i in range(len(pts) - 1):
            p0 = pts[max(i - 1, 0)]; p1 = pts[i]; p2 = pts[i + 1]; p3 = pts[min(i + 2, len(pts) - 1)]
            for k in range(3):
                t = k / 3.0
                up.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (-p0 + 3 * p1 - 3 * p2 + p3) * t ** 3))
        up.append(pts[-1]); pts = up; m = len(pts)
        for i, p in enumerate(pts):
            t = i / (m - 1); wd = w0 + (w1 - w0) * t
            tan = (pts[min(i + 1, m - 1)] - pts[max(i - 1, 0)]).normalized()
            side = tan.cross(V((0, 1, 0))).normalized() if abs(tan.y) < 0.9 else V((1, 0, 0))
            rings.append((p, side * wd, tan.cross(side).normalized() * d))
        vs = b.loft(rings, col, cap0=True, cap1=True, n=8, tag=None if fixed else tag)
        if fixed:
            for q in vs: b.fixed[q] = fixed
    zt = ztop
    # fringe sweeping to the side
    for i in range(14):
        x = -0.07 + i * 0.0108
        p = [T(x * 0.5 + 0.012, yfront + 0.045, zt - 0.012), T(x * 0.95 + 0.012, yfront + 0.012, zt - 0.03),
             T(x * 1.3 + 0.016, yfront + 0.0, zt - 0.05 - abs(x) * 0.1), T(x * 1.6 + 0.03, yfront + 0.012, zt - 0.075 - abs(x) * 0.2)]
        strand(p, 0.0105, 0.0025, 0.0022, cols[i % 3], fixed=HEAD)
    # long layered hair with soft waves
    for i in range(34):
        a = (i / 33.0 - 0.5) * 2.0; x0 = a * (xside + 0.004); ph = i * 1.37
        y0 = yback - 0.055 + 0.02 * (1 - abs(a)); amp = 0.012
        pts = [T(x0 * 0.9, y0 - 0.02, zt - 0.02), T(x0, yback + 0.003, zt - 0.09),
               T(x0 * 1.12 + math.sin(ph) * amp, yback + 0.012, zt - 0.2), T(x0 * 1.14 + math.sin(ph + 1.2) * amp * 1.6, yback + 0.014, zt - 0.34),
               T(x0 * 1.06 + math.sin(ph + 2.4) * amp * 2.0, yback + 0.008, zt - 0.5 + 0.03 * abs(a)), T(x0 * 0.98 + math.sin(ph + 3.6) * amp * 2.2, yback - 0.004, zt - 0.6 + 0.07 * abs(a))]
        strand(pts, 0.021, 0.004, 0.0028, cols[i % 3])
    for s in (1, -1):    # locks falling in front of the shoulders
        for k in range(4):
            pts = [T(s * (xside - 0.004), hc.y - 0.004 - k * 0.004, zt - 0.075 - k * 0.012), T(s * (xside + 0.012 + k * 0.004), hc.y - 0.012, zt - 0.17),
                   T(s * (xside + 0.02 + k * 0.006), hc.y - 0.02 + k * 0.004, zt - 0.3), T(s * (xside + 0.016 + k * 0.008), hc.y - 0.026 + k * 0.006, zt - 0.43 - k * 0.025), T(s * (xside + 0.006 + k * 0.007), hc.y - 0.022, zt - 0.52 - k * 0.04)]
            strand(pts, 0.016, 0.004, 0.0028, cols[(k + 1) % 3])
    acc = b.finish("acc")
    G.TAGS.update({"hairlong": ["J_Bip_C_Head", "J_Bip_C_Neck", "J_Bip_C_Chest", "J_Bip_C_Spine"]})
    G.skin_by_distance(acc, arm, b, B)
    return acc

def export(pid, ob, B, v, off, sk, P):
    out = os.path.join(os.path.dirname(__file__), "out"); os.makedirs(out, exist_ok=True)
    arm = G.make_armature(B, "Armature")
    paint(ob, P)
    ob.parent = arm; mod = ob.modifiers.new("Armature", 'ARMATURE'); mod.object = arm
    acc = accessories(ob, P, B, arm, v, off, sk)
    mat = bpy.data.materials.new(pid + "_mat"); mat.use_nodes = True
    nt = mat.node_tree; bsdf = nt.nodes["Principled BSDF"]; bsdf.inputs["Roughness"].default_value = 0.72
    vc = nt.nodes.new("ShaderNodeVertexColor"); vc.layer_name = "Col"; nt.links.new(vc.outputs["Color"], bsdf.inputs["Base Color"])
    for o in (ob, acc):
        o.data.materials.clear(); o.data.materials.append(mat)
        for p in o.data.polygons: p.use_smooth = True
    for g in [g for g in ob.vertex_groups if g.name.startswith("m_")]: ob.vertex_groups.remove(g)
    bpy.ops.object.select_all(action='DESELECT'); ob.select_set(True); acc.select_set(True); bpy.context.view_layer.objects.active = ob
    bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active; ob.name = pid
    G.export_glb(os.path.join(out, pid + ".glb"), [ob, arm])
    return ob, arm

if __name__ == "__main__":
    pid = sys.argv[1]
    ob, B, P, v, off, sk = build(pid)
    by = float(M.bone_tail(sk, v, "breast.L")[1] + off); crotch = -0.0982 + off
    from mathutils.bvhtree import BVHTree
    bm0 = bmesh.new(); bm0.from_mesh(ob.data); bm0.verts.ensure_lookup_table()
    ztop = max(x.co.z for x in bm0.verts); yfront = min(x.co.y for x in bm0.verts if x.co.z > ztop - 0.09); bm0.free()
    add_underwear(ob, by, crotch, ztop, yfront)
    bpy.context.view_layer.objects.active = ob; bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.mesh.separate(type='LOOSE'); bpy.ops.object.mode_set(mode='OBJECT')
    parts = [o for o in bpy.context.scene.objects if o.type == 'MESH' and o.vertex_groups.get("m_under")]
    big = max(parts, key=lambda o: len(o.data.vertices))
    r = float(os.environ.get("RATIO", "0.45"))
    for o in parts:
        finish_mesh(o, r if o is big else min(1.0, r * 1.4))
    bpy.ops.object.select_all(action='DESELECT')
    for o in parts: o.select_set(True)
    bpy.context.view_layer.objects.active = big; bpy.ops.object.join(); ob = big
    ob, arm = export(pid, ob, B, v, off, sk, P)
    print("tris", sum(len(p.vertices) - 2 for p in ob.data.polygons))
    if len(sys.argv) > 2:
        out = os.path.join(os.path.dirname(__file__), "out")
        for yaw in (0, 35, 90, 180):
            G.preview(os.path.join(out, f"{pid}_{yaw}.png"), yaw_deg=yaw, size=620, target=(0, 0, 0.9), dist=3.2)
        G.preview(os.path.join(out, f"{pid}_face.png"), yaw_deg=15, size=620, target=(0, 0, 1.5), dist=1.1, lens=85)
        G.preview(os.path.join(out, f"{pid}_torso.png"), yaw_deg=25, size=620, target=(0, 0, 1.15), dist=1.5, lens=60)
