#!/usr/bin/env python3
"""Bake a tangent-space normal map from the original high-poly FBX mesh to its simplified T-pose mesh.

Run through Blender, not system Python:
  blender -b --python tools/owner_chars/bake_normals.py -- high.ply low.obj output_normal.png

The build pipeline writes both meshes in the same game-space T-pose before A-pose skinning.
"""
import os
import sys
import bpy
import addon_utils


def _args():
    values = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if len(values) != 3:
        raise SystemExit("usage: bake_normals.py -- <high.ply> <low.obj> <output_normal.png>")
    return [os.path.abspath(v) for v in values]


def _new_objects(before):
    return [obj for obj in bpy.context.scene.objects if obj not in before]


def _import_ply(path):
    before = set(bpy.context.scene.objects)
    if hasattr(bpy.ops.wm, "ply_import"):
        bpy.ops.wm.ply_import(filepath=path, forward_axis="NEGATIVE_Z", up_axis="Y")
    else:
        addon_utils.enable("io_mesh_ply", default_set=True)
        bpy.ops.import_mesh.ply(filepath=path)
    objects = [o for o in _new_objects(before) if o.type == "MESH"]
    if not objects:
        raise RuntimeError("high-poly PLY import produced no mesh")
    if len(objects) > 1:
        bpy.ops.object.select_all(action="DESELECT")
        for obj in objects:
            obj.select_set(True)
        bpy.context.view_layer.objects.active = objects[0]
        bpy.ops.object.join()
    return objects[0]


def _import_obj(path):
    before = set(bpy.context.scene.objects)
    if hasattr(bpy.ops.wm, "obj_import"):
        bpy.ops.wm.obj_import(filepath=path, forward_axis="NEGATIVE_Z", up_axis="Y")
    else:
        addon_utils.enable("io_scene_obj", default_set=True)
        bpy.ops.import_scene.obj(filepath=path, axis_forward="-Z", axis_up="Y")
    objects = [o for o in _new_objects(before) if o.type == "MESH"]
    if not objects:
        raise RuntimeError("low-poly OBJ import produced no mesh")
    if len(objects) > 1:
        bpy.ops.object.select_all(action="DESELECT")
        for obj in objects:
            obj.select_set(True)
        bpy.context.view_layer.objects.active = objects[0]
        bpy.ops.object.join()
    return objects[0]


def main():
    high_path, low_path, output_path = _args()
    for path in (high_path, low_path):
        if not os.path.isfile(path):
            raise FileNotFoundError(path)
    os.makedirs(os.path.dirname(output_path), exist_ok=True)

    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    high = _import_ply(high_path)
    low = _import_obj(low_path)
    high.name = "OwnerHero_HighPoly"
    low.name = "OwnerHero_LowPoly"
    if high.data.polygons:
        for polygon in high.data.polygons:
            polygon.use_smooth = True
    if low.data.polygons:
        for polygon in low.data.polygons:
            polygon.use_smooth = True

    if low.data.uv_layers.active is None or len(low.data.uv_layers.active.data) == 0:
        bpy.ops.object.select_all(action="DESELECT")
        low.select_set(True)
        bpy.context.view_layer.objects.active = low
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.smart_project(island_margin=0.004)
        bpy.ops.object.mode_set(mode="OBJECT")

    image = bpy.data.images.new("OwnerHero_Normal_2K", width=2048, height=2048, alpha=False, float_buffer=False)
    image.colorspace_settings.name = "Non-Color"
    material = bpy.data.materials.new("OwnerHero_NormalBake")
    material.use_nodes = True
    nodes = material.node_tree.nodes
    nodes.clear()
    output = nodes.new("ShaderNodeOutputMaterial")
    principled = nodes.new("ShaderNodeBsdfPrincipled")
    texture = nodes.new("ShaderNodeTexImage")
    texture.image = image
    material.node_tree.links.new(principled.outputs["BSDF"], output.inputs["Surface"])
    nodes.active = texture
    low.data.materials.clear()
    low.data.materials.append(material)

    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 1
    scene.render.resolution_x = 2048
    scene.render.resolution_y = 2048
    scene.render.resolution_percentage = 100
    scene.render.bake.use_selected_to_active = True
    scene.render.bake.use_cage = False
    scene.render.bake.cage_extrusion = 0.025
    scene.render.bake.max_ray_distance = 0.045
    scene.render.bake.margin = 12
    scene.render.bake.normal_space = "TANGENT"

    bpy.ops.object.select_all(action="DESELECT")
    high.select_set(True)
    low.select_set(True)
    bpy.context.view_layer.objects.active = low
    bpy.ops.object.bake(type="NORMAL")

    image.filepath_raw = output_path
    image.file_format = "PNG"
    image.save()
    if not os.path.isfile(output_path) or os.path.getsize(output_path) < 4096:
        raise RuntimeError("normal bake did not produce a usable 2K PNG")
    print("NORMAL_BAKE_OK", output_path, os.path.getsize(output_path), "bytes",
          "high_tris", len(high.data.polygons), "low_tris", len(low.data.polygons))


if __name__ == "__main__":
    main()
