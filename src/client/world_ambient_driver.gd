# STATUS: PARTIAL
## Quill code: compiles, not yet wired into the game.
# STATUS: QUILL EXPANSION
# SPEC: Low-cost ambient wildlife and floating motes for the open-world presentation layer.
# All entities are local visual pools; no creature AI, collision, loot or simulation authority is added.
class_name WorldAmbientDriver
extends Node3D

const POOL_SIZES := {"firefly": 36, "butterfly": 12, "bird": 10, "pollen": 24, "dust": 20}
const BIOME_PROFILES := {
	"forest": ["bird", "butterfly", "pollen"],
	"meadow": ["butterfly", "pollen", "bird"],
	"swamp": ["firefly", "dust", "pollen"],
	"snow": ["dust", "bird"],
	"volcanic": ["dust"],
	"coast": ["bird", "dust"],
	"desert": ["dust"],
	"village": ["bird", "pollen"],
	"fantasy": ["firefly", "butterfly", "bird", "pollen"],
}

var client: GameClient
var biome := "forest"
var weather := "clear"
var quality := "medium"
var time_of_day := 12.0
var wind_strength := 0.2
var _clock := 0.0
var _target_position := Vector3.ZERO
var _pools: Dictionary = {}
var _ambient_meshes: Dictionary = {}
var _ambient_materials: Dictionary = {}
var _enabled_kinds: Array[String] = []
var _flock_events := 0
var _active_particles := 0

func _ready() -> void:
	_build_pools()
	set_biome(biome)
	set_quality(quality)

func bind(p_client: GameClient) -> void:
	if client != null and client.event_received.is_connected(_on_event):
		client.event_received.disconnect(_on_event)
	client = p_client
	if client != null and not client.event_received.is_connected(_on_event):
		client.event_received.connect(_on_event)

func _build_pools() -> void:
	for kind in POOL_SIZES:
		var pool: Array[Dictionary] = []
		var count := int(POOL_SIZES[kind])
		for i in count:
			var node := MeshInstance3D.new()
			node.name = "Ambient_%s_%02d" % [kind, i]
			node.mesh = _mesh_for(kind)
			node.material_override = _material_for(kind)
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.visible = false
			add_child(node)
			pool.append({
				"node": node,
				"phase": float(i) * 0.73,
				"speed": 0.4 + float(i % 7) * 0.11,
				"radius": 2.0 + float(i % 9) * 1.7,
				"height": 0.7 + float(i % 5) * 0.65,
				"life": 0.0,
				"velocity": Vector3.ZERO,
			})
		_pools[kind] = pool

func _mesh_for(kind: String) -> Mesh:
	if _ambient_meshes.has(kind): return _ambient_meshes[kind] as Mesh
	var mesh: Mesh
	if kind == "bird":
		var box := BoxMesh.new()
		box.size = Vector3(0.14, 0.055, 0.24)
		mesh = box
	elif kind == "butterfly":
		var plane := PlaneMesh.new()
		plane.size = Vector2(0.16, 0.11)
		mesh = plane
	elif kind == "pollen":
		var pollen := SphereMesh.new()
		pollen.radius = 0.018
		pollen.height = 0.036
		pollen.radial_segments = 5
		pollen.rings = 3
		mesh = pollen
	else:
		var sphere := SphereMesh.new()
		sphere.radius = 0.035 if kind == "firefly" else 0.022
		sphere.height = sphere.radius * 2.0
		sphere.radial_segments = 6
		sphere.rings = 3
		mesh = sphere
	_ambient_meshes[kind] = mesh
	return mesh

func _material_for(kind: String) -> StandardMaterial3D:
	if _ambient_materials.has(kind): return _ambient_materials[kind] as StandardMaterial3D
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	match kind:
		"firefly":
			material.albedo_color = Color("#F6E6A0")
			material.emission_enabled = true
			material.emission = Color("#F6D879")
			material.emission_energy_multiplier = 1.6
		"butterfly":
			material.albedo_color = Color("#F0B8E6")
		"bird":
			material.albedo_color = Color("#D6E2E9")
		"pollen":
			material.albedo_color = Color("#E8D58C", 0.7)
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_:
			material.albedo_color = Color("#C6B18C", 0.55)
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ambient_materials[kind] = material
	return material

func set_biome(value: String) -> void:
	biome = value.to_lower()
	_enabled_kinds.clear()
	for kind in BIOME_PROFILES.get(biome, BIOME_PROFILES["fantasy"]):
		_enabled_kinds.append(str(kind))
	_refresh_visibility()

func set_weather(value: String) -> void:
	weather = value.to_lower()
	if weather in ["storm", "blizzard", "heavy_rain"]:
		wind_strength = 1.5
	elif weather in ["wind", "rain"]:
		wind_strength = 0.85
	elif weather == "clear":
		wind_strength = 0.2
	_refresh_visibility()

func set_time_of_day(hour: float) -> void:
	time_of_day = fposmod(hour, 24.0)
	_refresh_visibility()

func set_wind_strength(value: float) -> void:
	wind_strength = clampf(value, 0.0, 2.0)

func set_quality(value: String) -> void:
	quality = value if value in ["low", "medium", "high"] else "medium"
	_refresh_visibility()

