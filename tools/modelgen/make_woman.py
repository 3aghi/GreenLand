"""Semi-realistic adult female BASE body (clothes are added later): smooth sculpted body, defined face, hair, hands with fingers,
feet with toes, skin-tone underwear shell. VRM-named skeleton. Usage: python make_woman.py <id> [preview]"""
import sys, os, math
sys.path.insert(0, os.path.dirname(__file__))
import bpy, bmesh
from mathutils import Vector as V
T = lambda *a: V(a)
import gl_gen as G

PRESETS = {
  "lyra": dict(skin="#efc3a2", skin_shade="#d9a384", lips="#c4605f", hair="#2a1a14", hair2="#4a2f22", hair3="#6b4630", eyes="#4a8a7a", brow="#2a1a14", under="#e9e2dc"),
}
def sstep(x, a, b):
    t = max(0.0, min(1.0, (x - a) / (b - a))); return t * t * (3 - 2 * t)
def gauss(d): return math.exp(-d * d)

def skin_body(subdiv=2):
    pts = {}
    def add(n, pos, rx, ry, par=None): pts[n] = (V(pos), rx, ry, par)
    add("pelvis", (0, 0, 0.93), 0.150, 0.100); add("waist", (0, 0, 1.07), 0.106, 0.078, "pelvis"); add("ribs", (0, 0, 1.17), 0.118, 0.088, "waist")
    add("chest", (0, 0, 1.27), 0.128, 0.090, "ribs"); add("uchest", (0, 0, 1.34), 0.130, 0.078, "chest")
    add("neck", (0, 0.006, 1.415), 0.043, 0.042, "uchest"); add("neck2", (0, 0.012, 1.47), 0.040, 0.040, "neck")
    for s, sd in ((1, "L"), (-1, "R")):
        add("cl" + sd, (s * 0.10, -0.005, 1.375), 0.030, 0.034, "uchest")
        add("sh" + sd, (s * 0.185, 0.0, 1.365), 0.046, 0.046, "cl" + sd); add("bi" + sd, (s * 0.31, 0.0, 1.362), 0.040, 0.040, "sh" + sd)
        add("el" + sd, (s * 0.455, 0.005, 1.36), 0.034, 0.034, "bi" + sd); add("fo" + sd, (s * 0.58, 0.0, 1.362), 0.034, 0.030, "el" + sd)
        add("wr" + sd, (s * 0.70, 0.0, 1.362), 0.024, 0.019, "fo" + sd); add("pa" + sd, (s * 0.745, 0.0, 1.36), 0.036, 0.012, "wr" + sd)
        add("hip" + sd, (s * 0.088, 0.0, 0.875), 0.088, 0.096, "pelvis"); add("th" + sd, (s * 0.092, -0.002, 0.66), 0.074, 0.076, "hip" + sd)
        add("kn" + sd, (s * 0.092, -0.008, 0.475), 0.054, 0.056, "th" + sd); add("ca" + sd, (s * 0.09, 0.012, 0.31), 0.050, 0.054, "kn" + sd)
        add("an" + sd, (s * 0.088, 0.004, 0.085), 0.034, 0.034, "ca" + sd); add("ba" + sd, (s * 0.088, -0.095, 0.042), 0.040, 0.030, "an" + sd)
        add("to" + sd, (s * 0.088, -0.15, 0.028), 0.040, 0.020, "ba" + sd)
    names = list(pts)
    me = bpy.data.meshes.new("skinbody"); me.from_pydata([pts[n][0] for n in names], [(names.index(pts[n][3]), i) for i, n in enumerate(names) if pts[n][3]], [])
    ob = bpy.data.objects.new("skinbody", me); bpy.context.collection.objects.link(ob); bpy.context.view_layer.objects.active = ob
    ob.modifiers.new("Skin", 'SKIN'); sk = me.skin_vertices[0].data
    for i, n in enumerate(names): sk[i].radius = (pts[n][1], pts[n][2])
    sk[0].use_root = True
    sub = ob.modifiers.new("Sub", 'SUBSURF'); sub.levels = subdiv; sub.render_levels = subdiv
    ev = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()); out = bpy.data.meshes.new_from_object(ev); bpy.data.objects.remove(ob)
    # ---- sculpt the female form ----
    bm = bmesh.new(); bm.from_mesh(out)
    for v in bm.verts:
        x, y, z = v.co; ax = abs(x); sg = 1 if x >= 0 else -1
        torso = ax < 0.2 and 0.78 < z < 1.42
        if torso and y < 0.0:   # bust
            d = math.hypot((ax - 0.062) / 0.062, (z - 1.225) / 0.062)
            g = gauss(d * 1.15)
            v.co.y -= 0.050 * g; v.co.x += sg * 0.008 * g; v.co.z -= 0.004 * g
        if ax < 0.2 and 0.84 < z < 1.04 and y > 0.0:   # glutes
            d = math.hypot((ax - 0.078) / 0.075, (z - 0.915) / 0.075)
            v.co.y += 0.046 * gauss(d * 1.1)
        if ax < 0.2 and 0.84 < z < 1.0 and y < 0.0:   # lower belly / pubic mound very subtle
            v.co.y -= 0.004 * gauss((z - 0.9) / 0.06)
        if 0.45 < z < 0.8 and ax > 0.04:                # inner-thigh gap closer at top
            pass
        if 1.0 < z < 1.12 and ax < 0.16:                # waist definition
            v.co.x *= 1.0 - 0.06 * gauss((z - 1.07) / 0.05)
        if z > 1.42 and ax < 0.08 and y < 0.0:           # throat/clavicle hollow
            pass
    bm.to_mesh(out); bm.free()
    return out

