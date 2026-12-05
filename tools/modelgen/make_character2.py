"""Character v2: continuous smooth body (Blender Skin modifier + subdivision) + shell clothing + sculpted head + hair strands.
Usage: python make_character2.py <id> [preview]"""
import sys, os, math
sys.path.insert(0, os.path.dirname(__file__))
import bpy, bmesh
from mathutils import Vector as V
import gl_gen as G

PRESETS = {
  "nova": dict(female=True, height=1.66, skin="#f1c7a6", skin2="#e3a98a", hair="#3a2a66", hair2="#5a4290", eyes="#2fa39a",
               top="#2e8c6a", top2="#1f6a50", bottom="#2b3560", boots="#4a3022", accent="#e8be48", style="long"),
  "rowan": dict(female=False, height=1.78, skin="#d8a67e", skin2="#c28f68", hair="#5a3a1c", hair2="#7a5226", eyes="#4b6b3a",
               top="#8a4b2a", top2="#6a3a20", bottom="#33432f", boots="#3a2a1e", accent="#c9a24a", style="short"),
}

def smooth(x, a, b):
    t = max(0.0, min(1.0, (x - a) / (b - a))); return t * t * (3 - 2 * t)

def skin_body(F):
    """Smooth continuous body from a stick graph with per-joint radii (rx, ry)."""
    sh = 0.17 if F else 0.205
    pts = {}   # name -> (pos, rx, ry, parent)
    def add(n, pos, rx, ry, par=None): pts[n] = (V(pos), rx, ry, par)
    if F:
        add("pelvis", (0, 0, 0.93), 0.150, 0.100); add("waist", (0, 0, 1.05), 0.108, 0.082, "pelvis"); add("chest", (0, 0, 1.19), 0.128, 0.098, "waist")
        add("uchest", (0, 0, 1.31), 0.140, 0.086, "chest")
    else:
        add("pelvis", (0, 0, 0.93), 0.150, 0.105); add("waist", (0, 0, 1.06), 0.135, 0.092, "pelvis"); add("chest", (0, 0, 1.20), 0.165, 0.108, "waist")
        add("uchest", (0, 0, 1.32), 0.185, 0.095, "chest")
    add("neck", (0, 0.004, 1.43), 0.048, 0.046, "uchest"); add("neck2", (0, 0.008, 1.50), 0.042, 0.042, "neck")
    for s, sd in ((1, "L"), (-1, "R")):
        add("sh" + sd, (s * (sh + 0.015), 0, 1.365), 0.052, 0.052, "uchest"); add("el" + sd, (s * 0.455, 0.004, 1.365), 0.040, 0.040, "sh" + sd)
        add("wr" + sd, (s * 0.70, 0, 1.365), 0.030, 0.027, "el" + sd); add("ha" + sd, (s * 0.765, 0, 1.365), 0.040, 0.016, "wr" + sd)
        add("fi" + sd, (s * 0.83, 0, 1.365), 0.018, 0.010, "ha" + sd)
        add("hip" + sd, (s * 0.088, 0, 0.88), 0.086 if F else 0.092, 0.092, "pelvis"); add("kn" + sd, (s * 0.092, -0.006, 0.49), 0.058, 0.058, "hip" + sd)
        add("an" + sd, (s * 0.092, 0.0, 0.095), 0.040, 0.040, "kn" + sd); add("ba" + sd, (s * 0.092, -0.115, 0.045), 0.040, 0.032, "an" + sd)
        add("to" + sd, (s * 0.092, -0.175, 0.032), 0.036, 0.022, "ba" + sd)
    names = list(pts)
    me = bpy.data.meshes.new("skinbody"); me.from_pydata([pts[n][0] for n in names], [(names.index(pts[n][3]), i) for i, n in enumerate(names) if pts[n][3]], [])
    ob = bpy.data.objects.new("skinbody", me); bpy.context.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    ob.modifiers.new("Skin", 'SKIN'); sk = me.skin_vertices[0].data
    for i, n in enumerate(names):
        sk[i].radius = (pts[n][1], pts[n][2])
    sk[0].use_root = True
    sub = ob.modifiers.new("Sub", 'SUBSURF'); sub.levels = 1; sub.render_levels = 1
    dg = bpy.context.evaluated_depsgraph_get(); ev = ob.evaluated_get(dg)
    out = bpy.data.meshes.new_from_object(ev); bpy.data.objects.remove(ob)
    return out

