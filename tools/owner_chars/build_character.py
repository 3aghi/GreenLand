#!/usr/bin/env python3
"""Builds one game-ready rigged character GLB from an exported FBX mesh.

  python3 tools/owner_chars/build_character.py <Name> <mesh.bin> <out_dir> [texture_dir] [--tris 36000]

Steps: orient (front = -Z) + scale -> attribute-aware decimation -> skeleton fit -> harmonic skin weights -> arm-lowering to
an A-pose -> (textures | provisional palette) -> glb with skin. See tools/owner_chars/README.md.
"""
import io, os, sys, glob
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common import load_bin, to_game_space, simplify
from landmarks import CHARACTERS
import rig
from rig import BONES, BONE_INDEX
import paint
from glb_writer import write_glb


def load_textures(tex_dir, prefix_hint):
    """Returns the material dict for any texture maps found (basecolor / normal / roughness / metallic)."""
    from PIL import Image
    if not tex_dir or not os.path.isdir(tex_dir):
        return {}
    def find(kind):
        c = [f for f in glob.glob(os.path.join(tex_dir, '*')) if kind in os.path.basename(f).lower()
             and f.lower().endswith(('.jpg', '.jpeg', '.png'))]
        return sorted(c)[0] if c else None
    def enc(im, size, q=88):
        im = im.convert('RGB')
        if max(im.size) > size: im = im.resize((size, size), Image.LANCZOS)
        b = io.BytesIO(); im.save(b, 'JPEG', quality=q, optimize=True); return b.getvalue(), 'image/jpeg'
    out = {}
    f = find('basecolor') or find('albedo') or find('diffuse')
    if f: out['base_tex'] = enc(Image.open(f), 2048)
    f = find('normal')
    if f: out['normal_tex'] = enc(Image.open(f), 1024, 92)
    fr, fm = find('roughness'), find('metallic')
    if fr or fm:
        r = Image.open(fr).convert('L') if fr else None
        m = Image.open(fm).convert('L') if fm else None
        size = (r or m).size
        r = r or Image.new('L', size, 200); m = m or Image.new('L', size, 0)
        m = m.resize(size)
        orm = Image.merge('RGB', (Image.new('L', size, 255), r, m))
        out['orm_tex'] = enc(orm, 1024, 90)
    return out