def shell_from_region(me, pred, offset):
    """Duplicate the faces whose all vertices satisfy pred, push along normals: a conforming garment layer (underwear)."""
    bm = bmesh.new(); bm.from_mesh(me); bm.normal_update()
    faces = [f for f in bm.faces if all(pred(v.co) for v in f.verts)]
    for f in bm.faces: f.select = False
    keep = set(faces)
    geom = bmesh.ops.duplicate(bm, geom=faces)["geom"]
    nv = [g for g in geom if isinstance(g, bmesh.types.BMVert)]
    for v in nv: v.co += v.normal * offset
    nf = [g for g in geom if isinstance(g, bmesh.types.BMFace)]
    delete = [f for f in bm.faces if f in keep]
    bmesh.ops.delete(bm, geom=delete, context='FACES')
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')
    out = bpy.data.meshes.new("shell"); bm.to_mesh(out); bm.free()
    return out

def head_mesh(hc):
    bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=36, v_segments=26, radius=1.0)
    for v in bm.verts:
        x, y, z = v.co
        # y<0 is the face side. unit sphere -> head
        ang = z                                     # -1 chin ... +1 crown
        # cranium slightly narrower on top, jaw tapers with an angular line, chin
        wid = 1.0
        if z < 0.15: wid *= 1.0 - 0.34 * sstep(0.15 - z, 0.0, 1.0) - 0.10 * sstep(0.15 - z, 0.4, 1.0)
        if z > 0.3: wid *= 1.0 - 0.10 * sstep(z, 0.3, 1.0)
        x *= wid
        depth = 1.0
        if y < 0 and z < -0.55: y -= 0.10 * sstep(-z, 0.55, 1.0) * (-y)       # chin forward
        if y > 0: y *= 1.0 + 0.06 * sstep(z, -0.2, 0.6)
        # cheekbones
        x *= 1.0 + 0.05 * gauss((z + 0.18) / 0.28) * (1 if y < 0 else 0)
        v.co = V((x * 0.078, y * 0.1, z * 0.112)) + hc
    for v in bm.verts:
        r = v.co - hc
        if r.y < -0.04:
            # nose: bridge + tip + wings
            bridge = gauss(r.x / 0.011) * sstep(-r.z, -0.04, -0.01) * sstep(0.055, -r.z, 0.0) if False else 0
            nb = gauss(r.x / 0.013) * gauss((r.z + 0.012) / 0.034)
            nt = gauss(math.hypot(r.x / 0.014, (r.z + 0.040) / 0.012))
            nw = gauss(math.hypot((abs(r.x) - 0.016) / 0.008, (r.z + 0.038) / 0.009))
            v.co.y -= 0.0075 * nb + 0.012 * nt + 0.005 * nw
            # brow ridge, lips
            v.co.y -= 0.004 * gauss((r.z - 0.032) / 0.012) * gauss(r.x / 0.05)
            lu = gauss(math.hypot(r.x / 0.022, (r.z + 0.058) / 0.0065)); ll = gauss(math.hypot(r.x / 0.020, (r.z + 0.0725) / 0.0075))
            v.co.y -= 0.0055 * lu + 0.006 * ll
            v.co.y += 0.0035 * gauss((r.z + 0.0655) / 0.0028) * gauss(r.x / 0.02)       # mouth line
            # eye sockets sunken a touch
            for s in (1, -1):
                v.co.y += 0.0035 * gauss(math.hypot((r.x - s * 0.031) / 0.021, (r.z - 0.012) / 0.017))
    me = bpy.data.meshes.new("head"); bm.to_mesh(me); bm.free()
    return me