def head_mesh(b, hc, P, F):
    bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=28, v_segments=18, radius=1.0)
    for v in bm.verts:
        x, y, z = v.co.x, v.co.y, v.co.z          # unit sphere; face looks toward -Y
        zz = z
        # jaw taper + softly pointed chin
        t = smooth(-zz, 0.05, 1.0)
        x *= 1.0 - 0.38 * t; y *= 1.0 - 0.18 * t
        if -y > 0.55 and zz < -0.55: y -= 0.04
        # cheek fullness, brow ridge
        x *= 1.0 + 0.06 * math.exp(-((zz + 0.2) / 0.3) ** 2)
        v.co = V((x * 0.092, y * 0.1, zz * 0.113)) + hc
    nose = bm.verts.new(V((0, 0, 0)))  # placeholder removed below
    bm.verts.remove(nose)
    # nose bridge + tip: pull vertices near the front centre
    for v in bm.verts:
        rel = v.co - hc
        d = math.hypot(rel.x / 0.02, (rel.z + 0.03) / 0.03)
        if rel.y < -0.06 and d < 1.0: v.co.y -= 0.011 * (1 - d) ** 1.5
        d2 = math.hypot(rel.x / 0.024, (rel.z + 0.062) / 0.011)       # lips
        if rel.y < -0.06 and d2 < 1.0: v.co.y -= 0.006 * (1 - d2)
        d3 = math.hypot(abs(rel.x) - 0.04, (rel.z - 0.0) / 0.03)      # eye sockets slightly sunken
        if rel.y < -0.05 and d3 < 0.035 / 0.03 * 0.7: v.co.y += 0.002
    me = bpy.data.meshes.new("head"); bm.to_mesh(me); bm.free()
    return me

def hair_ribbon(b, pts, w0, w1, depth, color, tag="hair"):
    """Flat tapered ribbon through points (list of Vector), width w0->w1."""
    rings = []
    n = len(pts)
    for i, p in enumerate(pts):
        t = i / (n - 1); w = w0 + (w1 - w0) * t
        d = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized()
        side = d.cross(V((0, 1, 0))).normalized() if abs(d.y) < 0.9 else V((1, 0, 0))
        rings.append((p, side * w, d.cross(side).normalized() * depth))
    return b.loft(rings, color, cap0=True, cap1=True, n=8, tag=tag)

