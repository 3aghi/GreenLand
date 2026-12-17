"""Garment generator for Lyra: shells cut from the body mesh (so they share its skin weights / jiggle bones) plus procedural pieces (pleated skirt).
Called at the end of mh_build.export(); writes out/lyra_g_<id>.glb (mesh + armature, attached in game like the hair)."""
import bpy, bmesh, math, os
from mathutils import Vector as V
from mathutils.kdtree import KDTree
import gl_gen as G
import cloth_tex as T
import numpy as np

PAL = dict(black="#16121a", rib="#1d171c", metal="#c9c4bd", plaid_a="#6a1630", plaid_b="#17101a", plaid_c="#a8315a", denim="#35527a", denim_l="#4a6c9a", lace="#0e0b10", stock="#1a1316", white="#ece6e0", pink="#c85a78")

def _rgba(h, a=1.0):
    h = h.lstrip("#"); return [int(h[i:i+2], 16) / 255.0 for i in (0, 2, 4)] + [a]

def _lin(c):
    return list(c)

def _lin_unused(c):
    return [(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4) for x in c[:3]] + [c[3]]

def landmarks(ob, B):
    bh = {b[0]: b[2] for b in B}
    zb = (bh["J_Sec_Breast_L"].z + bh["J_Sec_Breast_R"].z) / 2
    return dict(zb=zb, hips=bh["J_Bip_C_Hips"].z, neck=bh["J_Bip_C_Neck"].z, knee=bh["J_Bip_L_LowerLeg"].z, ankle=bh["J_Bip_L_Foot"].z, ul=bh["J_Bip_L_UpperLeg"].z, ua=bh["J_Bip_L_UpperArm"].z)

def _dominant(ob, v):
    best, bw = None, 0.0
    for g in v.groups:
        if g.weight > bw: best, bw = ob.vertex_groups[g.group].name, g.weight
    return best

def _new_obj(name, bm, ob, arm, mat, cols, uvs=None):
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    for u_ in list(me.uv_layers): me.uv_layers.remove(u_)           # the bmesh copy carries the body's face-texture UVs; the garment's own must be the only/first layer
    if uvs is not None:
        ul = me.uv_layers.new(name="UV"); ul.data.foreach_set("uv", [c for uv in uvs for c in uv])
    for a in list(me.color_attributes): me.color_attributes.remove(a)
    ca = me.color_attributes.new("Col", 'FLOAT_COLOR', 'CORNER')
    flat = [c for rgba in cols for c in rgba]
    ca.data.foreach_set("color", flat)
    me.color_attributes.active_color = ca; me.color_attributes.render_color_index = 0
    o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o)
    for g in ob.vertex_groups: o.vertex_groups.new(name=g.name)
    me.materials.append(mat)
    for p in me.polygons: p.use_smooth = True; p.material_index = 0
    o.parent = arm; md = o.modifiers.new("Armature", 'ARMATURE'); md.object = arm
    return o

def _cut(bm, co, no, keep_positive):
    geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
    r = bmesh.ops.bisect_plane(bm, geom=geom, plane_co=co, plane_no=no, clear_inner=keep_positive, clear_outer=not keep_positive)
    bm.normal_update()

