# STATUS: DONE
# PHASE: 3
# DEPENDS: sim/seabed.gd, sim/modules/dive_system.gd, client/sky_view.gd, client/camera_rig.gd
# SPEC: Everything the local player sees while swimming / diving: a blue tint + depth fog when the CAMERA is under the surface, a seabed
#   mesh (Seabed.height_at, coloured by depth) around a diver, the terrain sheet hidden while the diver is submerged (its flat -1.4 m floor
#   would otherwise hide him from a camera above it), and rising bubbles from a submerged diver. Presentation only: the host decides
#   position and breath (DiveSystem).
class_name UnderwaterView
extends Node3D

const GRID := 44                    # cells per side
const CELL := 5.0                   # m  -> 220 m across
const REBUILD_DIST := 18.0
const DEEP_DEPTH := 18.0            # m at which tint / fog are strongest

var client: GameClient
var camera_rig: CameraRig
var sky: SkyView
var streamer: Node3D
var overlay: ColorRect
var seabed_node: MeshInstance3D
var bubbles: CPUParticles3D
var camera_underwater := false
var _seabed_centre := Vector2(INF, INF)
var _base_fog := -1.0
var _world_view: WorldView = null

func bind(p_client: GameClient, p_camera_rig: CameraRig, p_sky: SkyView, p_streamer: Node3D, p_world_view: WorldView = null) -> void:
	client = p_client
	camera_rig = p_camera_rig
	sky = p_sky
	streamer = p_streamer
	_world_view = p_world_view
	var layer := CanvasLayer.new()
	layer.layer = -1                      # over the 3D view, under the HUD
	add_child(layer)
	overlay = ColorRect.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color(0, 0, 0, 0)
	overlay.visible = false
	layer.add_child(overlay)
	seabed_node = MeshInstance3D.new()
	seabed_node.name = "Seabed"
	seabed_node.visible = false
	seabed_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(seabed_node)
	bubbles = _make_bubbles()
	add_child(bubbles)

# ---- pure helpers (tested) ----
static func depth_fraction(depth: float) -> float:
	return clampf(depth / DEEP_DEPTH, 0.0, 1.0)

static func tint_for_depth(depth: float) -> Color:
	if depth <= 0.0: return Color(0.05, 0.4, 0.55, 0.0)
	var f := depth_fraction(depth)
	return Color(0.05, 0.40, 0.55, 0.0).lerp(Color(0.02, 0.12, 0.26, 0.0), f) + Color(0, 0, 0, 0.18 + 0.30 * f)

static func fog_density_for(depth: float) -> float:
	return 0.012 + 0.03 * depth_fraction(depth) if depth > 0.0 else 0.0

static func seabed_color(h: float, wave: float = 0.0) -> Color:
	if h > 0.2: return Color(0.45, 0.62, 0.32)                            # land seen from below the sheet
	if h > -0.8: return Color(0.86, 0.78, 0.55)                           # sand
	var f := clampf((-h - 0.8) / 15.0, 0.0, 1.0)
	return Color(0.78, 0.7, 0.5).lerp(Color(0.12, 0.2, 0.3), f) * (0.92 + 0.08 * wave)

## A GRID x GRID mesh of the seabed centred on (cx, cz) (snapped to the cell size so it does not swim while it follows).
static func build_seabed_mesh(world_seed: int, cx: float, cz: float) -> ArrayMesh:
	var ox := roundf(cx / CELL) * CELL - GRID * CELL * 0.5
	var oz := roundf(cz / CELL) * CELL - GRID * CELL * 0.5
	var n := GRID + 1
	var hs := PackedFloat32Array()
	hs.resize(n * n)
	for j in n:
		for i in n:
			hs[j * n + i] = Seabed.height_at(world_seed, ox + i * CELL, oz + j * CELL)
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var norms := PackedVector3Array()
	for j in n:
		for i in n:
			var h := hs[j * n + i]
			verts.append(Vector3(ox + i * CELL, h, oz + j * CELL))
			cols.append(seabed_color(h, sin(float(i) * 1.7) * sin(float(j) * 1.3)))
			var hl := hs[j * n + maxi(i - 1, 0)]
			var hr := hs[j * n + mini(i + 1, GRID)]
			var hd := hs[maxi(j - 1, 0) * n + i]
			var hu := hs[mini(j + 1, GRID) * n + i]
			norms.append(Vector3(hl - hr, 2.0 * CELL, hd - hu).normalized())
	var idx := PackedInt32Array()
	for j in GRID:
		for i in GRID:
			var a := j * n + i
			idx.append_array([a, a + 1, a + n, a + 1, a + n + 1, a + n])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, mat)
	return mesh

func _make_bubbles() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.amount = 18
	p.lifetime = 2.4
	p.direction = Vector3.UP
	p.spread = 14.0
	p.initial_velocity_min = 0.9
	p.initial_velocity_max = 1.6
	p.gravity = Vector3.ZERO
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.0
	var m := SphereMesh.new()
	m.radius = 0.06
	m.height = 0.12
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.85, 0.95, 1.0, 0.55)
	m.material = mat
	p.mesh = m
	return p

func _process(_delta: float) -> void:
	if client == null or camera_rig == null or camera_rig.camera == null: return
	var me: Dictionary = client.mirror.players.get(client.player_id, {})
	var diving := bool(me.get("diving", false))
	var pos: Vector3 = me.get("pos", Vector3.ZERO)
	var submerged := diving and pos.y < DiveSystem.SUBMERGE_Y
	# camera under the surface: tint + fog
	var cam_depth := Rules.WATER_LEVEL - camera_rig.camera.global_position.y
	camera_underwater = cam_depth > 0.05 and (diving or TerrainSampler.is_water(client.mirror.world_seed, camera_rig.camera.global_position.x, camera_rig.camera.global_position.z))
	if overlay != null:
		overlay.visible = camera_underwater
		if camera_underwater: overlay.color = tint_for_depth(cam_depth)
	_apply_fog(cam_depth if camera_underwater else 0.0)
	# the terrain sheet hides a submerged diver from a camera above it: swap it for the seabed mesh
	if is_instance_valid(streamer): streamer.visible = not submerged
	if seabed_node != null:
		seabed_node.visible = submerged
		if submerged and Vector2(pos.x, pos.z).distance_to(_seabed_centre) > REBUILD_DIST:
			_seabed_centre = Vector2(pos.x, pos.z)
			seabed_node.mesh = build_seabed_mesh(client.mirror.world_seed, pos.x, pos.z)
	if bubbles != null:
		bubbles.emitting = submerged
		bubbles.global_position = pos + Vector3(0, 0.9, 0)

func _apply_fog(depth: float) -> void:
	if sky == null or sky.env == null: return
	if depth > 0.0:
		if _base_fog < 0.0: _base_fog = sky.env.fog_density
		sky.env.fog_density = fog_density_for(depth)
		sky.env.fog_light_color = Color(0.05, 0.32, 0.45).lerp(Color(0.02, 0.11, 0.24), depth_fraction(depth))
	elif _base_fog >= 0.0:
		sky.env.fog_density = _base_fog
		_base_fog = -1.0

func _exit_tree() -> void:
	if is_instance_valid(streamer): streamer.visible = true
