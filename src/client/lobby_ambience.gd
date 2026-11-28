# STATUS: DONE
# PHASE: 9
# DEPENDS: ui/lobby_heroes.gd, client/flora_kit.gd, assets/models/lobby/*.glb
# SPEC: Living 3D stage for the lobby, rendered in a transparent SubViewport over the 2D artwork: a glowing rune
#   platform for the hero, pulsing crystals, a fox and a deer idling next to it, flowers, drifting fireflies and petals,
#   sun shafts, and far floating islands carrying a castle, a cottage, a tree and a sky-ship. Owns its camera, lights
#   and environment; `show_hero(node)` puts a character on the platform and `turn(dx)` spins it (drag in the menu).
class_name LobbyAmbience
extends Node3D

const MODEL_DIR := "res://assets/models/lobby/"

var camera: Camera3D
var quality := "medium"   # low | medium | high
var _slot: Node3D
var _hero: Node3D
var _ring_mat: StandardMaterial3D
var _rune_mats: Array[StandardMaterial3D] = []
var _crystal_mats: Array[StandardMaterial3D] = []
var _floaters: Array[Node3D] = []
var _floater_base: Array[Vector3] = []
var _rays: Array[MeshInstance3D] = []
var _sky_ship: Node3D
var _time := 0.0
var _yaw := 0.0
var _yaw_target := 0.0
var _idle_turn := 1.0
var _cam_base := Vector3(0.0, 1.3, 5.6)
var _cam_look := Vector3(0.0, 0.8, 0.0)

func _ready() -> void:
	_build_environment()
	_build_camera()
	_build_stage()
	_build_flowers()
	_build_crystals()
	_build_animals()
	_build_sky_islands()
	_build_rays()
	_build_fireflies()

# ------------------------------------------------------------------ public

func show_hero(node: Node3D) -> void:
	if _hero != null and is_instance_valid(_hero):
		_hero.queue_free()
	_hero = node
	if node != null and _slot != null:
		_slot.add_child(node)

var zoom_factor := 1.0     # 0.55 (close up) .. 1.35 (far), pinch / mouse wheel in the lobby

func zoom(delta: float) -> void:
	zoom_factor = clampf(zoom_factor + delta, 0.55, 1.35)

func turn(radians: float) -> void:
	_yaw_target += radians
	_idle_turn = 0.0

# ------------------------------------------------------------------ frame

func _process(delta: float) -> void:
	_time += delta
	_idle_turn = minf(1.0, _idle_turn + delta * 0.35)
	_yaw = lerp_angle(_yaw, _yaw_target, clampf(delta * 8.0, 0.0, 1.0))
	if _slot != null:
		_slot.rotation.y = _yaw + sin(_time * 0.5) * 0.2 * _idle_turn
	if camera != null:
		camera.position = _cam_look + (_cam_base - _cam_look) * zoom_factor + Vector3(sin(_time * 0.23) * 0.14, sin(_time * 0.31) * 0.05, sin(_time * 0.17) * 0.1)
		camera.look_at(_cam_look, Vector3.UP)
	if _ring_mat != null:
		_ring_mat.emission_energy_multiplier = 1.0 + 0.4 * sin(_time * 1.8)
	for i in _rune_mats.size():
		_rune_mats[i].emission_energy_multiplier = 0.4 + 0.9 * maxf(0.0, sin(_time * 1.3 - float(i) * 0.8))
	for i in _crystal_mats.size():
		_crystal_mats[i].emission_energy_multiplier = 0.8 + 0.5 * sin(_time * 1.4 + float(i) * 1.3)
	for i in _floaters.size():
		var f := _floaters[i]
		var base := _floater_base[i]
		f.position = base + Vector3(sin(_time * 0.05 + float(i) * 2.0) * 1.2, sin(_time * 0.4 + float(i)) * 0.14, 0.0)
		f.rotation.y = sin(_time * 0.07 + float(i)) * 0.25
	if _sky_ship != null:
		var t := fmod(_time * 0.02, 1.0)
		_sky_ship.position = Vector3(lerpf(-12.0, 12.0, t), 3.8 + sin(_time * 0.6) * 0.12, -12.0)
		_sky_ship.rotation = Vector3(sin(_time * 0.7) * 0.03, deg_to_rad(90.0), sin(_time * 0.5) * 0.05)
	for i in _rays.size():
		var m := _rays[i].material_override as StandardMaterial3D
		if m != null:
			m.albedo_color.a = 0.08 + 0.05 * sin(_time * 0.5 + float(i) * 1.9)