def shell(ob, arm, mat, name, keep, offset, color, cuts=(), uvf=None, wrap=None):
    """Copy of the body faces for which keep(centre, normal, dominantGroupOfMajority) is true, pushed out along the normals."""
    bm = bmesh.new(); bm.from_mesh(ob.data); bm.verts.ensure_lookup_table(); bm.faces.ensure_lookup_table()
    dl = bm.verts.layers.deform.verify()
    dom = {}
    for v in bm.verts:
        best, bw = None, 0.0
        for gi, w in v[dl].items():
            if w > bw: best, bw = ob.vertex_groups[gi].name, w
        dom[v.index] = best
    for (co, no, kp) in cuts: _cut(bm, co, no, kp)
    bm.verts.ensure_lookup_table(); bm.faces.ensure_lookup_table(); dl = bm.verts.layers.deform.verify()
    dom = {}
    for v in bm.verts:
        best, bw = None, 0.0
        for gi, w in v[dl].items():
            if w > bw: best, bw = ob.vertex_groups[gi].name, w
        dom[v.index] = best
    bad = []
    for f in bm.faces:
        names = [dom[v.index] for v in f.verts]
        if not keep(f.calc_center_median(), f.normal, names): bad.append(f)
    bmesh.ops.delete(bm, geom=bad, context='FACES')
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')
    bm.normal_update()
    for v in bm.verts: v.co = v.co + v.normal * offset(v.co)
    cols = [_lin(color(l.vert.co)) for f in bm.faces for l in f.loops]
    uvs = _face_uvs(bm, uvf, wrap) if uvf else None
    return _new_obj(name, bm, ob, arm, mat, cols, uvs)

def _face_uvs(bm, uvf, wrap):
    """Per-loop UVs from uvf(co) -> (u, v); u is unwrapped per face so faces across the back seam don't smear the texture."""
    out = []
    for f in bm.faces:
        uv = [list(uvf(l.vert.co)) for l in f.loops]
        if wrap:
            r = uv[0][0]
            for q in uv: q[0] = r + ((q[0] - r + wrap / 2) % wrap) - wrap / 2
        out.extend(uv)
    return out

def cyl(cx, cy, R0):
    """Cylindrical UV about the vertical axis through (cx(co), cy): u = angle*R0 (metres), v = z. Front (−y) = u 0."""
    def f(co):
        x0 = cx(co) if callable(cx) else cx
        return (math.atan2(co.x - x0, -(co.y - cy)) * R0, co.z)
    return f

def _weights_from_body(ob, o, pts_to_body=None):
    """Skin weights of every vertex of o = weights of the nearest body vertex."""
    kd = KDTree(len(ob.data.vertices))
    for i, v in enumerate(ob.data.vertices): kd.insert(v.co, i)
    kd.balance()
    idx = {g.name: g.index for g in o.vertex_groups}
    for v in o.data.vertices:
        _, i, _ = kd.find(v.co)
        for g in ob.data.vertices[i].groups:
            o.vertex_groups[idx[ob.vertex_groups[g.group].name]].add([v.index], g.weight, 'REPLACE')

TEX = {}

def cloth_mat(name, bake, rough=0.8, alpha=False):
    """Principled material with the baked colour + normal map; embedded into the GLB (Godot keeps the texture, vertex colour is white)."""
    col, nrm = bake
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; bsdf = nt.nodes["Principled BSDF"]
    ci = nt.nodes.new("ShaderNodeTexImage"); ci.image = bpy.data.images.load(os.path.abspath(col)); ci.image.pack(); ci.extension = 'REPEAT'
    nt.links.new(ci.outputs["Color"], bsdf.inputs["Base Color"])
    ni = nt.nodes.new("ShaderNodeTexImage"); ni.image = bpy.data.images.load(os.path.abspath(nrm)); ni.image.colorspace_settings.name = "Non-Color"; ni.image.pack(); ni.extension = 'REPEAT'
    nm = nt.nodes.new("ShaderNodeNormalMap"); nt.links.new(ni.outputs["Color"], nm.inputs["Color"]); nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    bsdf.inputs["Roughness"].default_value = rough; bsdf.inputs["Metallic"].default_value = 0.0
    if alpha:
        nt.links.new(ci.outputs["Alpha"], bsdf.inputs["Alpha"])
        m.blend_method = 'CLIP'; m.alpha_threshold = 0.5
        try: m.surface_render_method = 'DITHERED'
        except Exception: pass
    return m