def ribbon(b, pts, w0, w1, d, col, tag=None, fixed=None, n=8):
    rings = []; m = len(pts)
    for i, p in enumerate(pts):
        t = i / (m - 1); w = w0 + (w1 - w0) * t
        tan = (pts[min(i + 1, m - 1)] - pts[max(i - 1, 0)]).normalized()
        side = tan.cross(V((0, 1, 0))).normalized() if abs(tan.y) < 0.9 else V((1, 0, 0))
        rings.append((p, side * w, tan.cross(side).normalized() * d))
    vs = b.loft(rings, col, cap0=True, cap1=True, n=n, tag=tag)
    if fixed:
        for v in vs: b.fixed[v] = fixed
    return vs

def build(pid):
    P = PRESETS[pid]
    G.reset(); b = G.Builder()
    skin, shade, lips, hair, hair2, hair3, under = (P[k] for k in ("skin", "skin_shade", "lips", "hair", "hair2", "hair3", "under"))
    HEAD = "J_Bip_C_Head"
    # ---- body ----
    body = skin_body(2)
    def body_col(co):
        c = V((0, 0, 0))
        # slightly warmer/darker at knees, elbows, ankles
        for p, r in ((V((0.092, -0.008, 0.475)), 0.05), (V((-0.092, -0.008, 0.475)), 0.05), (V((0.455, 0.005, 1.36)), 0.045), (V((-0.455, 0.005, 1.36)), 0.045)):
            if (co - p).length < r: return shade
        return skin
    b.add_body_mesh(body, body_col)
    # underwear shells (conforming layer)
    bra = shell_from_region(body, lambda c: 1.2 < c.z < 1.305 and abs(c.x) < 0.17, 0.0035)
    b.add_body_mesh(bra, lambda c: under)
    def brief_ok(c):
        edge = 0.80 + 0.12 * min(1.0, abs(c.x) / 0.16) ** 1.5
        return edge < c.z < 0.985 + 0.02 * min(1.0, abs(c.x) / 0.16) and abs(c.x) < 0.2
    briefs = shell_from_region(body, brief_ok, 0.004)
    b.add_body_mesh(briefs, lambda c: under)
    # ---- head ----
    hc = V((0, 0.004, 1.57))
    hm = head_mesh(hc); st = b.add_body_mesh(hm, lambda co: skin if True else skin)
    # colour: blush + lip tint + nose/ear shade
    b.bm.verts.ensure_lookup_table()
    for v in b.bm.verts[st:]:
        b.fixed[v] = HEAD
        r = v.co - hc
        if r.y < -0.05:
            lip = gauss(math.hypot(r.x / 0.026, (r.z + 0.0655) / 0.0105))
            blush = 0.35 * gauss(math.hypot((abs(r.x) - 0.045) / 0.022, (r.z + 0.03) / 0.022))
            nose = 0.25 * gauss(math.hypot(r.x / 0.014, (r.z + 0.040) / 0.014))
            col = V(G.rgba(skin)[:3]); lc = V(G.rgba(lips)[:3]); sh = V(G.rgba(shade)[:3])
            col = col.lerp(sh, blush + nose); col = col.lerp(lc, min(1.0, lip * 1.3))
            for l in v.link_loops: l[b.col] = (col.x, col.y, col.z, 1.0)
    for v in b.bm.verts:
        if (v.co - hc).length < 0.20 and v.co.z > 1.47 and v not in b.fixed: b.fixed[v] = HEAD
    # eyes + lids + lashes + brows
    for s in (1, -1):
        e = hc + V((s * 0.031, -0.078, 0.013))
        b.ellipsoid(e, 0.0148, 0.0125, 0.0125, "#f4f1ee", n=16, rings=8, fixed=HEAD)
        b.ellipsoid(e + V((0, -0.0075, 0)), 0.0098, 0.0072, 0.0098, P["eyes"], n=16, rings=6, fixed=HEAD)
        b.ellipsoid(e + V((0, -0.0105, 0)), 0.0048, 0.0042, 0.0048, "#0a0a0d", n=12, rings=5, fixed=HEAD)
        b.ellipsoid(e + V((s * -0.0035, -0.0128, 0.0035)), 0.0022, 0.0015, 0.0022, "#ffffff", n=8, rings=4, fixed=HEAD)
        # upper lid (skin shell over the top of the eye) + lash line
        lid = [e + V((s * 0.0165, -0.002, 0.002)), e + V((s * 0.009, -0.0085, 0.0105)), e + V((0, -0.0105, 0.0135)), e + V((s * -0.009, -0.0095, 0.0115)), e + V((s * -0.0165, -0.004, 0.003))]
        ribbon(b, lid, 0.0024, 0.0024, 0.0026, shade, fixed=HEAD, n=6)
        lash = [p + V((0, -0.0012, 0.0012)) for p in lid]
        lash = [lash[0] + V((s * 0.003, 0, -0.001))] + lash[1:4] + [lash[4] + V((s * -0.002, 0, -0.001))]
        ribbon(b, lash, 0.0016, 0.0012, 0.0015, "#15110f", fixed=HEAD, n=6)
        lower = [e + V((s * 0.0155, -0.0035, -0.0035)), e + V((s * 0.006, -0.0098, -0.0105)), e + V((s * -0.006, -0.0094, -0.0105)), e + V((s * -0.0155, -0.0045, -0.0045))]
        ribbon(b, lower, 0.0012, 0.0012, 0.0012, shade, fixed=HEAD, n=6)
        brow = [hc + V((s * 0.012, -0.0905, 0.050)), hc + V((s * 0.030, -0.0925, 0.0555)), hc + V((s * 0.050, -0.0875, 0.0535)), hc + V((s * 0.066, -0.076, 0.044))]
        ribbon(b, brow, 0.0055, 0.002, 0.0028, P["brow"], fixed=HEAD, n=6)
        # ears
        b.ellipsoid(hc + V((s * 0.0775, 0.006, -0.004)), 0.007, 0.015, 0.024, skin, n=10, rings=5, fixed=HEAD)
    # ---- hair ----
    cap = bmesh.new(); bmesh.ops.create_uvsphere(cap, u_segments=30, v_segments=18, radius=1.0)
    for v in cap.verts: v.co = V((v.co.x * 0.0865, v.co.y * 0.1075 + 0.006, v.co.z * 0.1185)) + hc + V((0, 0.0, 0.006))
    kill = [f for f in cap.faces if f.calc_center_median().y < hc.y - 0.02 and f.calc_center_median().z < hc.z + 0.058]
    bmesh.ops.delete(cap, geom=kill, context='FACES')
    cm = bpy.data.meshes.new("cap"); cap.to_mesh(cm); cap.free()
    st = b.add_body_mesh(cm, lambda co: hair)
    for v in b.bm.verts[st:]: b.fixed[v] = HEAD
    import random; random.seed(7)
    def wave(base, drift, n, amp, ph): return [base + T(drift.x * t, drift.y * t, drift.z * t) + T(math.sin(t * 6.0 + ph) * amp, math.cos(t * 5 + ph) * amp * 0.5, 0) for t in [i / (n - 1) for i in range(n)]]
    cols = [hair, hair2, hair3]
    # front: side-swept fringe
    for i in range(7):
        x = -0.06 + i * 0.02
        p = [hc + T(x * 0.4 + 0.01, -0.03, 0.118), hc + T(x * 0.9 + 0.01, -0.087, 0.098), hc + T(x * 1.4 + 0.012, -0.099, 0.060 - i * 0.002), hc + T(x * 1.6 + 0.02, -0.088, 0.015 - i * 0.003)]
        ribbon(b, p, 0.017, 0.004, 0.006, cols[i % 3], fixed=HEAD)
    # long layered hair down the back and over the shoulders
    for i in range(16):
        a = (i / 15.0 - 0.5) * 2.0                     # -1..1 across the head
        x0 = a * 0.075; ph = i * 1.3
        p = [hc + T(x0, 0.05, 0.10), hc + T(x0 * 1.15, 0.098, 0.02), hc + T(x0 * 1.22 + math.sin(ph) * 0.01, 0.112, -0.1),
             hc + T(x0 * 1.18 + math.sin(ph + 1) * 0.02, 0.112, -0.24), hc + T(x0 * 1.1 + math.sin(ph + 2) * 0.025, 0.106, -0.38 - 0.03 * abs(a)), hc + T(x0 * 1.0 + math.sin(ph + 3) * 0.02, 0.098, -0.46 - 0.05 * abs(a))]
        ribbon(b, p, 0.026, 0.006, 0.013, cols[i % 3], tag="hairlong")
    for s in (1, -1):    # front locks over the shoulders
        for k in range(3):
            p = [hc + T(s * 0.082, -0.01 - k * 0.006, 0.07 - k * 0.02), hc + T(s * (0.094 + k * 0.004), -0.025, -0.02), hc + T(s * (0.1 + k * 0.006), -0.03, -0.15), hc + T(s * (0.104 + k * 0.006), -0.018, -0.3 - k * 0.03), hc + T(s * (0.1 + k * 0.006), -0.01, -0.4 - k * 0.04)]
            ribbon(b, p, 0.016, 0.005, 0.009, cols[(k + 1) % 3], tag="hairlong")
    # ---- hands: fingers + thumb ----
    for s in (1, -1):
        base = V((s * 0.775, 0, 1.362))
        for fi, (yo, ln) in enumerate(((-0.0245, 0.064), (-0.0085, 0.072), (0.0085, 0.068), (0.0245, 0.055))):
            k0 = base + T(0, yo, 0.0); k1 = k0 + T(s * ln * 0.55, 0, -0.002); k2 = k1 + T(s * ln * 0.3, 0, -0.003); k3 = k2 + T(s * ln * 0.2, 0, -0.004)
            ribbon(b, [k0, k1, k2, k3], 0.0075, 0.0052, 0.0072, skin, tag="hand", n=8)
        th = [base + T(s * -0.03, -0.028, -0.002), base + T(s * 0.005, -0.045, -0.006), base + T(s * 0.03, -0.062, -0.01), base + T(s * 0.048, -0.074, -0.012)]
        ribbon(b, th, 0.0095, 0.0062, 0.0085, skin, tag="hand", n=8)
        # toes
        x = s * 0.088
        for ti, (xo, ln) in enumerate(((-0.017, 0.016), (-0.008, 0.015), (0.002, 0.014), (0.0115, 0.012), (0.02, 0.01))):
            if s < 0: xo = -xo
            b.ellipsoid(V((x + xo * s * (1 if s > 0 else 1) if False else x + (xo if s > 0 else xo), -0.17 - ln * 0.3, 0.018)), 0.0075, ln * 0.7, 0.0085, skin, n=8, rings=4, tag="foot")
    # ---- armature ----
    B = [("J_Bip_C_Hips", None, V((0, 0, 0.90)), V((0, 0, 0.98))), ("J_Bip_C_Spine", "J_Bip_C_Hips", V((0, 0, 0.98)), V((0, 0, 1.14))),
         ("J_Bip_C_Chest", "J_Bip_C_Spine", V((0, 0, 1.14)), V((0, 0, 1.36))), ("J_Bip_C_Neck", "J_Bip_C_Chest", V((0, 0, 1.36)), V((0, 0, 1.46))),
         ("J_Bip_C_Head", "J_Bip_C_Neck", V((0, 0, 1.46)), V((0, 0, 1.70)))]
    for s, sd in ((1, "L"), (-1, "R")):
        B += [(f"J_Bip_{sd}_UpperArm", "J_Bip_C_Chest", V((s * 0.185, 0, 1.365)), V((s * 0.455, 0, 1.36))),
              (f"J_Bip_{sd}_LowerArm", f"J_Bip_{sd}_UpperArm", V((s * 0.455, 0, 1.36)), V((s * 0.70, 0, 1.362))),
              (f"J_Bip_{sd}_Hand", f"J_Bip_{sd}_LowerArm", V((s * 0.70, 0, 1.362)), V((s * 0.84, 0, 1.362))),
              (f"J_Bip_{sd}_UpperLeg", "J_Bip_C_Hips", V((s * 0.088, 0, 0.875)), V((s * 0.092, -0.008, 0.475))),
              (f"J_Bip_{sd}_LowerLeg", f"J_Bip_{sd}_UpperLeg", V((s * 0.092, -0.008, 0.475)), V((s * 0.088, 0.004, 0.085))),
              (f"J_Bip_{sd}_Foot", f"J_Bip_{sd}_LowerLeg", V((s * 0.088, 0.004, 0.085)), V((s * 0.088, -0.16, 0.035)))]
    mesh = b.finish(pid)
    arm = G.make_armature(B, "Armature")
    names = [n for n, *_ in B]
    G.TAGS.update({"hairlong": ["J_Bip_C_Head", "J_Bip_C_Neck", "J_Bip_C_Chest", "J_Bip_C_Spine"],
                   "hand": [n for n in names if "Hand" in n or "LowerArm" in n], "foot": [n for n in names if "LowerLeg" in n or "Foot" in n]})
    G.skin_by_distance(mesh, arm, b, B)
    bpy.context.view_layer.objects.active = mesh
    return mesh, arm

if __name__ == "__main__":
    pid = sys.argv[1]; out = os.path.join(os.path.dirname(__file__), "out"); os.makedirs(out, exist_ok=True)
    mesh, arm = build(pid)
    G.export_glb(os.path.join(out, pid + ".glb"), [mesh, arm])
    print("tris", sum(len(p.vertices) - 2 for p in mesh.data.polygons))
    if len(sys.argv) > 2:
        for yaw in (0, 35, 90, 180):
            G.preview(os.path.join(out, f"{pid}_{yaw}.png"), yaw_deg=yaw, size=620, target=(0, 0, 0.92), dist=4.9)
        G.preview(os.path.join(out, f"{pid}_face.png"), yaw_deg=12, size=620, target=(0, 0, 1.57), dist=0.75, lens=70)
        G.preview(os.path.join(out, f"{pid}_torso.png"), yaw_deg=30, size=620, target=(0, 0, 1.1), dist=1.9, lens=60)
