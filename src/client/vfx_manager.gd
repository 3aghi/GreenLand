# STATUS: DONE
# PHASE: 1
# DEPENDS: 
# SPEC: Pooled hit sparks, dust, level-up bursts, floating damage and loot numbers using
#   CPUParticles3D and Label3D.
# API:
#   func bind(p_client: GameClient) -> void            # optional: reacts to node hit / depleted events
#   func spark(pos: Vector3) -> void
#   func dust(pos: Vector3) -> void
#   func level_up(pos: Vector3) -> void
#   func floating_text(pos: Vector3, text: String, color: Color = Color.WHITE) -> void
# NOTES: Everything is pooled (no allocation while playing). When the pool is exhausted the oldest
#   effect is reused. Purely visual; nothing here changes game state.
class_name VfxManager
extends Node3D

const PARTICLE_POOL := 12
const LABEL_POOL := 16
const LABEL_LIFETIME := 1.0

var client: GameClient = null

var _particles: Array = []
var _next_particle: int = 0
var _labels: Array = []
var _label_age: Array = []
var _next_label: int = 0

func _ready() -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	var mesh := SphereMesh.new()
	mesh.radius = 0.06
	mesh.height = 0.12
	mesh.radial_segments = 4
	mesh.rings = 2
	mesh.material = mat
	for i in PARTICLE_POOL:
		var p := CPUParticles3D.new()
		p.mesh = mesh
		p.emitting = false
		p.one_shot = true
		p.amount = 16
		p.explosiveness = 0.95
		add_child(p)
		_particles.append(p)
	for i in LABEL_POOL:
		var l := Label3D.new()
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.pixel_size = 0.01
		l.font_size = 48
		l.outline_size = 10
		l.visible = false
		add_child(l)
		_labels.append(l)
		_label_age.append(LABEL_LIFETIME)

func bind(p_client: GameClient) -> void:
	client = p_client
	client.event_received.connect(_on_event)

## Reduces pooled particle work on lower-end devices without changing effect timing or gameplay.
func set_quality(level: String) -> void:
	var amount := int(GraphicsQuality.profile_for(level)["vfx_particle_amount"])
	for particle in _particles:
		(particle as CPUParticles3D).amount = amount

func _on_event(ev: Dictionary) -> void:
	if client == null:
		return
	match str(ev.get("type", "")):
		Ids.EVT_NODE_DAMAGED:
			var n: Dictionary = client.mirror.nodes.get(str(ev["node"]), {})
			if not n.is_empty():
				spark((n["pos"] as Vector3) + Vector3(0, 1.0, 0))
		Ids.EVT_NODE_DEPLETED:
			var d: Dictionary = client.mirror.nodes.get(str(ev["node"]), {})
			if not d.is_empty():
				dust((d["pos"] as Vector3) + Vector3(0, 0.5, 0))
		Ids.EVT_CREATURE_DAMAGED:
			var creature: Dictionary = client.mirror.creatures.get(str(ev.get("creature", "")), {})
			if not creature.is_empty():
				var pos: Vector3 = creature.get("pos", Vector3.ZERO)
				var crit := bool(ev.get("crit", false))
				var damage := int(round(float(ev.get("damage", 0.0))))
				floating_text(pos + Vector3(0, 1.8, 0), (str(damage) + "!") if crit else str(damage), Color("#FFD45C") if crit else Color("#FFFFFF"))
				_burst(pos + Vector3(0, 1.0, 0), Color("#FFE08A") if crit else Color("#D8E5F2"), 0.22, 2.8 if crit else 1.8, Vector3(0, -5.0, 0), 70.0)
		Ids.EVT_CREATURE_DIED:
			var defeated: Dictionary = client.mirror.creatures.get(str(ev.get("creature", "")), {})
			if not defeated.is_empty():
				var death_pos: Vector3 = defeated.get("pos", Vector3.ZERO)
				_burst(death_pos + Vector3(0, 0.8, 0), Color("#B8A1D9"), 0.65, 2.2, Vector3(0, 0.6, 0), 150.0)

func spark(pos: Vector3) -> void:
	_burst(pos, Color("#FFD36B"), 0.35, 3.5, Vector3(0, -9.0, 0), 45.0)

func dust(pos: Vector3) -> void:
	_burst(pos, Color("#BDB39A"), 0.8, 1.6, Vector3(0, -0.5, 0), 180.0)

func level_up(pos: Vector3) -> void:
	_burst(pos, Color("#7DFFB0"), 1.1, 3.0, Vector3(0, 2.0, 0), 180.0)

func _burst(pos: Vector3, c: Color, life: float, vel: float, grav: Vector3, spread_deg: float) -> void:
	var p := _particles[_next_particle] as CPUParticles3D
	_next_particle = (_next_particle + 1) % PARTICLE_POOL
	p.global_position = pos
	p.color = c
	p.lifetime = life
	p.initial_velocity_min = vel * 0.5
	p.initial_velocity_max = vel
	p.gravity = grav
	p.spread = spread_deg
	p.direction = Vector3.UP
	p.restart()
	p.emitting = true

func floating_text(pos: Vector3, text: String, color: Color = Color.WHITE) -> void:
	var l := _labels[_next_label] as Label3D
	_label_age[_next_label] = 0.0
	_next_label = (_next_label + 1) % LABEL_POOL
	l.text = text
	l.modulate = color
	l.global_position = pos
	l.visible = true

func _process(delta: float) -> void:
	for i in LABEL_POOL:
		var l := _labels[i] as Label3D
		if not l.visible:
			continue
		var age := float(_label_age[i]) + delta
		_label_age[i] = age
		if age >= LABEL_LIFETIME:
			l.visible = false
			continue
		l.position.y += delta * 1.2
		var m := l.modulate
		m.a = 1.0 - age / LABEL_LIFETIME
		l.modulate = m