def skirt(ob, arm, mat, L, hem=0.21, pleats=44):
    zt = L["hips"] + 0.065; zh = zt - hem
    xs = [v.co for v in ob.data.vertices if zh + 0.03 < v.co.z < zt + 0.01 and abs(v.co.x) < 0.30]
    ax = max(abs(p.x) for p in xs) + 0.018
    yf = min(p.y for p in xs if abs(p.x) < 0.2) - 0.016; yb = max(p.y for p in xs if abs(p.x) < 0.2) + 0.022
    cy, by = (yf + yb) / 2, (yb - yf) / 2
    NS, NR = 160, 12
    bm = bmesh.new(); rings = []
    for r in range(NR):
        t = r / (NR - 1); z = zt - hem * t
        flare = 1.0 + 0.28 * t ** 1.3 + (0.08 * t if t > 0.0 else 0)
        ring = []
        for k in range(NS):
            th = 2 * math.pi * k / NS
            pl = 1 + (0.020 + 0.035 * t) * math.sin(th * pleats) * min(1.0, t * 3)
            # a tiny rise at the waist band so it reads as a separate belt
            bump = 0.0018 if r <= 1 else 0.0
            ring.append(bm.verts.new(V((math.sin(th) * (ax + bump) * flare * pl, cy - math.cos(th) * (by + bump) * flare * pl * 1.02, z - 0.004 * t * math.sin(th * pleats)))))
        rings.append(ring)
    for r in range(NR - 1):
        for k in range(NS):
            bm.faces.new((rings[r][k], rings[r][(k + 1) % NS], rings[r + 1][(k + 1) % NS], rings[r + 1][k]))
    P = 0.96
    def uvf(co): return (((math.atan2(co.x, -(co.y - cy)) / (2 * math.pi)) % 1.0) * P, co.z)
    # u from the ring index (exact, no atan seam) per loop
    cols, uvs = [], []
    ring_of = {}
    for r, ring in enumerate(rings):
        for k, vt in enumerate(ring): ring_of[vt.index] = (r, k)
    for f in bm.faces:
        ks = [ring_of[l.vert.index] for l in f.loops]
        k0 = ks[0][1]
        for (r, k), l in zip(ks, f.loops):
            kk = k0 + ((k - k0 + NS // 2) % NS) - NS // 2                 # unwrap across the seam
            uvs.append((kk / NS * P, l.vert.co.z)); cols.append([1, 1, 1, 1])
    TEX["skirt"] = T.bake(os.path.join(OUT, "tex_skirt"), lambda U, V: _skirt_pat(U, V, zt), (0, P, zh - 0.002, zt + 0.002), 2000, 1.2)
    m = cloth_mat("lyra_cloth_skirt", TEX["skirt"], 0.85)
    o = _new_obj("skirt", bm, ob, arm, m, cols, [(u / P, (z - (zh - 0.002)) / (hem + 0.004)) for (u, z) in uvs])
    _weights_from_body(ob, o)
    return o

def _skirt_pat(U, V, zt):
    rgb, h, a = T.tartan(U, V)
    d = zt - V
    belt = d < 0.016
    rgb = np.where(belt[..., None], T.hexc("#120d14")[None, None, :] * (0.8 + 0.4 * h[..., None]), rgb)
    # silver studs on the belt and a stitched edge
    fu = (U % 0.0768) - 0.0384
    stud = (np.hypot(fu, d - 0.008) < 0.0033) & belt
    rgb = np.where(stud[..., None], T.hexc("#cfc9c2"), rgb); h = np.where(stud, 1.5, h)
    ed = (np.abs(d - 0.016) < 0.0007) & ((np.floor(U / 0.003) % 2) == 0)
    rgb = np.where(ed[..., None], T.hexc("#6d5560"), rgb)
    return rgb, h, a

def boot_feet(ob, arm, mat, uvf, zt_cut=0.115, pad=0.022):
    """Smooth chunky boot foot: convex hull of each foot's vertices (inflated), so toes don't show as separate lumps."""
    from scipy.spatial import ConvexHull
    rng = np.random.RandomState(5)
    dirs = [(x, y, z) for x in (-1, 0, 1) for y in (-1, 0, 1) for z in (0, 1) if (x, y, z) != (0, 0, 0)]
    bm = bmesh.new(); cols = []; uvs = []
    for side in (-1, 1):
        pts = np.array([(v.co.x, v.co.y, v.co.z) for v in ob.data.vertices if v.co.z < zt_cut and v.co.x * side > 0.02 and abs(v.co.x) < 0.2])
        if len(pts) < 10: continue
        # a clean shoe form lofted over the foot's footprint: round toe box, ankle height at the heel, low toe
        x0, x1 = pts[:, 0].min() - 0.024, pts[:, 0].max() + 0.024
        yh, yt = pts[:, 1].max() + 0.030, pts[:, 1].min() - 0.026
        cx, hw = (x0 + x1) / 2, (x1 - x0) / 2
        rows = []
        for t in np.linspace(0, 1, 28):
            y = yh + (yt - yh) * t
            w = hw * (1 - abs(2 * t - 1) ** 3.2) ** 0.55 * (0.88 + 0.12 * min(1.0, t * 4))
            ht = 0.128 - 0.078 * (min(1.0, max(0.0, (t - 0.18) / 0.62)) ** 1.3)
            for th in np.linspace(0, math.pi, 12):
                rows.append((cx + w * math.cos(th), y, max(0.0, ht * math.sin(th) ** 0.8)))
            rows.append((cx - w, y, 0.0)); rows.append((cx + w, y, 0.0))
        cloud = np.array(rows)
        h = ConvexHull(cloud); cen = cloud.mean(0)
        vs = [bm.verts.new(V(tuple(p))) for p in cloud[h.vertices]]
        idx = {int(g): i for i, g in enumerate(h.vertices)}
        for s in h.simplices:
            a, b, c = [int(i) for i in s]
            n = np.cross(cloud[b] - cloud[a], cloud[c] - cloud[a])
            if np.dot(n, cloud[a] - cen) < 0: b, c = c, b
            try: bm.faces.new((vs[idx[a]], vs[idx[b]], vs[idx[c]]))
            except ValueError: pass
    bm.faces.ensure_lookup_table()
    for f in bm.faces:
        for l in f.loops:
            cols.append([1, 1, 1, 1]); uvs.append(uvf(l.vert.co))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    ob2 = _new_obj("boot_feet", bm, ob, arm, mat, cols, uvs)
    _weights_from_body(ob, ob2)
    return ob2

def make(ob, arm, B, mat, outdir):
    global OUT
    OUT = os.path.join(outdir, "tex"); os.makedirs(OUT, exist_ok=True)
    L = landmarks(ob, B); print("LANDMARKS", {k: round(v, 3) for k, v in L.items()})
    zb = L["zb"]; zcr = L["hips"] - 0.06
    Z = V((0, 0, 1)); X = V((1, 0, 0))
    def zc(z): return (V((0, 0, z)), Z)
    limb = lambda n: n and any(k in n for k in ("Arm", "Hand", "Finger", "Thumb", "Index", "Middle", "Ring", "Little"))
    def no_limbs(nm): return not any(limb(x) for x in nm)
    out = {}
    W = lambda p: [1, 1, 1, 1]
    cy_t = (min(v.co.y for v in ob.data.vertices if abs(v.co.z - zb) < 0.02) + max(v.co.y for v in ob.data.vertices if abs(v.co.z - zb) < 0.02)) / 2
    # torso cylinder: circumference exactly 0.84 m (= 7 knit tiles of 0.12) so the back seam of tiled patterns is invisible
    R_T = 0.84 / (2 * math.pi)
    uv_torso = cyl(0.0, cy_t, R_T)
    # 1) push-up bra: plum satin + black lace, baked for its own extent (u around the chest, v = z)
    L_cy = min(v.co.y for v in ob.data.vertices if abs(v.co.z - zb) < 0.02) + 0.14
    def bra_keep(c, n, nm):
        if not no_limbs(nm) or abs(c.x) > 0.17: return False
        if c.z < zb - 0.060: return True
        return c.y < L_cy
    bra_bake = T.bake(os.path.join(OUT, "tex_bra"), lambda U, V_: T.bra(U, V_, zb), (-0.42, 0.42, zb - 0.105, zb + 0.09), 2400, 1.0)
    m_bra = cloth_mat("lyra_cloth_bra", bra_bake, 0.4)
    def bra_uv(co):
        u, v = uv_torso(co); return ((u + 0.42) / 0.84, (v - (zb - 0.105)) / 0.195)
    ub = lambda co: ((uv_torso(co)[0]), uv_torso(co)[1])
    out["bra_pushup"] = shell(ob, arm, m_bra, "bra_pushup", bra_keep, lambda p: 0.0065 if p.z > zb - 0.060 else 0.004, W,
                              cuts=[(*zc(zb - 0.095), True), (*zc(zb + 0.078), False)], uvf=lambda co: bra_uv(co), wrap=1.0)
    # 2) off-shoulder rib-knit crop top + long sleeves
    knit_bake = T.bake(os.path.join(OUT, "tex_knit"), T.knit, (0, 0.12, 0, 0.12), 4096 / 0.12 / 8, 1.0)
    m_knit = cloth_mat("lyra_cloth_knit", knit_bake, 0.88)
    TS = 0.12
    def top_keep(c, n, nm): return no_limbs(nm) and abs(c.x) < 0.24
    t1 = shell(ob, arm, m_knit, "top_crop", top_keep, lambda p: 0.0085, W,
               cuts=[(*zc(zb - 0.17), True), (*zc(zb + 0.085), False)],
               uvf=lambda co: (uv_torso(co)[0] / TS, uv_torso(co)[1] / TS), wrap=0.84 / TS)
    def sl_keep(c, n, nm): return all(limb(x) and "Hand" not in x and "Finger" not in x for x in nm if x)
    # sleeves: cylinder about the arm axis (x axis through the shoulder height), side-aware
    zs = L["ua"]
    R_S = 0.24 / (2 * math.pi)
    def sl_uv(co):
        ang = math.atan2(co.z - zs, -(co.y - cy_t * 0.0 - 0.0)) if False else math.atan2(co.z - zs, co.y)
        return (ang * R_S / TS, abs(co.x) / TS)
    t2 = shell(ob, arm, m_knit, "sleeves", sl_keep, lambda p: 0.0065, W,
               cuts=[(*zc(L["ua"] - 0.28), True), (*zc(L["ua"] - 0.045), False)], uvf=sl_uv, wrap=0.24 / TS)
    bpy.ops.object.select_all(action='DESELECT')
    for o in (t1, t2): o.select_set(True)
    bpy.context.view_layer.objects.active = t1; bpy.ops.object.join()
    out["top_crop"] = t1
    # 3) pleated tartan mini skirt
    out["skirt_mini"] = skirt(ob, arm, None, L)
    # 4) denim short shorts (legs: cylinder about each leg axis; blends to the torso axis above the crotch)
    zt_sh = L["hips"] + 0.075; zb_sh = zcr - 0.035
    R_L = 0.5 / (2 * math.pi)
    def leg_cx(co):
        k = min(1.0, max(0.0, (L["hips"] - 0.02 - co.z) / 0.10))
        return 0.095 * k * math.tanh(co.x / 0.03)
    uv_leg = cyl(leg_cx, cy_t + 0.0, R_L)
    cy_leg = sum(v.co.y for v in ob.data.vertices if abs(v.co.z - (L["knee"] + 0.1)) < 0.02) / max(1, len([1 for v in ob.data.vertices if abs(v.co.z - (L["knee"] + 0.1)) < 0.02]))
    uv_leg = cyl(leg_cx, cy_leg, R_L)
    den_bake = T.bake(os.path.join(OUT, "tex_denim"), lambda U, V_: T.denim(U, V_, zt_sh, zb_sh), (-0.25, 0.25, zb_sh - 0.005, zt_sh + 0.005), 2400, 1.2)
    m_den = cloth_mat("lyra_cloth_denim", den_bake, 0.85)
    def sh_keep(c, n, nm): return no_limbs(nm)
    out["shorts"] = shell(ob, arm, m_den, "shorts", sh_keep, lambda p: 0.006, W,
                          cuts=[(*zc(zb_sh), True), (*zc(zt_sh), False)],
                          uvf=lambda co: ((uv_leg(co)[0] + 0.25) / 0.5, (uv_leg(co)[1] - (zb_sh - 0.005)) / (zt_sh - zb_sh + 0.01)), wrap=1.0)
    # 4b) briefs (the body underneath stays bare skin): high-waisted, leg openings cut in a gentle V
    zt_br = L["hips"] + 0.035; zb_br = zcr - 0.12
    br_bake = T.bake(os.path.join(OUT, "tex_briefs"), lambda U, V_: T.briefs(U, V_, zt_br), (-0.25, 0.25, zb_br, zt_br + 0.005), 2400, 0.6)
    m_br = cloth_mat("lyra_cloth_briefs", br_bake, 0.4)
    out["briefs"] = shell(ob, arm, m_br, "briefs", lambda c, n, nm: no_limbs(nm), lambda p: 0.0045, W,
                          cuts=[(V((0, 0, zt_br)), Z, False), (V((0, 0, zcr - 0.05)), V((-0.030, 0, 0.1)), True), (V((0, 0, zcr - 0.05)), V((0.030, 0, 0.1)), True)],
                          uvf=lambda co: ((uv_leg(co)[0] + 0.25) / 0.5, (uv_leg(co)[1] - zb_br) / (zt_br + 0.005 - zb_br)), wrap=1.0)
    # 5) thigh-high stockings with a floral lace garter
    zt_st = L["hips"] - 0.17; zb_st = L["ankle"] + 0.035
    st_bake = T.bake(os.path.join(OUT, "tex_stock"), lambda U, V_: T.stocking(U, V_, zt_st, zb_st), (-0.25, 0.25, zb_st - 0.005, zt_st + 0.005), 2000, 0.8)
    m_st = cloth_mat("lyra_cloth_stocking", st_bake, 0.55, alpha=True)
    def st_keep(c, n, nm): return no_limbs(nm)
    out["stockings"] = shell(ob, arm, m_st, "stockings", st_keep, lambda p: 0.0035, W,
                             cuts=[(*zc(zb_st), True), (*zc(zt_st), False)],
                             uvf=lambda co: ((uv_leg(co)[0] + 0.25) / 0.5, (uv_leg(co)[1] - (zb_st - 0.005)) / (zt_st - zb_st + 0.01)), wrap=1.0)
    # 6) platform lace-up boots
    zt_bt = L["knee"] - 0.025
    bt_bake = T.bake(os.path.join(OUT, "tex_boots"), lambda U, V_: T.boots(U, V_, zt_bt), (-0.25, 0.25, -0.02, zt_bt + 0.005), 2400, 1.0)
    m_bt = cloth_mat("lyra_cloth_boots", bt_bake, 0.35)
    bt_uv = lambda co: ((uv_leg(co)[0] + 0.25) / 0.5, (uv_leg(co)[1] + 0.02) / (zt_bt + 0.025))
    shaft = shell(ob, arm, m_bt, "boots", lambda c, n, nm: no_limbs(nm), lambda p: 0.012 + 0.008 * min(1.0, max(0.0, (p.z - 0.12) / 0.25)), W,
                  cuts=[(V((0, 0, zt_bt)), Z, False), (V((0, 0, 0.05)), Z, True)], uvf=bt_uv, wrap=1.0)
    feet = boot_feet(ob, arm, m_bt, bt_uv)
    bpy.ops.object.select_all(action='DESELECT')
    for o_ in (shaft, feet): o_.select_set(True)
    bpy.context.view_layer.objects.active = shaft; bpy.ops.object.join()
    out["boots"] = shaft
    for gid, o in out.items():
        o.name = "g_" + gid
        G.export_glb(os.path.join(outdir, "lyra_g_%s.glb" % gid), [o, arm])
        o.hide_viewport = True; o.hide_render = True
    return out
