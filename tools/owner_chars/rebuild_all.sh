#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
GODOT_BIN="${GODOT:-godot}"
BLENDER_BIN="${BLENDER:-blender}"
TRIS="${OWNER_HERO_TRIS:-100000}"
TMP="${TMPDIR:-/tmp}/greenland_owner_heroes"
OUT="$ROOT/assets/characters/owner"
GENERATED="$OUT/source_import"

rm -rf "$GENERATED"
mkdir -p "$TMP/bin" "$TMP/textures" "$TMP/bake" "$OUT" /tmp/gl_in "$GENERATED"
trap 'rm -rf "$GENERATED"' EXIT

# Godot's optional FBX2glTF loader is not guaranteed on developer machines/CI.
# Blender imports the FBX, writes a temporary geometry-only GLB, and the existing
# export_mesh.gd then performs the canonical Godot mesh-array extraction.
for name in Boy2 Girl2 GoldenDressGirl WhiteWeddingDressGirl; do
    fbx="$ROOT/source_assets/model_library/owner_characters/$name.fbx"
    tex="$TMP/textures/$name"
    mkdir -p "$tex"
    test -s "$fbx"
    echo "== $name: import original FBX with Blender and extract embedded images =="
    "$BLENDER_BIN" -b --python "$ROOT/tools/owner_chars/convert_fbx_to_glb.py" -- \
        "$fbx" "$GENERATED/$name.glb"
    python3 "$ROOT/tools/owner_chars/fbx_textures.py" "$fbx" "$tex"
done

"$GODOT_BIN" --headless --editor --path "$ROOT" --import

for name in Boy2 Girl2 GoldenDressGirl WhiteWeddingDressGirl; do
    tex="$TMP/textures/$name"
    bake="$TMP/bake/$name"
    bin="$TMP/bin/$name.bin"
    mkdir -p "$bake"

    echo "== $name: export all converted FBX mesh surfaces with Godot =="
    "$GODOT_BIN" --headless --path "$ROOT" -s res://tools/owner_chars/export_mesh.gd -- \
        "res://assets/characters/owner/source_import/$name.glb" "$bin"

    echo "== $name: simplify to $TRIS triangles and prepare aligned bake meshes =="
    python3 "$ROOT/tools/owner_chars/build_character.py" "$name" "$bin" "$OUT" "$tex" \
        --tris "$TRIS" --bake-dir "$bake"

    echo "== $name: transfer high-poly surface normals into a 2K tangent map =="
    "$BLENDER_BIN" -b --python "$ROOT/tools/owner_chars/bake_normals.py" -- \
        "$bake/${name}_high.ply" "$bake/${name}_low.obj" "$tex/baked_normal.png"

    echo "== $name: embed albedo, ORM and baked normal textures in final GLB =="
    python3 "$ROOT/tools/owner_chars/build_character.py" "$name" "$bin" "$OUT" "$tex" --tris "$TRIS"
done

echo "OWNER_HERO_REBUILD_OK"
ls -lh "$OUT"/*.glb "$OUT"/*_albedo.png "$OUT"/*_orm.png
