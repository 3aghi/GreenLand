#!/usr/bin/env python3
"""Build a rigged owner-hero GLB from the original high-resolution FBX mesh.

Usage:
  python3 tools/owner_chars/build_character.py Boy2 mesh.bin out_dir [texture_dir] --tris 100000
  python3 tools/owner_chars/build_character.py Boy2 mesh.bin out_dir [texture_dir] --tris 100000 --bake-dir /tmp/owner_bake

The optional bake directory receives a full-resolution PLY and a simplified T-pose OBJ.
Use bake_normals.py (Blender/Cycles) between the two build passes to create a tangent-space normal map.
"""
import argparse
import io
import os
import sys
import glob
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common import load_bin, to_game_space, simplify
from landmarks import CHARACTERS
import rig
from rig import BONES
import paint
from glb_writer import write_glb


def _encode_png(image, size):
    from PIL import Image
    image = image.convert("RGB")
    image.thumbnail((size, size), Image.Resampling.LANCZOS)
    stream = io.BytesIO()
    image.save(stream, format="PNG", optimize=True)
    return stream.getvalue(), "image/png"


def load_textures(tex_dir, prefix_hint):
    """Load extracted FBX basecolor/normal/roughness/metallic maps without lossy normal-map compression."""
    from PIL import Image
    if not tex_dir or not os.path.isdir(tex_dir):
        return {}

    files = [f for f in glob.glob(os.path.join(tex_dir, "*"))
             if f.lower().endswith((".jpg", ".jpeg", ".png", ".tif", ".tiff"))]

    def find(kind):
        matches = [f for f in files if kind in os.path.basename(f).lower()]
        return sorted(matches)[0] if matches else None

    out = {}
    base = find("basecolor") or find("albedo") or find("diffuse")
    # FBX Video nodes sometimes have generic filenames. A single extracted image is the only safe fallback.
    if base is None and len(files) == 1:
        generic = files[0]
        filename = os.path.basename(generic).lower()
        if not any(kind in filename for kind in ("normal", "roughness", "metallic", "occlusion", "orm")):
            base = generic
    if base:
        out["base_tex"] = _encode_png(Image.open(base), 2048)

    normal = next((f for f in files if "baked_normal" in os.path.basename(f).lower()), None)
    normal = normal or find("normal") or find("normalmap")
    if normal:
        out["normal_tex"] = _encode_png(Image.open(normal), 2048)

    rough, metal = find("roughness"), find("metallic")
    if rough or metal:
        r = Image.open(rough).convert("L") if rough else None
        m = Image.open(metal).convert("L") if metal else None
        size = (r or m).size
        r = r or Image.new("L", size, 128)
        m = m or Image.new("L", size, 0)
        r = r.resize(size, Image.Resampling.LANCZOS)
        m = m.resize(size, Image.Resampling.LANCZOS)
        orm = Image.merge("RGB", (Image.new("L", size, 255), r, m))
        out["orm_tex"] = _encode_png(orm, 2048)
    return out


