"""Minimal glTF 2.0 binary writer for one skinned mesh (positions, normals, uv, colours, joints/weights, optional textures)."""
import json, struct, io
import numpy as np


def _pad(b, ch=b'\x00'):
    return b + ch * ((4 - len(b) % 4) % 4)


def write_glb(path, name, P, N, UV, I, COL, bones, J_world, W4, J4, material):
    """bones: list of (name, parent_name|None); J_world: name -> world position (bind pose, identity rotations);
    W4/J4: (n,4) weights / joint indices; COL: (n,4) float colours or None; material: dict (see below)."""
    buf = io.BytesIO()
    views, accessors = [], []

    def add(data, target=None, comp=None, typ=None, count=None, mn=None, mx=None, norm=False):
        off = buf.tell()
        raw = data.tobytes()
        buf.write(raw)
        buf.write(b'\x00' * ((4 - len(raw) % 4) % 4))
        v = {"buffer": 0, "byteOffset": off, "byteLength": len(raw)}
        if target: v["target"] = target
        views.append(v)
        a = {"bufferView": len(views) - 1, "componentType": comp, "count": count, "type": typ}
        if mn is not None: a["min"] = mn; a["max"] = mx
        if norm: a["normalized"] = True
        accessors.append(a)
        return len(accessors) - 1

    n = len(P)
    attrs = {}
    attrs["POSITION"] = add(P.astype(np.float32), 34962, 5126, "VEC3", n, P.min(0).tolist(), P.max(0).tolist())
    attrs["NORMAL"] = add(N.astype(np.float32), 34962, 5126, "VEC3", n)
    attrs["TEXCOORD_0"] = add(UV.astype(np.float32), 34962, 5126, "VEC2", n)
    if COL is not None:
        attrs["COLOR_0"] = add(np.clip(COL * 65535.0 + 0.5, 0, 65535).astype(np.uint16), 34962, 5123, "VEC4", n, norm=True)
    attrs["JOINTS_0"] = add(J4.astype(np.uint8), 34962, 5121, "VEC4", n)
    attrs["WEIGHTS_0"] = add(W4.astype(np.float32), 34962, 5126, "VEC4", n)
    idx = add(I.astype(np.uint32), 34963, 5125, "SCALAR", len(I))
    # joints
    names = [b[0] for b in bones]
    ibm = np.zeros((len(bones), 16), np.float32)
    for i, nm in enumerate(names):
        m = np.eye(4, dtype=np.float32)
        m[:3, 3] = -np.asarray(J_world[nm], np.float32)       # inverse of translate(world pos); column-major below
        ibm[i] = m.T.reshape(-1)
    ibm_acc = add(ibm, None, 5126, "MAT4", len(bones))
    # images / textures
    images, textures = [], []
    def add_image(png_or_jpg, mime):
        off = buf.tell(); buf.write(png_or_jpg); buf.write(b'\x00' * ((4 - len(png_or_jpg) % 4) % 4))
        views.append({"buffer": 0, "byteOffset": off, "byteLength": len(png_or_jpg)})
        images.append({"bufferView": len(views) - 1, "mimeType": mime})
        textures.append({"source": len(images) - 1})
        return len(textures) - 1
    pbr = {"metallicFactor": material.get("metallic", 0.0), "roughnessFactor": material.get("roughness", 0.7)}
    mat = {"name": name, "doubleSided": True, "pbrMetallicRoughness": pbr}
    if material.get("base_tex"):
        pbr["baseColorTexture"] = {"index": add_image(*material["base_tex"])}
        pbr["baseColorFactor"] = [1, 1, 1, 1]
    else:
        pbr["baseColorFactor"] = [1, 1, 1, 1]            # colours come from COLOR_0
    if material.get("orm_tex"):
        pbr["metallicRoughnessTexture"] = {"index": add_image(*material["orm_tex"])}
        pbr["metallicFactor"] = 1.0; pbr["roughnessFactor"] = 1.0
    if material.get("normal_tex"):
        mat["normalTexture"] = {"index": add_image(*material["normal_tex"])}
    # nodes: 0 = scene root (character), 1 = skinned mesh, then bones
    nodes = [{"name": name, "children": []}, {"name": name + "_mesh", "mesh": 0, "skin": 0}]
    bone_node = {}
    for nm, parent in bones:
        bone_node[nm] = len(nodes)
        pos = np.asarray(J_world[nm], float) - (np.asarray(J_world[parent], float) if parent else 0.0)
        nodes.append({"name": nm, "translation": [float(v) for v in pos]})
    for nm, parent in bones:
        if parent:
            nodes[bone_node[parent]].setdefault("children", []).append(bone_node[nm])
    nodes[0]["children"] = [1, bone_node[bones[0][0]]]
    gltf = {
        "asset": {"version": "2.0", "generator": "GreenLand tools/owner_chars"},
        "scene": 0, "scenes": [{"nodes": [0]}], "nodes": nodes,
        "meshes": [{"name": name, "primitives": [{"attributes": attrs, "indices": idx, "material": 0, "mode": 4}]}],
        "skins": [{"name": name + "_skin", "joints": [bone_node[nm] for nm in names], "skeleton": bone_node[names[0]],
                   "inverseBindMatrices": ibm_acc}],
        "materials": [mat], "accessors": accessors, "bufferViews": views, "buffers": [{"byteLength": buf.tell()}],
    }
    if images: gltf["images"] = images; gltf["textures"] = textures
    js = _pad(json.dumps(gltf, separators=(',', ':')).encode(), b' ')
    bn = _pad(buf.getvalue())
    with open(path, 'wb') as f:
        f.write(struct.pack('<4sII', b'glTF', 2, 12 + 8 + len(js) + 8 + len(bn)))
        f.write(struct.pack('<I4s', len(js), b'JSON')); f.write(js)
        f.write(struct.pack('<I4s', len(bn), b'BIN\x00')); f.write(bn)