# ------------------------------------------------------------------ build

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.66, 0.95)
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = quality != "low"
	env.glow_intensity = 0.35
	env.glow_hdr_threshold = 1.1
	env.glow_bloom = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-26.0, 52.0, 0.0)     # low warm sun from the right, like the artwork
	sun.light_color = Color(1.0, 0.84, 0.58)
	sun.light_energy = 1.05
	sun.shadow_enabled = quality != "low"
	sun.directional_shadow_max_distance = 14.0
	add_child(sun)
	var cool := OmniLight3D.new()
	cool.position = Vector3(-2.6, 1.4, 1.2)
	cool.light_color = Color(0.4, 0.85, 1.0)     # crystal glow
	cool.light_energy = 0.9
	cool.omni_range = 7.0
	add_child(cool)
	var rim := OmniLight3D.new()
	rim.position = Vector3(1.8, 2.6, -2.2)
	rim.light_color = Color(1.0, 0.78, 0.5)
	rim.light_energy = 0.8
	rim.omni_range = 7.0
	add_child(rim)

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.fov = 34.0
	camera.current = true
	add_child(camera)
	camera.position = _cam_base
	camera.look_at(_cam_look, Vector3.UP)

func _mat(color: Color, rough: float = 0.8, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	return m

func _glow_mat(color: Color, energy: float) -> StandardMaterial3D:
	var m := _mat(color, 0.4)
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m

func _build_stage() -> void:
	var stone := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.4
	cyl.bottom_radius = 1.55
	cyl.height = 0.26
	cyl.radial_segments = 48
	stone.mesh = cyl
	stone.material_override = _mat(Color("#566577"), 0.75, 0.0)
	stone.position.y = -0.13
	add_child(stone)
	var grass := MeshInstance3D.new()
	var gm := CylinderMesh.new()
	gm.top_radius = 2.35
	gm.bottom_radius = 2.0
	gm.height = 0.18
	gm.radial_segments = 40
	grass.mesh = gm
	grass.material_override = _mat(Color("#3f8a3c"), 0.95)
	grass.position.y = -0.3
	add_child(grass)
	var under := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 2.0
	cone.bottom_radius = 0.2
	cone.height = 1.7
	cone.radial_segments = 20
	under.mesh = cone
	under.material_override = _mat(Color("#4b5a6e"), 1.0)
	under.position.y = -1.25
	add_child(under)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 1.08
	torus.outer_radius = 1.2
	torus.rings = 48
	torus.ring_segments = 8
	ring.mesh = torus
	_ring_mat = _glow_mat(Color("#6fe0ff"), 1.2)
	ring.material_override = _ring_mat
	ring.scale = Vector3(1.0, 0.25, 1.0)
	ring.position.y = 0.012
	add_child(ring)
	for i in 10:
		var ang := TAU * float(i) / 10.0
		var rune := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.1, 0.02, 0.2)
		rune.mesh = bm
		var rm := _glow_mat(Color("#f4c76c"), 1.0)
		rune.material_override = rm
		rune.position = Vector3(sin(ang) * 1.3, 0.01, cos(ang) * 1.3)
		rune.rotation.y = ang
		add_child(rune)
		_rune_mats.append(rm)
	_slot = Node3D.new()
	_slot.name = "HeroSlot"
	add_child(_slot)

