# STATUS: DONE
# PHASE: 9
# DEPENDS: sim/world_def.gd, sim/terrain_sampler.gd, assets/models/landmarks/*.glb
# SPEC: Visible 3D landmarks of the canonical world (data/world.json `landmarks`): settlements, ruins, mines, boss arenas
#   and resource sites are built from the fantasy RTS kit (assets/models/landmarks). Each landmark is a deterministic
#   cluster of pieces (plan()), streamed in when the camera is within LOAD_M and freed again beyond UNLOAD_M, and every
#   piece stands on the terrain height. Beacons and dungeon entrances / boss altars are handled elsewhere (structure_view).
class_name LandmarkView
extends Node3D

const DIR := "res://assets/models/landmarks/"
const LOAD_M := 320.0
const UNLOAD_M := 420.0
const CHECK_S := 0.6

var world_seed := 0
var _landmarks: Array = []
var _live: Dictionary = {}         # landmark id -> Node3D
var _solid: Dictionary = {}        # landmark id -> Array of Vector3(x, z, radius): footprints the player cannot walk through
var _cache: Dictionary = {}        # file -> {scene, size}
var _t := 0.0

## Regional look of a landmark: "frost", "ember", "reef" or "meadow" (from the biome of its region in world.json).
static func theme_of(lm: Dictionary) -> String:
	var wd := WorldDef.shared()
	var biome := str(wd.find(wd.regions(), str(lm.get("region", ""))).get("biome", ""))
	match biome:
		"frost_highlands", "glacier": return "frost"
		"ember_isle", "volcanic": return "ember"
		"coral_reef", "shore": return "reef"
	return "meadow"

## Colour multiplier applied to every material of a landmark of the given theme (snow-cold, sun-baked, sea-washed).
const THEME_TINT := {"frost": Color(0.80, 0.90, 1.08), "ember": Color(1.08, 0.86, 0.70), "reef": Color(0.92, 1.0, 1.04), "meadow": Color.WHITE}

