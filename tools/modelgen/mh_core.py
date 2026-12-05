"""MakeHuman (CC0 assets) -> numpy helpers: base mesh, morph targets, skeleton joints, bone weights.
MH_DATA must point at makehuman/makehuman/data of https://github.com/makehumancommunity/makehuman (assets are CC0)."""
import os, json, math
import numpy as np

MH = os.environ.get("MH_DATA", "/home/claude/makehumancommunity/makehuman/makehuman/data")

def load_base():
    v = []; vt = []; faces = []; fuv = []; fgroup = []; cur = None
    for l in open(os.path.join(MH, "3dobjs/base.obj")):
        if l.startswith("v "): v.append([float(x) for x in l.split()[1:4]])
        elif l.startswith("vt "): vt.append([float(x) for x in l.split()[1:3]])
        elif l.startswith("g "): cur = l.split()[1]
        elif l.startswith("f "):
            parts = [p.split("/") for p in l.split()[1:]]
            faces.append([int(p[0]) - 1 for p in parts]); fuv.append([int(p[1]) - 1 if len(p) > 1 and p[1] else -1 for p in parts]); fgroup.append(cur)
    return np.array(v) * 0.1, np.array(vt), faces, fuv, fgroup     # decimetres -> metres

def load_target(rel):
    p = os.path.join(MH, "targets", rel + ".target")
    idx = []; d = []
    for l in open(p):
        if l.startswith("#") or not l.strip(): continue
        a = l.split()
        if len(a) >= 4: idx.append(int(a[0])); d.append([float(a[1]), float(a[2]), float(a[3])])
    return np.array(idx, dtype=int), np.array(d) * 0.1

def apply(verts, rel, w=1.0):
    try: idx, d = load_target(rel)
    except FileNotFoundError:
        print("missing target", rel); return
    if len(idx): verts[idx] += d * w

def load_rig():
    sk = json.load(open(os.path.join(MH, "rigs/default.mhskel")))
    wj = json.load(open(os.path.join(MH, "rigs/default_weights.mhw")))
    return sk, wj["weights"]

def joint_pos(sk, verts, name):
    return verts[sk["joints"][name]].mean(axis=0)
def bone_head(sk, verts, b): return joint_pos(sk, verts, sk["bones"][b]["head"])
def bone_tail(sk, verts, b): return joint_pos(sk, verts, sk["bones"][b]["tail"])

# VRM humanoid bone <- MakeHuman bone prefixes (first matching rule wins; deeper bones fold into their VRM ancestor)
RULES = [("spine05", "Hips"), ("root", "Hips"), ("pelvis", "Hips"), ("spine04", "Spine"), ("spine03", "Spine"), ("spine02", "Chest"), ("spine01", "Chest"),
         ("breast", "Chest"), ("clavicle", "Chest"), ("shoulder", "UpperArm"), ("neck", "Neck"),
         ("upperarm", "UpperArm"), ("lowerarm", "LowerArm"), ("wrist", "Hand"), ("metacarpal", "Hand"), ("finger", "Hand"),
         ("upperleg", "UpperLeg"), ("lowerleg", "LowerLeg"), ("foot", "Foot"), ("toe", "Foot")]
def vrm_of(bone):
    side = "L" if bone.endswith(".L") else ("R" if bone.endswith(".R") else "C")
    for pre, vb in RULES:
        if bone.startswith(pre):
            if vb in ("Hips", "Spine", "Chest", "Neck"): return "J_Bip_C_" + vb
            if side == "C":  # pelvis etc. without side
                return "J_Bip_C_Hips"
            return "J_Bip_%s_%s" % (side, vb)
    return "J_Bip_C_Head"     # head, jaw, eyes, tongue, facial muscles ...

def collapse_weights(weights, nverts, extra_mask_prefixes=()):
    """-> (nverts, dict vrm_bone->array), masks dict name->array (sum of MH bone weights whose name starts with prefix)."""
    out = {}
    masks = {p: np.zeros(nverts) for p in extra_mask_prefixes}
    for bone, lst in weights.items():
        vb = vrm_of(bone)
        a = out.setdefault(vb, np.zeros(nverts))
        for i, w in lst:
            a[i] += w
            for p in extra_mask_prefixes:
                if bone.startswith(p): masks[p][i] += w
    return out, masks
