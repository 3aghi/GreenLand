# STATUS: DONE
# PHASE: 9
# DEPENDS: data/flora.json, assets/models/flora/*.glb, ui/lobby_heroes.gd
# SPEC: Catalogue + loader for the 3D flora library (CC-BY packs split into single plants, see assets/CREDITS.md).
#   Three tiers: "decor" (map design only), "gather" (collectable) and "rare" (dragon-class collectables).
#   `build(id)` returns a ready Node3D (standing on y=0, scaled to its catalogue height, idle animation playing).
#   Pure: reads JSON and GLBs only, no autoloads, so tests and the lobby can both use it.
class_name FloraKit
extends RefCounted

const DATA_PATH := "res://data/flora.json"
const TIERS: Array[String] = ["decor", "gather", "rare"]

static var _cache: Array = []

static func all() -> Array:
	if _cache.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		if parsed is Dictionary:
			_cache = (parsed as Dictionary).get("plants", [])
	return _cache

static func ids(tier: String = "") -> Array[String]:
	var out: Array[String] = []
	for p in all():
		if tier == "" or str(p["tier"]) == tier:
			out.append(str(p["id"]))
	return out

static func entry(id: String) -> Dictionary:
	for p in all():
		if str(p["id"]) == id:
			return p
	return {}

## Resource-node model for gatherable flowers whose flora.json entry names `plant_node` = node id (not a hand-built PlantModels node):
## a small cluster of 3 plants. Returns null when no catalogue entry points at this node.
static func node_model(node_id: String) -> Node3D:
	if node_id in PlantModels.IDS: return null
	for p in all():
		if str(p.get("plant_node", "")) != node_id: continue
		var root := Node3D.new()
		for off in [Vector3(0, 0, 0), Vector3(0.28, 0, 0.12), Vector3(-0.2, 0, 0.25)]:
			var one := build(str(p["id"]))
			if one == null: continue
			one.position = off
			one.rotation.y = off.x * 7.0
			root.add_child(one)
		return root if root.get_child_count() > 0 else null
	return null

## Builds one plant. `height` <= 0 uses the catalogue height. Returns null for an unknown id or a missing file.
static func build(id: String, height: float = -1.0) -> Node3D:
	var e := entry(id)
	if e.is_empty():
		return null
	var h := height if height > 0.0 else float(e["height"])
	return LobbyHeroes.build_model(str(e["model"]), h)

static var _mesh_cache: Dictionary = {}

## One merged ArrayMesh (all surfaces keep their materials) of a plant, for MultiMesh scattering.
## Cached per id and height. Returns null when the plant or its file is missing.
static func merged_mesh(id: String, height: float = -1.0) -> ArrayMesh:
	var key := "%s@%.3f" % [id, height]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var root := build(id, height)
	if root == null:
		return null
	var out := ArrayMesh.new()
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var inst := mi as MeshInstance3D
		if inst.mesh == null:
			continue
		var xf := Transform3D.IDENTITY
		var cur: Node = inst
		while cur != null and cur != root:
			if cur is Node3D:
				xf = (cur as Node3D).transform * xf
			cur = cur.get_parent()
		for surf in inst.mesh.get_surface_count():
			var st := SurfaceTool.new()
			st.create_from(inst.mesh, surf)
			var piece := SurfaceTool.new()
			piece.begin(Mesh.PRIMITIVE_TRIANGLES)
			piece.set_material(inst.mesh.surface_get_material(surf))
			piece.append_from(inst.mesh, surf, xf)
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, piece.commit_to_arrays())
			out.surface_set_material(out.get_surface_count() - 1, inst.mesh.surface_get_material(surf))
	root.free()
	_mesh_cache[key] = out
	return out