func _build_flowers() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 90210
	# the three dragon-class rare plants are the showpieces next to the hero
	var showcase := [
		["frost_bloom", Vector3(-2.1, -0.22, 0.55), 1.05, 20.0],
		["ember_bloom", Vector3(2.05, -0.22, 0.75), 0.85, -30.0],
	]
	for s_ in showcase:
		var rare := FloraKit.build(str(s_[0]), float(s_[2]))
		if rare != null:
			rare.position = s_[1]
			rare.rotation_degrees.y = float(s_[3])
			add_child(rare)
	_build_lotus_pond()
	# ring of collectable flowers and mushrooms, with decor ground cover between them
	var flowers := ["red_lily", "blue_lily", "rose", "daisy", "buttercup", "lupine", "amber_sunflower", "amethyst_bud"]
	var shrooms := ["pink_mushrooms", "spotted_mushroom", "brown_mushrooms", "glow_mushrooms"]
	var cover := ["tiny_flowers", "grass_tufts", "fern", "bed_leaf"]
	var flower_count := 8 if quality == "low" else (13 if quality == "medium" else 20)
	for i in flower_count:
		var ang := _side_angle(rng, i, flower_count)
		var rad := rng.randf_range(1.75, 2.25)
		var pick: String = flowers[rng.randi() % flowers.size()] if i % 4 != 3 else shrooms[rng.randi() % shrooms.size()]
		var node := FloraKit.build(pick, rng.randf_range(0.8, 1.15) * float(FloraKit.entry(pick).get("height", 0.5)))
		if node == null:
			continue
		node.position = Vector3(sin(ang) * rad, -0.2, cos(ang) * rad)
		node.rotation_degrees.y = rng.randf() * 360.0
		add_child(node)
	var cover_count := 6 if quality == "low" else 12
	for i in cover_count:
		var ang := _side_angle(rng, i, cover_count)
		var pick: String = cover[i % cover.size()]
		var node := FloraKit.build(pick, 0.0)
		if node == null:
			continue
		var rad := rng.randf_range(1.6, 2.2)
		node.position = Vector3(sin(ang) * rad, -0.2, cos(ang) * rad)
		node.rotation_degrees.y = rng.randf() * 360.0
		node.scale = Vector3.ONE * rng.randf_range(0.9, 1.4)
		add_child(node)

## Spreads plants around the platform but keeps the front arc (towards the camera) free so the hero's feet stay visible.
func _side_angle(rng: RandomNumberGenerator, i: int, count: int) -> float:
	for _try in 12:
		var ang := TAU * (float(i) + rng.randf() * 0.7) / float(count)
		if cos(ang) < 0.5:     # cos(ang) > 0.5 is the +z front sector
			return ang
		i += 1
	return PI

func _build_lotus_pond() -> void:
	# The lotus (and its lily pads, ~1.1 m wide) is a WATER plant: it needs a pond wider than the pads, standing clear of the
	# lawn, otherwise the pads read as lying on grass.
	var centre := Vector3(-1.5, -0.2, 1.6)
	var radius := 1.0
	var pond := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = 0.06
	disc.radial_segments = 36
	pond.mesh = disc
	var water := _mat(Color(0.16, 0.5, 0.78, 0.92), 0.1, 0.1)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pond.material_override = water
	pond.position = centre + Vector3(0, 0.03, 0)
	pond.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pond)
	var rim := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = radius - 0.02
	ring.outer_radius = radius + 0.12
	ring.rings = 36
	ring.ring_segments = 8
	rim.mesh = ring
	rim.material_override = _mat(Color(0.45, 0.43, 0.4), 0.9, 0.0)
	rim.position = centre + Vector3(0, 0.05, 0)
	rim.scale = Vector3(1, 0.5, 1)
	add_child(rim)
	var lotus := FloraKit.build("moon_lotus", 0.55)
	if lotus != null:
		lotus.position = centre + Vector3(0, 0.07, 0)
		lotus.rotation_degrees.y = 35.0
		add_child(lotus)

func _place_model(file: String, height: float, pos: Vector3, yaw_deg: float) -> Node3D:
	var node := LobbyHeroes.build_model(MODEL_DIR + file, height)
	if node == null:
		return null
	node.position = pos
	node.rotation_degrees.y = yaw_deg
	add_child(node)
	return node

func _build_crystals() -> void:
	var spots := [
		["crystal_big.glb", 1.0, Vector3(-2.6, -0.2, 0.2), 20.0],
		["crystal.glb", 0.6, Vector3(-3.1, -0.2, -0.3), -35.0],
		["crystal.glb", 0.45, Vector3(-2.2, -0.2, 0.9), 60.0],
		["crystal_big.glb", 0.85, Vector3(2.7, -0.2, -0.6), -20.0],
	]
	for s in spots:
		var node := _place_model(str(s[0]), float(s[1]), s[2], float(s[3]))
		if node == null:
			continue
		var glow := _glow_mat(Color("#3fb8e8"), 0.9)
		glow.albedo_color = Color(0.3, 0.7, 0.95, 0.88)
		glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_crystal_mats.append(glow)
		for mi in node.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_override = glow
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _build_animals() -> void:
	_place_model("fox.glb", 0.62, Vector3(1.55, -0.2, 0.55), -40.0)
	_place_model("deer.glb", 1.25, Vector3(-1.95, -0.2, -0.95), 55.0)