## Cluster layout for one landmark: [{file, x, z, yaw, w | h}] with offsets in metres from the landmark position.
## w = target width of the longest horizontal side, h = target height.
static func plan(lm: Dictionary) -> Array:
	var kind := str(lm.get("kind", ""))
	var theme := theme_of(lm)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(lm.get("id", "")))
	var out: Array = []
	match kind:
		"settlement":
			out.append({"file": "village_market", "x": 0.0, "z": 0.0, "yaw": rng.randf() * TAU, "w": 11.0})
			var houses := ["house", "houses", "shack", "house", "storage_house", "house"]
			if theme == "frost": houses = ["storage_house", "shack", "storage_house", "shack", "houses", "storage_house"]
			elif theme == "ember": houses = ["shack", "storage_house", "shack", "houses", "storage_house", "shack"]
			elif theme == "reef": houses = ["shack", "house", "shack", "houses", "shack", "house"]
			for i in houses.size():
				var a := TAU * float(i) / float(houses.size()) + rng.randf_range(-0.15, 0.15)
				var r := 17.0 + rng.randf_range(-2.0, 3.0)
				out.append({"file": houses[i], "x": cos(a) * r, "z": sin(a) * r, "yaw": -a + PI * 0.5, "w": rng.randf_range(6.5, 9.0)})
			out.append({"file": "market_stalls", "x": -10.0, "z": 10.0, "yaw": 0.4, "w": 8.0})
			out.append({"file": "watch_tower", "x": 6.0, "z": -30.0, "yaw": 0.0, "h": 11.0})
			out.append({"file": "logs", "x": 14.0, "z": 12.0, "yaw": 1.0, "w": 4.0})
			match theme:
				"frost":    # stone watch-posts and a hall instead of fields
					out.append({"file": "wooden_encampment", "x": 28.0, "z": -8.0, "yaw": 0.3, "w": 14.0})
					out.append({"file": "stone_tower", "x": -24.0, "z": -14.0, "yaw": 0.5, "h": 11.0})
				"ember":    # forge town: walled, with a second tower
					out.append({"file": "wooden_encampment", "x": -26.0, "z": -8.0, "yaw": 0.2, "w": 14.0})
					out.append({"file": "stone_tower", "x": 26.0, "z": -16.0, "yaw": 0.4, "h": 12.0})
					for i in 7:
						var a := TAU * float(i) / 7.0 + 0.3
						out.append({"file": "stone_wall", "x": cos(a) * 40.0, "z": sin(a) * 40.0, "yaw": -a + PI * 0.5, "w": 12.0})
				"reef":     # harbour: pier and port buildings
					out.append({"file": "port", "x": 0.0, "z": -32.0, "yaw": 0.0, "w": 16.0})
					out.append({"file": "docks", "x": 22.0, "z": -26.0, "yaw": 0.3, "w": 14.0})
				_:
					out.append({"file": "windmill", "x": 28.0, "z": -10.0, "yaw": rng.randf() * TAU, "h": 12.0})
					out.append({"file": "small_farm", "x": -26.0, "z": -8.0, "yaw": 0.2, "w": 14.0})
		"ruin":
			out.append({"file": "temple", "x": 0.0, "z": 0.0, "yaw": rng.randf() * TAU, "h": 11.0})
			for i in 9:     # a broken ring of wall: every third piece is missing
				if i % 3 == 2: continue
				var a := TAU * float(i) / 9.0
				out.append({"file": "stone_wall", "x": cos(a) * 14.0, "z": sin(a) * 14.0, "yaw": -a + PI * 0.5, "w": 6.0})
			out.append({"file": "stone_tower", "x": 15.0, "z": 9.0, "yaw": 0.6, "h": 8.0})
			for i in 6:
				out.append({"file": "rocks", "x": rng.randf_range(-18.0, 18.0), "z": rng.randf_range(-18.0, 18.0), "yaw": rng.randf() * TAU, "w": rng.randf_range(2.0, 4.5)})
		"mine":
			out.append({"file": "mine", "x": 0.0, "z": 0.0, "yaw": rng.randf() * TAU, "h": 7.5})
			out.append({"file": "shack", "x": 11.0, "z": 6.0, "yaw": 2.2, "w": 6.0})
			out.append({"file": "logs", "x": -8.0, "z": 8.0, "yaw": 0.5, "w": 5.0})
			for i in 6:
				var f := "gold_rocks" if i % 2 == 0 else "rocks"
				out.append({"file": f, "x": rng.randf_range(-14.0, 14.0), "z": rng.randf_range(-14.0, 14.0), "yaw": rng.randf() * TAU, "w": rng.randf_range(2.0, 4.0)})
		"boss_arena":
			for i in 14:    # open ring of wall with a gap to the south
				if i == 10 or i == 11: continue
				var a := TAU * float(i) / 14.0
				out.append({"file": "stone_wall", "x": cos(a) * 24.0, "z": sin(a) * 24.0, "yaw": -a + PI * 0.5, "w": 11.0})
			for i in 4:
				var a := TAU * (float(i) + 0.5) / 4.0
				out.append({"file": "watch_tower", "x": cos(a) * 25.0, "z": sin(a) * 25.0, "yaw": 0.0, "h": 10.0})
			out.append({"file": "wooden_fortress_gate", "x": 0.0, "z": 25.0, "yaw": PI * 0.5, "w": 10.0})
		"resource_site":
			out.append({"file": "mountain_group", "x": 0.0, "z": 0.0, "yaw": rng.randf() * TAU, "h": 22.0})
			for i in 7:
				out.append({"file": "rocks", "x": rng.randf_range(-16.0, 16.0), "z": rng.randf_range(-16.0, 16.0), "yaw": rng.randf() * TAU, "w": rng.randf_range(2.5, 5.0)})
	return out

## Kinds this view builds (the rest are drawn by other systems or are plain terrain such as lakes).
static func supported(kind: String) -> bool:
	return kind in ["settlement", "ruin", "mine", "boss_arena", "resource_site"]

func _ready() -> void:
	add_to_group("landmark_view")

func setup(p_world_seed: int, world: WorldDef = null) -> void:
	world_seed = p_world_seed
	var wd := world if world != null else WorldDef.shared()
	_landmarks.clear()
	for lm in wd.landmarks():
		if supported(str(lm.get("kind", ""))): _landmarks.append(lm)

func _process(dt: float) -> void:
	_t += dt
	if _t < CHECK_S: return
	_t = 0.0
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam != null: refresh(cam.global_position)