def bake_textures(name, L, P0, N0, UV, I, Ph, Nh, K, size=2048):
    """Self-made textures (the original .fbm never existed): sharpened per-texel region albedo, hi-res normal map,
    occlusion / roughness / metallic. Region classes come from paint.py (0 cloth, 1 skin, 2 hair, 3 boots, 4 trim)."""
    from PIL import Image, ImageFilter
    from bake_normal import bake_normal_map
    from paint import hexc
    pal = L["palette"]
    PAL = np.stack([hexc(pal["cloth"]), hexc(pal["skin"]), hexc(pal["hair"]), hexc(pal["boots"]), hexc(pal.get("trim", pal["cloth"]))])
    onehot = np.eye(5, dtype=np.float32)[K]
    rgb, cover, ex = bake_normal_map(P0, N0, UV, I, Ph, Nh, size, extra=onehot)
    Image.fromarray(rgb).save(os.path.join("/tmp/gl_in", f"normal_{name}.png"))
    wgt = np.maximum(ex, 1e-4) ** 7                       # sharpen: crisp region borders inside a triangle
    wgt /= wgt.sum(-1, keepdims=True)
    albedo = wgt @ PAL
    nrm = rgb.astype(np.float32) / 255.0 * 2 - 1
    slope = np.clip(np.hypot(nrm[..., 0], nrm[..., 1]), 0, 1)        # how far the fine detail leans from the surface
    ao = 1.0 - 0.55 * np.clip(slope * 1.6, 0, 1)
    rng = np.random.default_rng(7)
    mott = rng.normal(0, 1, (size // 4, size // 4)).astype(np.float32)
    mott = np.asarray(Image.fromarray(((mott * 20) + 128).clip(0, 255).astype(np.uint8)).resize((size, size), Image.BICUBIC), np.float32) / 128.0 - 1.0
    cloth_w = wgt[..., 0:1] + wgt[..., 4:5]
    detail = 1.0 + 0.06 * mott[..., None] * (0.4 + cloth_w)
    albedo = np.clip(albedo * (0.55 + 0.45 * ao[..., None]) * detail, 0, 1)
    # skin: soft warm blush towards the cheeks / knuckles is not possible without a face map; keep it clean
    base = Image.fromarray((albedo * 255 + 0.5).astype(np.uint8))
    mat = {}
    b = io.BytesIO(); base.save(b, 'JPEG', quality=90, optimize=True); mat["base_tex"] = (b.getvalue(), 'image/jpeg')
    b = io.BytesIO(); Image.fromarray(rgb).save(b, 'JPEG', quality=90); mat["normal_tex"] = (b.getvalue(), 'image/jpeg')
    rough = wgt @ np.array([0.62, 0.55, 0.42, 0.5, 0.35], np.float32)
    metal0 = float(L.get("material", {}).get("metallic", 0.0))
    metal = (wgt[..., 0] + wgt[..., 4]) * metal0 * 1.4 + wgt[..., 4] * 0.35
    orm = np.stack([ao, rough, np.clip(metal, 0, 1)], -1)
    b = io.BytesIO(); Image.fromarray((orm * 255 + 0.5).astype(np.uint8)).resize((1024, 1024), Image.LANCZOS).save(b, 'JPEG', quality=88)
    mat["orm_tex"] = (b.getvalue(), 'image/jpeg')
    print(f"textures baked: albedo {size}px, normal, ORM; UV coverage {cover:.1%}")
    return mat


def build(name, bin_path, out_dir, tex_dir=None, tris=36000):
    L = CHARACTERS[name]
    H = L["height"]
    P, N, UV, I = load_bin(bin_path)
    P, N, _ = to_game_space(P, N, H)
    Ph, Nh = P.copy(), N.copy()                     # hi-res copy for the normal-map bake
    P, N, UV, I = simplify(P, N, UV, I, tris)
    P0, N0 = P.copy(), N.copy()
    print(f"{name}: {len(P)} verts, {len(I)//3} tris after decimation")
    J, A = rig.fit_joints(P, L, L["arm_down_deg"])
    Wv = rig.compute_weights(P, I, J, L)
    Wv = rig.add_secondary(P, Wv, J, L, L["kind"])
    Wv /= np.maximum(Wv.sum(1, keepdims=True), 1e-9)
    P, N = rig.bake_apose(P, N, Wv, J, A, L)
    # top-4 weights
    order = np.argsort(-Wv, axis=1)[:, :4]
    W4 = np.take_along_axis(Wv, order, 1); W4 /= np.maximum(W4.sum(1, keepdims=True), 1e-9)
    J4 = order
    # bind pose joint positions
    Jw = {n: np.asarray(J[n], float) for n, _ in BONES if n in J}
    for sd in ("l", "r"):
        pass
    for nm in ("skirt_f", "skirt_b", "skirt_l", "skirt_r"):
        Jw[nm] = Jw["pelvis"].copy()
    mat = dict(L.get("material", {}))
    tex = load_textures(tex_dir, name)
    COL = None
    if tex.get("base_tex"):
        mat.update(tex)
    else:
        mat.update({k: v for k, v in tex.items() if k != "base_tex"})
        w, nv, Aw = rig.weld_adjacency(P, I)
        COL = paint.paint(P, N, Wv, J, L, L["palette"], Aw, w)
        if "--no-bake" not in sys.argv:
            COL = None
            mat.update(bake_textures(name, L, P0, N0, UV, I, Ph, Nh, paint.paint.last_classes))
    os.makedirs(out_dir, exist_ok=True)
    out = os.path.join(out_dir, L["uid"] + ".glb")
    write_glb(out, L["uid"], P, N, UV, I, COL, BONES, Jw, W4, J4, mat)
    print("wrote", out, os.path.getsize(out) // 1024, "KB", "(textured)" if tex.get("base_tex") else "(provisional palette)")
    np.savez(os.path.join("/tmp/gl_in", f"built_{name}.npz"), P=P, N=N, I=I, W4=W4, J4=J4, COL=COL if COL is not None else np.zeros(1))
    return out


if __name__ == '__main__':
    a = [x for x in sys.argv[1:] if not x.startswith('--')]
    tris = 36000
    if '--tris' in sys.argv: tris = int(sys.argv[sys.argv.index('--tris') + 1])
    a = [x for x in a if not x.isdigit()]
    build(a[0], a[1], a[2], a[3] if len(a) > 3 else None, tris)