func _build_sky_islands() -> void:
	var specs := [
		{"model": "castle.glb", "h": 0.8, "pos": Vector3(6.4, 4.2, -16.0), "r": 0.9},
		{"model": "cottage.glb", "h": 0.5, "pos": Vector3(-7.5, 3.3, -15.0), "r": 0.7},
		{"model": "tree.glb", "h": 0.8, "pos": Vector3(-5.0, 5.0, -18.0), "r": 0.7},
	]
	if quality == "low":
		specs.resize(2)
	for i in specs.size():
		var spec: Dictionary = specs[i]
		var holder := Node3D.new()
		var r: float = spec["r"]
		var cap := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = r
		cm.bottom_radius = r * 0.92
		cm.height = 0.2
		cm.radial_segments = 20
		cap.mesh = cm
		cap.material_override = _mat(Color("#69b85a"), 0.95)
		cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(cap)
		var rock := MeshInstance3D.new()
		var rm := CylinderMesh.new()
		rm.top_radius = r * 0.92
		rm.bottom_radius = 0.1
		rm.height = r * 1.7
		rm.radial_segments = 14
		rock.mesh = rm
		rock.material_override = _mat(Color("#6a7688"), 1.0)
		rock.position.y = -0.1 - r * 0.85
		rock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(rock)
		var prop := LobbyHeroes.build_model(MODEL_DIR + str(spec["model"]), float(spec["h"]))
		if prop != null:
			prop.position.y = 0.1
			holder.add_child(prop)
		holder.position = spec["pos"]
		add_child(holder)
		_floaters.append(holder)
		_floater_base.append(holder.position)
	var ship := LobbyHeroes.build_model(MODEL_DIR + "ship.glb", 1.1)
	if ship != null and quality != "low":
		_sky_ship = ship
		add_child(ship)

func _build_rays() -> void:
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 0.95, 0.75, 1.0))
	grad.set_color(1, Color(1, 0.95, 0.75, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_from = Vector2(0.5, 0.0)
	tex.fill_to = Vector2(0.5, 1.0)
	tex.width = 32
	tex.height = 128
	for i in 3:
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.9 + float(i) * 0.4, 7.0)
		q.mesh = qm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_texture = tex
		m.albedo_color = Color(1, 0.92, 0.7, 0.1)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		q.material_override = m
		q.position = Vector3(3.0 + float(i) * 0.9, 3.4, -3.0 - float(i))
		q.rotation_degrees = Vector3(0, -15, 28 + float(i) * 6.0)
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(q)
		_rays.append(q)

func _soft_dot() -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 32
	t.height = 32
	return t

func _build_fireflies() -> void:
	var amount := 20 if quality == "low" else (44 if quality == "medium" else 70)
	for kind in 2:
		var p := CPUParticles3D.new()
		p.amount = amount if kind == 0 else maxi(8, amount / 3)
		p.lifetime = 7.0
		p.preprocess = 7.0
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(3.6, 1.6, 2.6)
		p.position = Vector3(0, 1.4, 0.2)
		p.direction = Vector3(0.3, 1, 0.2)
		p.spread = 40.0
		p.gravity = Vector3(0, 0.02, 0) if kind == 0 else Vector3(-0.15, -0.12, 0.05)
		p.initial_velocity_min = 0.05
		p.initial_velocity_max = 0.25
		p.scale_amount_min = 0.5
		p.scale_amount_max = 1.2
		var qm := QuadMesh.new()
		qm.size = Vector2(0.12, 0.12) if kind == 0 else Vector2(0.1, 0.06)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if kind == 0 else BaseMaterial3D.BLEND_MODE_MIX
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.vertex_color_use_as_albedo = true
		m.albedo_texture = _soft_dot()
		m.albedo_color = Color(1.0, 0.9, 0.5, 0.9) if kind == 0 else Color(1.0, 0.7, 0.85, 0.85)
		qm.material = m
		p.mesh = qm
		var ramp := Gradient.new()
		ramp.set_color(0, Color(1, 1, 1, 0.0))
		ramp.add_point(0.3, Color(1, 1, 1, 1.0))
		ramp.add_point(0.7, Color(1, 1, 1, 1.0))
		ramp.set_color(ramp.get_point_count() - 1, Color(1, 1, 1, 0.0))
		p.color_ramp = ramp
		add_child(p)