## Builds the landmarks within LOAD_M of `pos` and frees those beyond UNLOAD_M.
func refresh(pos: Vector3) -> void:
	for lm in _landmarks:
		var id := str(lm["id"])
		var p := lm["pos"] as Array
		var d := Vector2(float(p[0]) - pos.x, float(p[1]) - pos.z).length()
		if _live.has(id):
			if d > UNLOAD_M:
				(_live[id] as Node3D).queue_free()
				_live.erase(id)
				_solid.erase(id)
		elif d < LOAD_M:
			_live[id] = _build(lm)

func live_ids() -> Array: return _live.keys()

func _build(lm: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = str(lm["id"])
	add_child(root)
	var p := lm["pos"] as Array
	root.position = Vector3(float(p[0]), 0.0, float(p[1]))
	var tint: Color = THEME_TINT.get(theme_of(lm), Color.WHITE)
	var solids: Array = []
	for piece in plan(lm):
		var info := _model(str(piece["file"]))
		if info.is_empty(): continue
		var size: Vector3 = info["size"]
		var sc := 1.0
		if piece.has("w"): sc = float(piece["w"]) / maxf(maxf(size.x, size.z), 0.01)
		else: sc = float(piece["h"]) / maxf(size.y, 0.01)
		var node := (info["scene"] as PackedScene).instantiate() as Node3D
		var wx := float(p[0]) + float(piece["x"])
		var wz := float(p[1]) + float(piece["z"])
		node.scale = Vector3.ONE * sc
		node.rotation.y = float(piece["yaw"])
		node.position = Vector3(float(piece["x"]), TerrainSampler.height_at(world_seed, wx, wz) - float(info["min_y"]) * sc - 0.05, float(piece["z"]))
		root.add_child(node)
		if tint != Color.WHITE: _tint(node, tint)
		solids.append_array(footprint(piece, size * sc, float(p[0]), float(p[1])))
	_solid[str(lm["id"])] = solids
	return root

## Walk-blocking circles (x, z, radius) of one piece. Walls become a chain of small circles; scatter props
## (logs, small rocks, farmland) stay walkable.
static func footprint(piece: Dictionary, scaled_size: Vector3, ox: float, oz: float) -> Array:
	var file := str(piece["file"])
	var cx := ox + float(piece["x"])
	var cz := oz + float(piece["z"])
	if file in ["logs", "crops", "small_farm", "trees_cut", "docks"]: return []
	if file == "rocks" and maxf(scaled_size.x, scaled_size.z) < 3.0: return []
	if file == "stone_wall" or file == "wooden_fortress_gate":
		var out := []
		var len := maxf(scaled_size.x, scaled_size.z)
		var yaw := float(piece["yaw"])
		var dir := Vector2(cos(yaw), -sin(yaw))     # local +X of the model rotated by `yaw` around Y
		var n := maxi(2, int(len / 1.6))
		for i in n:
			var t := (float(i) + 0.5) / float(n) - 0.5
			out.append(Vector3(cx + dir.x * t * len, cz + dir.y * t * len, 0.95))
		return out
	return [Vector3(cx, cz, 0.42 * maxf(scaled_size.x, scaled_size.z))]

func _tint(node: Node, c: Color) -> void:
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null: continue
		for sf in m.mesh.get_surface_count():
			var mat := m.get_active_material(sf)
			if mat is BaseMaterial3D:
				var bm := (mat as BaseMaterial3D).duplicate() as BaseMaterial3D
				bm.albedo_color = bm.albedo_color * c
				m.set_surface_override_material(sf, bm)

## True when a walker of `radius` at (x, z) would stand inside a building / wall of a live landmark.
func is_blocked(x: float, z: float, radius: float = 0.4) -> bool:
	for id in _solid:
		for c in _solid[id]:
			var v := c as Vector3
			var dx := x - v.x
			var dz := z - v.y
			var r := v.z + radius
			if dx * dx + dz * dz < r * r: return true
	return false

func _model(file: String) -> Dictionary:
	if _cache.has(file): return _cache[file]
	var scene := load(DIR + file + ".glb") as PackedScene
	var info := {}
	if scene != null:
		var n := scene.instantiate() as Node3D
		var box := AABB()
		var first := true
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var t := Transform3D.IDENTITY
			var q: Node = mi
			while q != null and q != n:
				t = (q as Node3D).transform * t
				q = q.get_parent()
			var a := t * (mi as MeshInstance3D).get_aabb()
			box = a if first else box.merge(a)
			first = false
		n.free()
		info = {"scene": scene, "size": box.size, "min_y": box.position.y}
	_cache[file] = info
	return info