func _kind_enabled(kind: String, index: int) -> bool:
	var night := time_of_day < 6.0 or time_of_day >= 19.0
	var limit := 4 if quality == "low" else (10 if quality == "medium" else 20)
	var enabled := kind in _enabled_kinds and index < limit
	if kind == "firefly": enabled = enabled and night and weather not in ["storm", "blizzard"]
	if kind == "bird": enabled = enabled and not night and weather not in ["storm", "blizzard"]
	return enabled

func _refresh_visibility() -> void:
	for kind in _pools:
		var pool: Array = _pools[kind]
		for i in pool.size():
			var node := pool[i]["node"] as MeshInstance3D
			node.visible = _kind_enabled(str(kind), i)

func trigger_birds_flush(world_position: Vector3, strength: float = 1.0) -> void:
	if not _pools.has("bird"): return
	_flock_events += 1
	var pool: Array = _pools["bird"]
	var count := mini(pool.size(), 4 if quality == "low" else 8)
	for i in count:
		var entry: Dictionary = pool[i]
		var node := entry["node"] as MeshInstance3D
		var angle := float(i) * TAU / float(count) + float(_flock_events) * 0.37
		node.global_position = world_position + Vector3(cos(angle) * 0.6, 1.1 + float(i % 3) * 0.12, sin(angle) * 0.6)
		node.visible = true
		entry["velocity"] = Vector3(cos(angle), 0.5 + float(i % 2) * 0.25, sin(angle)) * (2.0 * clampf(strength, 0.3, 2.0))
		entry["life"] = 2.8
		pool[i] = entry
	_pools["bird"] = pool

func trigger_butterfly_swarm(world_position: Vector3, count: int = 6) -> void:
	if not _pools.has("butterfly"): return
	var pool: Array = _pools["butterfly"]
	for i in mini(count, pool.size()):
		var entry: Dictionary = pool[i]
		var node := entry["node"] as MeshInstance3D
		var angle := float(i) * TAU / float(maxi(1, count))
		node.global_position = world_position + Vector3(cos(angle) * 0.4, 0.6 + float(i % 2) * 0.2, sin(angle) * 0.4)
		node.visible = true
		entry["life"] = 3.5
		entry["velocity"] = Vector3(cos(angle), 0.12, sin(angle)) * 0.5
		pool[i] = entry
	_pools["butterfly"] = pool

func _process(delta: float) -> void:
	_clock += delta
	if client != null:
		var player: Dictionary = client.mirror.players.get(client.player_id, {})
		if not player.is_empty():
			_target_position = player.get("pos", _target_position)
			global_position = _target_position
	_active_particles = 0
	for kind in _pools:
		var pool: Array = _pools[kind]
		for i in pool.size():
			var entry: Dictionary = pool[i]
			var node := entry["node"] as MeshInstance3D
			if not node.visible: continue
			var life := float(entry["life"])
			var velocity: Vector3 = entry["velocity"]
			if life > 0.0:
				life = maxf(0.0, life - delta)
				velocity.y += delta * 0.15
				node.global_position += velocity * delta
				entry["life"] = life
				entry["velocity"] = velocity
				if life <= 0.0:
					node.visible = _kind_enabled(str(kind), i)
					pool[i] = entry
					continue
			else:
				var phase := _clock * float(entry["speed"]) + float(entry["phase"])
				var radius := float(entry["radius"])
				var height := float(entry["height"])
				var wind := Vector3(wind_strength * 0.1, 0, wind_strength * 0.06)
				node.global_position = _target_position + Vector3(cos(phase) * radius, height + sin(phase * 1.7) * 0.22, sin(phase) * radius) + wind
				if kind == "bird":
					node.rotation.y = -phase
				elif kind == "butterfly":
					node.rotation.y = phase * 0.8
					node.rotation.z = sin(phase * 7.0) * 0.18
				elif kind == "firefly":
					var pulse := 0.8 + absf(sin(phase * 2.2)) * 0.2
					node.scale = Vector3.ONE * pulse
			_active_particles += 1
			pool[i] = entry
		_pools[kind] = pool

func _on_event(ev: Dictionary) -> void:
	var event_type := str(ev.get("type", ""))
	if event_type == Ids.EVT_WEATHER:
		set_weather(str(ev.get("weather", "clear")))
	elif event_type == Ids.EVT_PLAYER_TELEPORT and str(ev.get("player", "")) == (client.player_id if client != null else ""):
		trigger_birds_flush(_as_vector3(ev.get("pos", _target_position), _target_position), 0.7)
	elif event_type == Ids.EVT_NODE_DAMAGED:
		var node_data: Dictionary = client.mirror.nodes.get(str(ev.get("node", "")), {}) if client != null else {}
		if str(node_data.get("type", "")).contains("tree"):
			trigger_birds_flush(_as_vector3(node_data.get("pos", node_data.get("position", _target_position)), _target_position), 1.0)

func _as_vector3(value: Variant, fallback: Vector3) -> Vector3:
	if value is Vector3: return value
	if value is Dictionary:
		return Vector3(float(value.get("x", fallback.x)), float(value.get("y", fallback.y)), float(value.get("z", fallback.z)))
	if value is Array and value.size() >= 3:
		return Vector3(float(value[0]), float(value[1]), float(value[2]))
	return fallback

func diagnostics() -> Dictionary:
	return {"biome": biome, "weather": weather, "quality": quality, "time": time_of_day, "active": _active_particles, "flocks": _flock_events, "enabled_kinds": _enabled_kinds.duplicate()}

func _exit_tree() -> void:
	if client != null and client.event_received.is_connected(_on_event):
		client.event_received.disconnect(_on_event)
