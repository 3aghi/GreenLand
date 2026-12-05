"""Parametric humanoid -> VRM-named skinned GLB (T-pose, faces +Z in Godot). Usage:
   python make_character.py <id> [preview]    (params in PRESETS below)"""
import sys, os, math, json
sys.path.insert(0, os.path.dirname(__file__))
import bpy
from mathutils import Vector as V
import gl_gen as G

PRESETS = {
  "nova": dict(female=True, height=1.66, skin="#f0c8a8", hair="#3b2a5e", hair_style="long", eyes="#3aa6a0",
               top="#2f8f6f", bottom="#33406b", boots="#4a3322", accent="#e8c14a"),
  "rowan": dict(female=False, height=1.78, skin="#d9a982", hair="#5a3a1c", hair_style="short", eyes="#4b6b3a",
               top="#8a4b2a", bottom="#3a4a3a", boots="#3a2a1e", accent="#c9a24a"),
}

def build(pid):
    P = PRESETS[pid]; F = P["female"]
    G.reset(); b = G.Builder()
    # ---- proportions (metres, standing T-pose, feet at z=0, facing -Y) ----
    sh = 0.17 if F else 0.205          # half shoulder width
    hip_w = 0.165 if F else 0.15
    waist = 0.12 if F else 0.145
    leg_x = 0.085 if F else 0.09
    def ring(z, rx, ry, cy=0.0): return (V((0, cy, z)), V((rx, 0, 0)), V((0, ry, 0)))
    skin, top, bot, boots, hair, acc = P["skin"], P["top"], P["bottom"], P["boots"], P["hair"], P["accent"]
    # torso: trousers/hips then shirt
    b.loft([ring(0.84, hip_w * 0.9, 0.10), ring(0.92, hip_w, 0.108), ring(1.03, waist + 0.01, 0.092)], bot, cap0=True, cap1=False, n=16)
    b.loft([ring(1.02, waist + 0.012, 0.094), ring(1.12, waist + 0.005, 0.098),
            ring(1.26, sh * 0.88, 0.112 if F else 0.108, cy=-0.004), ring(1.36, sh * 0.98, 0.09), ring(1.415, 0.075, 0.07)], top, cap0=False, cap1=True, n=16)
    if F:   # bust
        b.ellipsoid(V((0.062, -0.082, 1.255)), 0.055, 0.05, 0.05, top); b.ellipsoid(V((-0.062, -0.082, 1.255)), 0.055, 0.05, 0.05, top)
    b.tube(V((0, 0, 1.39)), V((0, 0, 1.50)), [0.048, 0.043, 0.042], skin, n=12)
    # belt + collar accents
    b.loft([ring(1.015, waist + 0.016, 0.098), ring(1.055, waist + 0.016, 0.098)], acc, cap0=False, cap1=False, n=16)
    # head
    hc = V((0, 0.0, 1.605)); b.ellipsoid(hc, 0.092, 0.1, 0.115, skin, n=16, rings=9, fixed="J_Bip_C_Head")
    for s in (1, -1):
        e = V((s * 0.04, -0.082, 1.612))
        b.ellipsoid(e, 0.023, 0.014, 0.03, "#fafafa", n=10, rings=5, fixed="J_Bip_C_Head")
        b.ellipsoid(e + V((0, -0.008, -0.002)), 0.016, 0.01, 0.024, P["eyes"], n=10, rings=5, fixed="J_Bip_C_Head")
        b.ellipsoid(e + V((0, -0.014, -0.002)), 0.008, 0.006, 0.013, "#101015", n=8, rings=4, fixed="J_Bip_C_Head")
        b.tube(V((s * 0.02, -0.089, 1.652)), V((s * 0.062, -0.082, 1.658)), [0.005, 0.0055, 0.004], hair, n=6, fixed="J_Bip_C_Head")
        b.ellipsoid(V((s * 0.093, 0.0, 1.595)), 0.012, 0.02, 0.03, skin, n=8, rings=4, fixed="J_Bip_C_Head")   # ears
    b.ellipsoid(V((0, -0.098, 1.58)), 0.013, 0.014, 0.016, "#d9a58a" if skin != "#d9a58a" else "#c8957a", n=8, rings=4, fixed="J_Bip_C_Head")
    b.ellipsoid(V((0, -0.093, 1.545)), 0.022, 0.008, 0.008, "#b5524f", n=8, rings=4, fixed="J_Bip_C_Head")
    # hair
    b.ellipsoid(hc + V((0, 0.012, 0.022)), 0.101, 0.108, 0.108, hair, n=16, rings=8, fixed="J_Bip_C_Head")
    b.ellipsoid(hc + V((0, -0.075, 0.075)), 0.1, 0.04, 0.035, hair, n=12, rings=5, fixed="J_Bip_C_Head")   # fringe
    if P["hair_style"] == "long":
        b.loft([(V((0, 0.07, 1.64)), V((0.096, 0, 0)), V((0, 0.05, 0))), (V((0, 0.095, 1.5)), V((0.105, 0, 0)), V((0, 0.05, 0))),
                (V((0, 0.115, 1.35)), V((0.11, 0, 0)), V((0, 0.055, 0))), (V((0, 0.12, 1.2)), V((0.09, 0, 0)), V((0, 0.05, 0))),
                (V((0, 0.12, 1.12)), V((0.04, 0, 0)), V((0, 0.03, 0)))], hair, cap0=False, cap1=True, n=12, tag="hairlong")
    # legs + feet (right side = -X)
    for s, sd in ((1, "L"), (-1, "R")):
        x = s * leg_x
        b.tube(V((x, 0, 0.86)), V((x, -0.005, 0.5)), [0.088 if F else 0.094, 0.082, 0.07, 0.056], bot, n=12, tag="leg")
        b.tube(V((x, -0.005, 0.5)), V((x, 0.0, 0.1)), [0.056, 0.06, 0.05, 0.04], bot, n=12, tag="leg")
        b.tube(V((x, 0.0, 0.2)), V((x, 0.0, 0.07)), [0.052, 0.056, 0.05], boots, n=12, tag="leg")      # boot shaft
        b.loft([(V((x, 0.04, 0.06)), V((0.05, 0, 0)), V((0, 0.0, 0.05))), (V((x, -0.07, 0.045)), V((0.052, 0, 0)), V((0, 0, 0.042))),
                (V((x, -0.17, 0.03)), V((0.04, 0, 0)), V((0, 0, 0.03)))], boots, cap0=True, cap1=True, n=10, tag="foot")
    # arms (T-pose along X)
    for s, sd in ((1, "L"), (-1, "R")):
        sx = s * sh * 0.95
        b.tube(V((sx, 0, 1.365)), V((s * 0.455, 0, 1.365)), [0.052, 0.048, 0.04], top, n=10, tag="arm")
        b.tube(V((s * 0.455, 0, 1.365)), V((s * 0.70, 0, 1.365)), [0.04, 0.036, 0.03], skin, n=10, tag="arm")
        b.tube(V((s * 0.70, 0, 1.365)), V((s * 0.79, 0, 1.365)), [0.03, 0.04, 0.034, 0.018], skin, n=10, squash=0.55, tag="arm")
    # ---- armature (VRM humanoid names) ----
    B = [("J_Bip_C_Hips", None, V((0, 0, 0.90)), V((0, 0, 0.98))),
         ("J_Bip_C_Spine", "J_Bip_C_Hips", V((0, 0, 0.98)), V((0, 0, 1.14))),
         ("J_Bip_C_Chest", "J_Bip_C_Spine", V((0, 0, 1.14)), V((0, 0, 1.38))),
         ("J_Bip_C_Neck", "J_Bip_C_Chest", V((0, 0, 1.38)), V((0, 0, 1.49))),
         ("J_Bip_C_Head", "J_Bip_C_Neck", V((0, 0, 1.49)), V((0, 0, 1.72)))]
    for s, sd in ((1, "L"), (-1, "R")):
        x = s * leg_x
        B += [(f"J_Bip_{sd}_UpperArm", "J_Bip_C_Chest", V((s * sh * 0.95, 0, 1.365)), V((s * 0.455, 0, 1.365))),
              (f"J_Bip_{sd}_LowerArm", f"J_Bip_{sd}_UpperArm", V((s * 0.455, 0, 1.365)), V((s * 0.70, 0, 1.365))),
              (f"J_Bip_{sd}_Hand", f"J_Bip_{sd}_LowerArm", V((s * 0.70, 0, 1.365)), V((s * 0.80, 0, 1.365))),
              (f"J_Bip_{sd}_UpperLeg", "J_Bip_C_Hips", V((x, 0, 0.88)), V((x, -0.005, 0.5))),
              (f"J_Bip_{sd}_LowerLeg", f"J_Bip_{sd}_UpperLeg", V((x, -0.005, 0.5)), V((x, 0, 0.09))),
              (f"J_Bip_{sd}_Foot", f"J_Bip_{sd}_LowerLeg", V((x, 0, 0.09)), V((x, -0.16, 0.04)))]
    G.TAGS.update({"hairlong": ["J_Bip_C_Head", "J_Bip_C_Neck", "J_Bip_C_Chest"],
                   "leg": [n for n, *_ in B if "Leg" in n or "Hips" in n or "Foot" in n],
                   "foot": [n for n, *_ in B if "LowerLeg" in n or "Foot" in n],
                   "arm": [n for n, *_ in B if "Arm" in n or "Hand" in n or "Chest" in n]})
    mesh = b.finish(pid)
    arm = G.make_armature(B, "Armature")
    G.skin_by_distance(mesh, arm, b, B)
    return mesh, arm

if __name__ == "__main__":
    pid = sys.argv[1]; out = os.path.join(os.path.dirname(__file__), "out"); os.makedirs(out, exist_ok=True)
    mesh, arm = build(pid)
    G.export_glb(os.path.join(out, pid + ".glb"), [mesh, arm])
    print("tris", sum(len(p.vertices) - 2 for p in mesh.data.polygons))
    if len(sys.argv) > 2:
        for yaw in (0, 90, 180, 40):
            G.preview(os.path.join(out, f"{pid}_{yaw}.png"), yaw_deg=yaw, size=520, target=(0, 0, 0.9), dist=4.6)