def build(pid):
    P = PRESETS[pid]; F = P["female"]
    G.reset(); b = G.Builder()
    skin, skin2, top, top2, bot, boots, hair, hair2, acc = (P[k] for k in ("skin", "skin2", "top", "top2", "bottom", "boots", "hair", "hair2", "accent"))
    sh = 0.17 if F else 0.205
    # ---- body ----
    body = skin_body(F)
    def body_col(co):
        if co.z < 1.0: return bot
        if 1.0 <= co.z < 1.41 and abs(co.x) < sh + 0.045: return top      # anything peeking through the tunic is shirt-coloured
        return skin
    b.add_body_mesh(body, body_col)
    # ---- head ----
    hc = V((0, 0.003, 1.612))
    hm = head_mesh(b, hc, P, F); b.add_body_mesh(hm, lambda co: skin if co.z > hc.z - 0.095 else skin)
    for v in b.bm.verts:
        if (v.co - hc).length < 0.16 and v.co.z > 1.49 and v not in b.fixed: b.fixed[v] = "J_Bip_C_Head"
    for s in (1, -1):
        e = hc + V((s * 0.041, -0.088, 0.0))
        b.ellipsoid(e, 0.026, 0.012, 0.034, "#fbfbfb", n=14, rings=6, fixed="J_Bip_C_Head")
        b.ellipsoid(e + V((0, -0.006, -0.002)), 0.0215, 0.01, 0.029, P["eyes"], n=14, rings=6, fixed="J_Bip_C_Head")
        b.ellipsoid(e + V((0, -0.011, -0.004)), 0.0125, 0.008, 0.019, "#0d1015", n=12, rings=5, fixed="J_Bip_C_Head")
        b.ellipsoid(e + V((s * -0.006, -0.0175, 0.009)), 0.005, 0.003, 0.006, "#ffffff", n=8, rings=4, fixed="J_Bip_C_Head")
        G_lash = [e + V((s * 0.027, -0.012, 0.013)), e + V((s * 0.012, -0.0155, 0.034)), e + V((s * -0.014, -0.016, 0.035)), e + V((s * -0.028, -0.011, 0.016))]
        hair_ribbon(b, G_lash, 0.0035, 0.0025, 0.0025, "#14121a", tag=None); 
        brow = [hc + V((s * 0.016, -0.0905, 0.052)), hc + V((s * 0.04, -0.0925, 0.0575)), hc + V((s * 0.066, -0.0855, 0.05))]
        hair_ribbon(b, brow, 0.0045, 0.003, 0.003, hair, tag=None)
        b.ellipsoid(hc + V((s * 0.092, 0.004, -0.012)), 0.011, 0.018, 0.028, skin, n=10, rings=5, fixed="J_Bip_C_Head")
        b.ellipsoid(hc + V((s * 0.0, -0.1, -0.067)), 0.0, 0.0, 0.0, skin, n=4, rings=2) if False else None
    b.ellipsoid(hc + V((0, -0.096, -0.063)), 0.016, 0.0045, 0.004, "#c4605c", n=12, rings=4, fixed="J_Bip_C_Head")   # lips
    b.ellipsoid(hc + V((0, -0.0985, -0.043)), 0.0075, 0.006, 0.0075, skin2, n=10, rings=5, fixed="J_Bip_C_Head")             # nose tip
    # fix: every vertex created so far on the head region is rigid to the head
    # ---- hair ----
    cap = bmesh.new(); bmesh.ops.create_uvsphere(cap, u_segments=24, v_segments=14, radius=1.0)
    for v in cap.verts: v.co = V((v.co.x * 0.1, v.co.y * 0.108 + 0.01, v.co.z * 0.118)) + hc + V((0, 0, 0.012))
    kill = [f for f in cap.faces if f.calc_center_median().y < hc.y - 0.035 and f.calc_center_median().z < hc.z + 0.052]
    bmesh.ops.delete(cap, geom=kill, context='FACES')
    cm = bpy.data.meshes.new("cap"); cap.to_mesh(cm); cap.free()
    st = b.add_body_mesh(cm, lambda co: hair)
    for v in b.bm.verts[st:]: b.fixed[v] = "J_Bip_C_Head"
    def strand(pts, w0, w1, d, col, tag=None, fixed=None):
        vs = hair_ribbon(b, pts, w0, w1, d, col, tag=tag or "hairlong")
        if fixed:
            for v in vs: b.fixed[v] = fixed
    # bangs
    for i, x in enumerate((-0.07, -0.035, 0.0, 0.035, 0.07)):
        strand([hc + V((x * 0.6, -0.04, 0.115)), hc + V((x * 0.95, -0.093, 0.082)), hc + V((x * 1.25, -0.103, 0.045 - abs(x) * 0.2))], 0.018, 0.006, 0.007, hair2 if i % 2 else hair, fixed="J_Bip_C_Head")
    for s in (1, -1):
        strand([hc + V((s * 0.09, -0.02, 0.05)), hc + V((s * 0.1, -0.035, -0.02)), hc + V((s * 0.098, -0.04, -0.09)), hc + V((s * 0.09, -0.02, -0.16))], 0.02, 0.008, 0.012, hair2, fixed=None)
    if P["style"] == "long":
        for i in range(7):
            x = (i - 3) * 0.028; k = 1 - abs(i - 3) / 5.0
            strand([hc + V((x, 0.07, 0.08)), hc + V((x * 1.4, 0.115, -0.02)), hc + V((x * 1.6, 0.125, -0.2)), hc + V((x * 1.5, 0.12, -0.38)), hc + V((x * 1.2, 0.11, -0.46 - 0.05 * k))],
                   0.03, 0.01, 0.018, hair if i % 2 == 0 else hair2)
    else:
        strand([hc + V((0, 0.05, 0.1)), hc + V((0, 0.105, 0.03)), hc + V((0, 0.108, -0.04))], 0.07, 0.04, 0.02, hair, fixed="J_Bip_C_Head")
        for x in (-0.05, 0.05):
            strand([hc + V((x, -0.02, 0.118)), hc + V((x * 1.2, -0.06, 0.125)), hc + V((x * 1.4, -0.09, 0.1))], 0.03, 0.012, 0.01, hair2, fixed="J_Bip_C_Head")
    # ---- clothes (shells) ----
    def ring(z, rx, ry, cy=0.0): return (V((0, cy, z)), V((rx, 0, 0)), V((0, ry, 0)))
    wx = 0.108 if F else 0.135
    tun = [ring(0.80 if F else 0.86, 0.172 if F else 0.16, 0.12), ring(0.88, 0.16 if F else 0.155, 0.112), ring(1.0, wx + 0.022, 0.1), ring(1.1, wx + 0.014, 0.104),
           ring(1.22, (0.133 if F else 0.172) + 0.014, 0.108 + 0.012, cy=-0.003), ring(1.33, (0.145 if F else 0.19) + 0.03, 0.105), ring(1.385, 0.095, 0.078), ring(1.42, 0.062, 0.058)]
    b.loft(tun, top, cap0=False, cap1=False, n=22, tag="torso")
    b.loft([ring(1.41, 0.07, 0.066), ring(1.445, 0.058, 0.058)], top2, cap0=False, cap1=False, n=16, tag="torso")   # collar
    b.loft([ring(0.985, wx + 0.026, 0.108), ring(1.03, wx + 0.026, 0.108)], acc, cap0=False, cap1=False, n=22, tag="torso")      # belt
    b.loft([ring(1.0, 0.02, 0.012, cy=-0.116), ring(1.02, 0.02, 0.012, cy=-0.119)], "#f3e6b0", cap0=True, cap1=True, n=8, tag="torso") if False else None
    if F:   # skirt panels over the trousers
        for s in (1, -1):
            pass
    for s in (1, -1):
        # sleeves + cuffs
        b.tube(V((s * (sh + 0.0), 0, 1.365)), V((s * 0.43, 0, 1.365)), [0.062, 0.055, 0.047], top, n=14, tag="arm")
        b.tube(V((s * 0.43, 0, 1.365)), V((s * 0.5, 0, 1.365)), [0.048, 0.052, 0.05], acc, n=14, tag="arm")
        # boots (knee-high) + cuffs
        x = s * 0.092
        b.tube(V((x, -0.004, 0.36)), V((x, 0.0, 0.05)), [0.062, 0.06, 0.05, 0.046], boots, n=14, tag="leg")
        b.tube(V((x, -0.004, 0.37)), V((x, -0.004, 0.33)), [0.068, 0.068], acc, n=14, tag="leg")
        b.loft([(V((x, -0.03, 0.045)), V((0.046, 0, 0)), V((0, 0, 0.044))), (V((x, -0.12, 0.04)), V((0.044, 0, 0)), V((0, 0, 0.038))),
                (V((x, -0.19, 0.028)), V((0.032, 0, 0)), V((0, 0, 0.027)))], boots, cap0=False, cap1=True, n=12, tag="foot")
    # ---- armature ----
    leg_x = 0.088
    B = [("J_Bip_C_Hips", None, V((0, 0, 0.90)), V((0, 0, 0.98))), ("J_Bip_C_Spine", "J_Bip_C_Hips", V((0, 0, 0.98)), V((0, 0, 1.14))),
         ("J_Bip_C_Chest", "J_Bip_C_Spine", V((0, 0, 1.14)), V((0, 0, 1.38))), ("J_Bip_C_Neck", "J_Bip_C_Chest", V((0, 0, 1.38)), V((0, 0, 1.49))),
         ("J_Bip_C_Head", "J_Bip_C_Neck", V((0, 0, 1.49)), V((0, 0, 1.72)))]
    for s, sd in ((1, "L"), (-1, "R")):
        x = s * leg_x
        B += [(f"J_Bip_{sd}_UpperArm", "J_Bip_C_Chest", V((s * (sh + 0.015), 0, 1.365)), V((s * 0.455, 0, 1.365))),
              (f"J_Bip_{sd}_LowerArm", f"J_Bip_{sd}_UpperArm", V((s * 0.455, 0, 1.365)), V((s * 0.70, 0, 1.365))),
              (f"J_Bip_{sd}_Hand", f"J_Bip_{sd}_LowerArm", V((s * 0.70, 0, 1.365)), V((s * 0.83, 0, 1.365))),
              (f"J_Bip_{sd}_UpperLeg", "J_Bip_C_Hips", V((x, 0, 0.88)), V((x, -0.006, 0.49))),
              (f"J_Bip_{sd}_LowerLeg", f"J_Bip_{sd}_UpperLeg", V((x, -0.006, 0.49)), V((x, 0, 0.095))),
              (f"J_Bip_{sd}_Foot", f"J_Bip_{sd}_LowerLeg", V((x, 0, 0.095)), V((x, -0.17, 0.035)))]
    mesh = b.finish(pid)
    arm = G.make_armature(B, "Armature")
    names = [n for n, *_ in B]
    G.TAGS.update({"hairlong": ["J_Bip_C_Head", "J_Bip_C_Neck", "J_Bip_C_Chest", "J_Bip_C_Spine"],
                   "torso": names,
                   "arm": [n for n in names if "Arm" in n or "Hand" in n or n == "J_Bip_C_Chest"],
                   "leg": [n for n in names if "Leg" in n or n == "J_Bip_C_Hips" or "Foot" in n],
                   "foot": [n for n in names if "LowerLeg" in n or "Foot" in n]})
    G.skin_by_distance(mesh, arm, b, B)
    bpy.context.view_layer.objects.active = mesh
    return mesh, arm

if __name__ == "__main__":
    pid = sys.argv[1]; out = os.path.join(os.path.dirname(__file__), "out"); os.makedirs(out, exist_ok=True)
    mesh, arm = build(pid)
    G.export_glb(os.path.join(out, pid + ".glb"), [mesh, arm])
    print("tris", sum(len(p.vertices) - 2 for p in mesh.data.polygons))
    if len(sys.argv) > 2:
        for yaw in (0, 40, 90, 180):
            G.preview(os.path.join(out, f"{pid}_{yaw}.png"), yaw_deg=yaw, size=520, target=(0, 0, 0.9), dist=4.6)
        G.preview(os.path.join(out, f"{pid}_face.png"), yaw_deg=15, size=520, target=(0, 0, 1.58), dist=0.9, lens=60)
