"""Garment generator for Lyra: shells cut from the body mesh (so they share its skin weights / jiggle bones) plus procedural pieces (pleated skirt).
Called at the end of mh_build.export(); writes out/lyra_g_<id>.glb (mesh + armature, attached in game like the hair)."""
import bpy, bmesh, math, os
from mathutils import Vector as V
from mathutils.kdtree import KDTree
import gl_gen as G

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

def _new_obj(name, bm, ob, arm, mat, cols):
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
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

def shell(ob, arm, mat, name, keep, offset, color, cuts=()):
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
    return _new_obj(name, bm, ob, arm, mat, cols)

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

def skirt(ob, arm, mat, L, hem=0.21, pleats=44, plaid=True):
    zt = L["hips"] + 0.065; zh = zt - hem
    # hip ellipse at the waist line from the body itself
    xs = [v.co for v in ob.data.vertices if zh + 0.03 < v.co.z < zt + 0.01 and abs(v.co.x) < 0.30]
    ax = max(abs(p.x) for p in xs) + 0.018
    yf = min(p.y for p in xs if abs(p.x) < 0.2) - 0.016; yb = max(p.y for p in xs if abs(p.x) < 0.2) + 0.022
    cy, by = (yf + yb) / 2, (yb - yf) / 2
    NS, NR = 128, 9
    bm = bmesh.new()
    rings = []
    for r in range(NR):
        t = r / (NR - 1); z = zt - hem * t
        flare = 1.0 + 0.28 * t ** 1.3 + (0.08 * t if t > 0.0 else 0)
        ring = []
        for k in range(NS):
            th = 2 * math.pi * k / NS
            pl = 1 + (0.020 + 0.035 * t) * math.sin(th * pleats) * min(1.0, t * 3)
            ring.append(bm.verts.new(V((math.sin(th) * ax * flare * pl, cy - math.cos(th) * by * flare * pl * 1.02, z - 0.004 * t * math.sin(th * pleats)))))
        rings.append(ring)
    for r in range(NR - 1):
        for k in range(NS):
            a, b, c, d = rings[r][k], rings[r][(k + 1) % NS], rings[r + 1][(k + 1) % NS], rings[r + 1][k]
            bm.faces.new((a, b, c, d))
    # waistband (belted look) as extra ring faces is implied by a darker colour on the first ring
    ca, cb, cc = _rgba(PAL["plaid_a"]), _rgba(PAL["plaid_b"]), _rgba(PAL["plaid_c"])
    cols = []
    for f in bm.faces:
        for l in f.loops:
            p = l.vert.co; th = math.atan2(p.x, -(p.y - cy)) % (2 * math.pi)
            u = th / (2 * math.pi) * 18.0; w = (zt - p.z) / hem * 3.5
            ua, wa = abs(u % 1.0 - 0.5), abs(w % 1.0 - 0.5)
            col = ca
            if min(ua, wa) < 0.07: col = cb
            elif ua < 0.2 or wa < 0.2: col = [ (ca[i] * 0.55 + cb[i] * 0.45) for i in range(3)] + [1.0]
            if abs(u % 3.0 - 1.5) < 0.06 or abs(w % 3.0 - 1.5) < 0.06: col = cc
            if p.z > zt - 0.012: col = _rgba(PAL["black"])
            cols.append(_lin(col))
    o = _new_obj("skirt", bm, ob, arm, mat, cols)
    _weights_from_body(ob, o)
    # keep the skirt on the hips (+ a little leg at the hem so it follows the stride)
    return o

def make(ob, arm, B, mat, outdir):
    L = landmarks(ob, B); print("LANDMARKS", {k: round(v, 3) for k, v in L.items()})
    zb = L["zb"]; zcr = L["hips"] - 0.06
    Z = V((0, 0, 1)); X = V((1, 0, 0))
    def zc(z): return (V((0, 0, z)), Z)
    def xs_(x): return (V((x, 0, 0)), X)
    limb = lambda n: n and any(k in n for k in ("Arm", "Hand", "Finger", "Thumb", "Index", "Middle", "Ring", "Little"))
    def no_limbs(nm): return not any(limb(x) for x in nm)
    out = {}
    # 1) push-up bra: cups + band, clean cuts
    L_cy = min(v.co.y for v in ob.data.vertices if abs(v.co.z - zb) < 0.02) + 0.14
    def bra_keep(c, n, nm):
        if not no_limbs(nm) or abs(c.x) > 0.17: return False
        if c.z < zb - 0.060: return True                                     # under-bust band all round
        return n.y < -0.05 and c.y < L_cy
    out["bra_pushup"] = shell(ob, arm, mat, "bra_pushup", bra_keep, lambda p: 0.0065 if p.z > zb - 0.060 else 0.004,
                              lambda p: _rgba(PAL["black"]),
                              cuts=[(*zc(zb - 0.095), True), (*zc(zb + 0.078), False)])
    # 2) off-shoulder crop top + long sleeves (two shells joined)
    def top_keep(c, n, nm): return no_limbs(nm) and abs(c.x) < 0.24
    t1 = shell(ob, arm, mat, "top_crop", top_keep, lambda p: 0.0085, lambda p: _rgba(PAL["rib"]),
               cuts=[(*zc(zb - 0.17), True), (*zc(zb + 0.085), False)])
    def sl_keep(c, n, nm): return all(limb(x) and "Hand" not in x and "Finger" not in x for x in nm if x)
    t2 = shell(ob, arm, mat, "sleeves", sl_keep, lambda p: 0.0065, lambda p: _rgba(PAL["rib"]),
               cuts=[(*zc(L["ua"] - 0.28), True), (*zc(L["ua"] - 0.045), False)])
    for o in (t1, t2): o.select_set(True)
    bpy.context.view_layer.objects.active = t1; bpy.ops.object.join()
    out["top_crop"] = t1
    # 3) pleated plaid mini skirt
    out["skirt_mini"] = skirt(ob, arm, mat, L)
    # 4) denim short shorts
    def sh_keep(c, n, nm): return no_limbs(nm)
    out["shorts"] = shell(ob, arm, mat, "shorts", sh_keep, lambda p: 0.006, lambda p: _rgba(PAL["denim"]) if p.z < L["hips"] + 0.05 else _rgba(PAL["denim_l"]),
                          cuts=[(*zc(zcr - 0.035), True), (*zc(L["hips"] + 0.075), False)])
    # 5) thigh-high stockings with a lace top
    def st_keep(c, n, nm): return no_limbs(nm) and abs(c.x) > 0.0
    out["stockings"] = shell(ob, arm, mat, "stockings", st_keep, lambda p: 0.0035, lambda p: _rgba(PAL["lace"]) if p.z > L["hips"] - 0.2 else _rgba(PAL["stock"]),
                             cuts=[(*zc(L["ankle"] + 0.035), True), (*zc(L["hips"] - 0.17), False)])
    for gid, o in out.items():
        o.name = "g_" + gid
        G.export_glb(os.path.join(outdir, "lyra_g_%s.glb" % gid), [o, arm])
        o.hide_viewport = True; o.hide_render = True
    return out