def write_bake_meshes(directory, name, high_p, high_n, high_i, low_p, low_n, low_uv, low_i):
    """Write aligned game-space high/low meshes for a selected-to-active tangent normal bake."""
    os.makedirs(directory, exist_ok=True)
    high_path = os.path.join(directory, name + "_high.ply")
    low_path = os.path.join(directory, name + "_low.obj")

    header = (
        "ply\nformat binary_little_endian 1.0\n"
        f"element vertex {len(high_p)}\n"
        "property float x\nproperty float y\nproperty float z\n"
        "property float nx\nproperty float ny\nproperty float nz\n"
        f"element face {len(high_i) // 3}\n"
        "property list uchar int vertex_indices\nend_header\n"
    )
    vertices = np.concatenate([high_p, high_n], axis=1).astype("<f4", copy=False)
    faces = np.empty((len(high_i) // 3,), dtype=[("count", "u1"), ("indices", "<i4", (3,))])
    faces["count"] = 3
    faces["indices"] = np.asarray(high_i, dtype=np.int32).reshape(-1, 3)
    with open(high_path, "wb") as f:
        f.write(header.encode("ascii"))
        vertices.tofile(f)
        faces.tofile(f)

    with open(low_path, "w", encoding="utf-8") as f:
        f.write("# GreenLand owner hero low-poly T-pose; coordinates match the high-poly PLY\n")
        for p in low_p:
            f.write("v %.8f %.8f %.8f\n" % tuple(p))
        for uv in low_uv:
            f.write("vt %.8f %.8f\n" % tuple(uv))
        for normal in low_n:
            f.write("vn %.8f %.8f %.8f\n" % tuple(normal))
        for tri in np.asarray(low_i, dtype=np.int64).reshape(-1, 3):
            a, b, c = (int(v) + 1 for v in tri)
            f.write(f"f {a}/{a}/{a} {b}/{b}/{b} {c}/{c}/{c}\n")
    print("normal-bake inputs:", high_path, low_path)


def build(name, bin_path, out_dir, tex_dir=None, tris=100000, bake_dir=None):
    if name not in CHARACTERS:
        raise ValueError("unknown character: " + name)
    L = CHARACTERS[name]
    P, N, UV, I = load_bin(bin_path)
    P, N, _ = to_game_space(P, N, L["height"])
    high_p, high_n, high_i = P.copy(), N.copy(), I.copy()

    P, N, UV, I = simplify(P, N, UV, I, tris)
    print(f"{name}: {len(high_p)} source vertices -> {len(P)} low-poly vertices, {len(I) // 3} tris (target {tris})")
    if bake_dir:
        write_bake_meshes(bake_dir, name, high_p, high_n, high_i, P, N, UV, I)

    J, A = rig.fit_joints(P, L, L["arm_down_deg"])
    Wv = rig.compute_weights(P, I, J, L)
    Wv = rig.add_secondary(P, Wv, J, L, L["kind"])
    Wv /= np.maximum(Wv.sum(1, keepdims=True), 1e-9)
    P, N = rig.bake_apose(P, N, Wv, J, A, L)

    order = np.argsort(-Wv, axis=1)[:, :4]
    W4 = np.take_along_axis(Wv, order, 1)
    W4 /= np.maximum(W4.sum(1, keepdims=True), 1e-9)
    J4 = order
    Jw = {bone: np.asarray(J[bone], float) for bone, _ in BONES if bone in J}
    for bone in ("skirt_f", "skirt_b", "skirt_l", "skirt_r"):
        Jw[bone] = Jw["pelvis"].copy()

    mat = dict(L.get("material", {}))
    tex = load_textures(tex_dir, name)
    mat.update(tex)
    COL = None

    if not tex.get("base_tex"):
        weld, _, adjacency = rig.weld_adjacency(P, I)
        COL = paint.paint(P, N, Wv, J, L, L["palette"], adjacency, weld)
        os.makedirs(out_dir, exist_ok=True)
        albedo_path = os.path.join(out_dir, L["uid"] + "_albedo.png")
        paint.write_albedo_atlas(UV, I, COL, albedo_path, 2048)
        with open(albedo_path, "rb") as f:
            mat["base_tex"] = (f.read(), "image/png")
        # Texture replaces COLOR_0, avoiding double multiplication of the vertex palette.
        COL = None

    if not tex.get("orm_tex"):
        os.makedirs(out_dir, exist_ok=True)
        orm_path = os.path.join(out_dir, L["uid"] + "_orm.png")
        paint.write_orm_atlas(P, UV, I, Wv, L, orm_path, 2048)
        with open(orm_path, "rb") as f:
            mat["orm_tex"] = (f.read(), "image/png")
        mat["metallic"] = 1.0
        mat["roughness"] = 1.0

    os.makedirs(out_dir, exist_ok=True)
    out = os.path.join(out_dir, L["uid"] + ".glb")
    write_glb(out, L["uid"], P, N, UV, I, COL, BONES, Jw, W4, J4, mat)
    print("wrote", out, os.path.getsize(out) // 1024, "KB",
          "normal map" if tex.get("normal_tex") else "no baked normal map",
          "metallic cloth" if L["uid"] == "golden_girl" else "")
    os.makedirs("/tmp/gl_in", exist_ok=True)
    np.savez(os.path.join("/tmp/gl_in", f"built_{name}.npz"),
             P=P, N=N, I=I, W4=W4, J4=J4, COL=COL if COL is not None else np.zeros(1))
    return out


if __name__ == "__main__":
    from PIL import Image
    parser = argparse.ArgumentParser(description="Build a rigged GreenLand owner hero")
    parser.add_argument("name", choices=sorted(CHARACTERS))
    parser.add_argument("mesh_bin")
    parser.add_argument("out_dir")
    parser.add_argument("texture_dir", nargs="?", default=None)
    parser.add_argument("--tris", type=int, default=100000)
    parser.add_argument("--bake-dir", default=None)
    args = parser.parse_args()
    build(args.name, args.mesh_bin, args.out_dir, args.texture_dir, args.tris, args.bake_dir)
