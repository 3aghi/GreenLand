# STATUS: PARTIAL
## Quill code: compiles, not yet wired into the game.
# STATUS: QUILL EXPANSION
# SPEC: Reusable pooled footstep and landing particles for player and creature views.
# Surface selection is presentation-only and is supplied by the world/terrain layer.
class_name FootstepVFXDriver
extends Node3D

const SURFACES := ["grass", "sand", "snow", "water", "stone", "wood", "mud", "metal", "leaves"]
const COLORS := {
	"grass": Color("#B7D98A"),
	"sand": Color("#D9BD8C"),
	"snow": Color("#EAF7FF"),
	"water": Color("#8BE5F7"),
	"stone": Color("#D4D9DF"),
	"wood": Color("#C79A67"),
	"mud": Color("#9A7559"),
	"metal": Color("#D5DDE5"),
	"leaves": Color("#B3CE78"),
}

var surface_type := "grass"
var quality := "medium"
var _emitters: Dictionary = {}
var _clock := 0.0
var _last_side := "left"
var _enabled := true
var _trigger_count := 0

func _ready() -> void:
	_build_emitters()
	set_quality(quality)

func _build_emitters() -> void:
	for surface in SURFACES:
		var emitter := CPUParticles3D.new()
		emitter.name = "Footstep_" + surface
		emitter.one_shot = true
		emitter.emitting = false
		emitter.lifetime = 0.42
		emitter.explosiveness = 0.88
		emitter.direction = Vector3.UP
		emitter.spread = 42.0
		emitter.initial_velocity_min = 0.45
		emitter.initial_velocity_max = 1.55
		emitter.gravity = Vector3(0, -3.2, 0)
		emitter.scale_amount_min = 0.035
		emitter.scale_amount_max = 0.085
		emitter.color = COLORS[surface]
		emitter.draw_pass_1 = _particle_mesh(surface)
		emitter.position = Vector3(0, 0.04, 0)
		add_child(emitter)
		_emitters[surface] = emitter

func _particle_mesh(surface: String) -> Mesh:
	if surface in ["wood", "metal", "leaves"]:
		var box := BoxMesh.new()
		box.size = Vector3(0.08, 0.05, 0.04) if surface != "leaves" else Vector3(0.11, 0.025, 0.06)
		box.material = _particle_material(COLORS[surface], 0.1 if surface == "metal" else 0.0)
		return box
	var sphere := SphereMesh.new()
	sphere.radius = 0.07 if surface == "water" else 0.055
	sphere.height = sphere.radius * 2.0
	sphere.radial_segments = 6
	sphere.rings = 3
	sphere.material = _particle_material(COLORS[surface], 0.45 if surface == "water" else 0.0)
	return sphere

func _particle_material(color: Color, glow: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.75
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if glow > 0.0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = glow
	return material

func set_surface_type(value: String) -> void:
	var normalized := value.to_lower()
	if normalized == "shallow_water" or normalized == "river": normalized = "water"
	if normalized == "dirt" or normalized == "earth": normalized = "mud"
	if normalized == "metal_floor": normalized = "metal"
	surface_type = normalized if normalized in SURFACES else "grass"

func set_quality(value: String) -> void:
	quality = value if value in ["low", "medium", "high"] else "medium"
	var amounts := {"low": 5, "medium": 10, "high": 18}
	for emitter in _emitters.values():
		(emitter as CPUParticles3D).amount = int(amounts[quality])

func set_enabled(value: bool) -> void:
	_enabled = value
	if not value:
		for emitter in _emitters.values():
			(emitter as CPUParticles3D).emitting = false

func trigger_step(side: String = "left", intensity: float = 1.0) -> void:
	if not _enabled or not _emitters.has(surface_type): return
	_trigger_count += 1
	_last_side = side
	var emitter := _emitters[surface_type] as CPUParticles3D
	var strength := clampf(intensity, 0.25, 1.8)
	var side_offset := -0.12 if side == "left" else 0.12
	emitter.position = Vector3(side_offset, 0.04, -0.02)
	emitter.initial_velocity_min = 0.35 * strength
	emitter.initial_velocity_max = 1.25 * strength
	emitter.scale_amount_min = 0.025 * strength
	emitter.scale_amount_max = 0.075 * strength
	if surface_type == "water":
		emitter.spread = 58.0
		emitter.gravity = Vector3(0, -4.8, 0)
		emitter.initial_velocity_min = 0.8 * strength
		emitter.initial_velocity_max = 2.0 * strength
	elif surface_type == "snow":
		emitter.spread = 68.0
		emitter.gravity = Vector3(0, -1.2, 0)
	elif surface_type == "mud":
		emitter.spread = 58.0
		emitter.gravity = Vector3(0, -4.0, 0)
		emitter.initial_velocity_min = 0.3 * strength
		emitter.initial_velocity_max = 0.9 * strength
	elif surface_type == "metal":
		emitter.spread = 26.0
		emitter.gravity = Vector3(0, -4.5, 0)
		emitter.initial_velocity_min = 0.9 * strength
		emitter.initial_velocity_max = 2.2 * strength
	elif surface_type == "leaves":
		emitter.spread = 72.0
		emitter.gravity = Vector3(0, -1.5, 0)
	elif surface_type == "stone":
		emitter.spread = 32.0
		emitter.gravity = Vector3(0, -5.0, 0)
	else:
		emitter.spread = 46.0
		emitter.gravity = Vector3(0, -3.2, 0)
	emitter.emitting = false
	emitter.restart()
	emitter.emitting = true

func trigger_landing(intensity: float = 1.25) -> void:
	trigger_step(_last_side, intensity)
	if surface_type == "water":
		trigger_step("right" if _last_side == "left" else "left", intensity * 0.8)

func trigger_sprint(intensity: float = 1.2) -> void:
	trigger_step(_last_side, intensity)

func _process(delta: float) -> void:
	_clock += delta

func diagnostics() -> Dictionary:
	var active := 0
	for emitter in _emitters.values():
		if (emitter as CPUParticles3D).emitting: active += 1
	return {"surface": surface_type, "quality": quality, "active_emitters": active, "steps": _trigger_count, "enabled": _enabled}

func _exit_tree() -> void:
	for emitter in _emitters.values():
		var particles := emitter as CPUParticles3D
		particles.emitting = false
