#!/usr/bin/env python3
"""Convert a source FBX into a temporary geometry-only GLB for Godot's mesh-array exporter.

Usage:
  blender -b --python tools/owner_chars/convert_fbx_to_glb.py -- source.fbx generated.glb

This avoids relying on Godot's optional FBX2glTF loader while keeping the existing export_mesh.gd
binary contract and all mesh nodes/surfaces.
"""
import os
import sys
import bpy
import addon_utils


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if len(args) != 2:
        raise SystemExit("usage: convert_fbx_to_glb.py -- <source.fbx> <output.glb>")
    source, output = [os.path.abspath(p) for p in args]
    if not os.path.isfile(source):
        raise FileNotFoundError(source)
    os.makedirs(os.path.dirname(output), exist_ok=True)

    bpy.ops.wm.read_factory_settings(use_empty=True)
    addon_utils.enable("io_scene_fbx", default_set=True)
    addon_utils.enable("io_scene_gltf2", default_set=True)
    bpy.ops.import_scene.fbx(filepath=source, use_anim=False, use_custom_normals=True)
    meshes = [obj for obj in bpy.context.scene.objects if obj.type == "MESH"]
    if not meshes:
        raise RuntimeError("FBX import produced no mesh objects: " + source)
    triangles = 0
    for obj in meshes:
        obj.data.calc_loop_triangles()
        triangles += len(obj.data.loop_triangles)

    bpy.ops.export_scene.gltf(
        filepath=output,
        export_format="GLB",
        use_selection=False,
        export_apply=True,
        export_skins=False,
        export_animations=False,
        export_morph=False,
        export_materials="NONE",
        export_cameras=False,
        export_lights=False,
    )
    if not os.path.isfile(output) or os.path.getsize(output) < 1024:
        raise RuntimeError("temporary GLB conversion failed: " + output)
    print("FBX_TO_GLB_OK", source, "mesh_objects", len(meshes), "triangles", triangles,
          "output_bytes", os.path.getsize(output))


if __name__ == "__main__":
    main()
