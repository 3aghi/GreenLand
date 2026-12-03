# STATUS: DONE
# PHASE: 1
# DEPENDS: core/ids.gd, client/graphics_quality.gd
# SPEC: Shared pooled world feedback for combat, gathering, rewards, magic, travel and discovery.
# API: bind, set_quality, spark, dust, level_up, heal, magic, loot, craft, harvest,
#   discovery, quest_complete, teleport, buff, debuff, splash, tame, mount, floating_text.
# NOTES: Presentation only. Reuses particle, label and ring pools; never mutates simulation state.
class_name VfxManager
extends Node3D

const PARTICLE_POOL := 18
const LABEL_POOL := 24
const RING_POOL := 10
const LABEL_LIFETIME := 1.0
const RING_LIFETIME := 0.72
const DEFAULT_PARTICLES := 16

var client: GameClient = null
var _particles: Array = []
var _next_particle := 0
var _labels: Array = []
var _label_age: Array = []
var _next_label := 0
var _rings: Array = []
var _ring_age: Array = []
var _ring_lifetime: Array = []
var _ring_start_scale: Array = []
var _next_ring := 0
var _last_hp := -1.0
var _quest_completed: Dictionary = {}
var _active_effects: Dictionary = {}
var _quality := "high"

func _ready() -> void:
	_build_particle_pool()
	_build_label_pool()
	_build_ring_pool()

func _build_particle_pool() -> void:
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
		var particle := CPUParticles3D.new()
		particle.name = "PooledParticles_%02d" % i
		particle.mesh = mesh
		particle.emitting = false
		particle.one_shot = true
		particle.amount = DEFAULT_PARTICLES
		particle.explosiveness = 0.95
		add_child(particle)
		_particles.append(particle)

func _build_label_pool() -> void:
	for i in LABEL_POOL:
		var label := Label3D.new()
		label.name = "PooledLabel_%02d" % i
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.pixel_size = 0.01
		label.font_size = 48
		label.outline_size = 10
		label.visible = false
		add_child(label)
		_labels.append(label)
		_label_age.append(LABEL_LIFETIME)

func _build_ring_pool() -> void:
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.42
	ring_mesh.outer_radius = 0.50
	ring_mesh.rings = 8
	ring_mesh.ring_segments = 12
	for i in RING_POOL:
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.albedo_color = Color(0.35, 0.85, 1.0, 0.9)
		material.no_depth_test = true
		var mesh_instance := MeshInstance3D.new()
		mesh_instance.name = "PooledRing_%02d" % i
		mesh_instance.mesh = ring_mesh
		mesh_instance.material_override = material
		mesh_instance.visible = false
		add_child(mesh_instance)
		_rings.append(mesh_instance)
		_ring_age.append(RING_LIFETIME)
		_ring_lifetime.append(RING_LIFETIME)
		_ring_start_scale.append(1.0)

func bind(p_client: GameClient) -> void:
	if client != null and client.event_received.is_connected(_on_event):
		client.event_received.disconnect(_on_event)
	client = p_client
	_quest_completed.clear()
	_last_hp = -1.0
	if client == null:
		return
	if not client.event_received.is_connected(_on_event):
		client.event_received.connect(_on_event)
	var local_player: Dictionary = client.mirror.players.get(client.player_id, {})
	_last_hp = float(local_player.get("hp", -1.0))

## Apply the project's existing mobile quality profile to every pooled particle.
func set_quality(level: String) -> void:
	_quality = level if level in ["low", "medium", "high"] else "high"
	var amount := int(GraphicsQuality.profile_for(_quality).get("vfx_particle_amount", DEFAULT_PARTICLES))
	for particle in _particles:
		(particle as CPUParticles3D).amount = maxi(2, amount)

## Clear temporary presentation when the gameplay world is being replaced.
## Pools remain allocated and ready for the next map; no per-effect nodes are created.
func clear_transient_effects() -> void:
	for label in _labels:
		(label as Label3D).visible = false
	for ring_visual in _rings:
		(ring_visual as MeshInstance3D).visible = false
	for particle in _particles:
		var pooled := particle as CPUParticles3D
		pooled.emitting = false
		pooled.visible = false
	_quest_completed.clear()
	_active_effects.clear()

## Lightweight diagnostics for a future debug overlay or automated smoke report.
func pool_status() -> Dictionary:
	var active_labels := 0
	var active_rings := 0
	var active_particles := 0
	for label in _labels:
		if (label as Label3D).visible: active_labels += 1
	for ring_visual in _rings:
		if (ring_visual as MeshInstance3D).visible: active_rings += 1
	for particle in _particles:
		if (particle as CPUParticles3D).emitting: active_particles += 1
	return {
		"labels_active": active_labels,
		"labels_capacity": LABEL_POOL,
		"rings_active": active_rings,
		"rings_capacity": RING_POOL,
		"particles_active": active_particles,
		"particles_capacity": PARTICLE_POOL,
		"quality": _quality,
	}

func _exit_tree() -> void:
	if client != null and client.event_received.is_connected(_on_event):
		client.event_received.disconnect(_on_event)

func _local_event(ev: Dictionary) -> bool:
	if not ev.has("player"):
		return true
	return str(ev.get("player", "")) == client.player_id

func _player_position() -> Vector3:
	if client == null:
		return global_position
	var player: Dictionary = client.mirror.players.get(client.player_id, {})
	return player.get("pos", global_position)

func _node_position(node_id: String) -> Vector3:
	if client == null:
		return global_position
	var node: Dictionary = client.mirror.nodes.get(node_id, {})
	return node.get("pos", global_position)

func _creature_position(creature_id: String) -> Vector3:
	if client == null:
		return global_position
	var creature: Dictionary = client.mirror.creatures.get(creature_id, {})
	return creature.get("pos", global_position)

func _update_status_effects(effects_value: Variant) -> void:
	var effects: Dictionary = effects_value if effects_value is Dictionary else {}
	for effect_id in effects:
		if not _active_effects.has(str(effect_id)):
			buff(_player_position(), str(effect_id).replace("_", " "))
	for effect_id in _active_effects:
		if not effects.has(effect_id):
			floating_text(_player_position() + Vector3(0, 1.3, 0), "%s ENDED" % str(effect_id).to_upper(), Color("#C8D4E4"))
	_active_effects = effects.duplicate(true)

## Telegraph of a charging creature: a red strip on the ground along the locked line that lingers for the wind-up, so the
## player can see where to sidestep.
func _charge_warning(ev: Dictionary) -> void:
	if client == null: return
	var cr: Dictionary = client.mirror.creatures.get(str(ev.get("creature", "")), {})
	if cr.is_empty(): return
	var origin: Vector3 = cr.get("pos", Vector3.ZERO)
	var dir: Vector2 = ev.get("dir", Vector2(0, -1))
	var length := float(ev.get("dash", 13.0))
	var strip := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(1.8, 0.05, length)
	strip.mesh = box
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.15, 0.1, 0.35)
	strip.material_override = mat
	add_child(strip)
	strip.global_position = origin + Vector3(dir.x, 0.0, dir.y) * length * 0.5 + Vector3(0, 0.12, 0)
	strip.rotation.y = atan2(-dir.x, -dir.y)
	var tween := create_tween()
	tween.tween_property(mat, "albedo_color:a", 0.75, 1.3)
	tween.tween_callback(strip.queue_free)

## Arrow / bolt / blast flight: from the shooter's chest to the target's body, then an impact burst (blasts add a ring).
func _launch_shot(ev: Dictionary) -> void:
	var ammo := str(ev.get("ammo", ""))
	var from: Vector3 = ev.get("from", Vector3.ZERO) + Vector3(0, 1.3, 0)
	var to: Vector3 = ev.get("to", from) + Vector3(0, 0.9, 0)
	var shot := ProjectileView.new()
	add_child(shot)
	shot.setup(ammo, from, to)
	shot.landed.connect(_on_projectile_landed)

func _on_projectile_landed(at: Vector3, ammo: String) -> void:
	spark(at)
	if ammo.contains("explosive") or ammo.contains("magma"):
		ring(at, ProjectileView.tint_for(ammo), 4.5, 0.6)
		_burst(at, ProjectileView.tint_for(ammo), 0.7, 5.0, Vector3(0, -4.0, 0), 180.0, 26)
	elif ammo.contains("frost"):
		_burst(at, Color("#BDEBFF"), 0.6, 3.0, Vector3(0, -3.0, 0), 120.0, 16)

func _on_event(ev: Dictionary) -> void:
	if client == null:
		return
	match str(ev.get("type", "")):
		"creature_charge":
			if str(ev.get("phase", "")) == "windup": _charge_warning(ev)
		Ids.EVT_NODE_DAMAGED:
			var node_id := str(ev.get("node", ""))
			spark(_node_position(node_id) + Vector3.UP)
		Ids.EVT_NODE_DEPLETED:
			dust(_node_position(str(ev.get("node", ""))) + Vector3(0, 0.5, 0))
			harvest(_node_position(str(ev.get("node", ""))))
		Ids.EVT_CREATURE_DAMAGED:
			var creature_id := str(ev.get("creature", ""))
			var creature_pos := _creature_position(creature_id)
			var damage := int(round(float(ev.get("damage", 0.0))))
			var critical := bool(ev.get("crit", false))
			if damage > 0:
				floating_text(creature_pos + Vector3(0, 1.8, 0), str(damage) + ("!" if critical else ""), Color("#FFD45C") if critical else Color("#FFFFFF"))
			impact(creature_pos + Vector3(0, 1.0, 0), critical)
		Ids.EVT_SHOT:
			_launch_shot(ev)
		Ids.EVT_CANNON_FIRED:
			var muzzle: Vector3 = ev.get("from", _player_position())
			var target_at: Vector3 = ev.get("to", muzzle)
			for i in clampi(int(ev.get("fired", 1)), 1, 6):
				dust(muzzle + Vector3(randf_range(-0.6, 0.6), 0.2, randf_range(-0.6, 0.6)))
			spark(muzzle)
			death_burst(target_at + Vector3(0, 0.6, 0))
			impact(target_at + Vector3(0, 1.0, 0), true)
		Ids.EVT_CREATURE_DIED:
			var fallen_pos := _creature_position(str(ev.get("creature", "")))
			death_burst(fallen_pos)
			if str(ev.get("killer", "")) == client.player_id:
				var drops: Dictionary = ev.get("drops", {})
				for item_id in drops:
					loot(fallen_pos, int(drops[item_id]), _item_label(str(item_id)))
		Ids.EVT_LEVEL_UP:
			if _local_event(ev):
				level_up(_player_position())
		Ids.EVT_XP:
			if _local_event(ev):
				floating_text(_player_position() + Vector3(0, 1.1, 0), "LEVEL %d" % int(ev.get("level", 1)), Color("#B7E6FF"))
		Ids.EVT_DISCOVERED:
			if _local_event(ev):
				discovery(_player_position(), str(ev.get("discovery", "New discovery")))
		Ids.EVT_QUEST_UPDATED:
			if _local_event(ev):
				var quest_id := str(ev.get("quest_id", ""))
				var state: Dictionary = ev.get("state", {})
				var completed := bool(state.get("completed", false))
				if completed and not bool(_quest_completed.get(quest_id, false)):
					quest_complete(_player_position())
				_quest_completed[quest_id] = completed
		Ids.EVT_ABILITY:
			if _local_event(ev):
				magic(_player_position(), str(ev.get("ability", "")))
		Ids.EVT_PLAYER_TELEPORT:
			if _local_event(ev):
				teleport(ev.get("pos", _player_position()))
		Ids.EVT_VITALS:
			if _local_event(ev):
				var current_hp := float(ev.get("hp", _last_hp))
				if _last_hp >= 0.0 and current_hp > _last_hp + 0.01:
					heal(_player_position())
				_last_hp = current_hp
		Ids.EVT_PLAYER_HURT:
			if _local_event(ev):
				hurt(_player_position(), int(round(float(ev.get("damage", 0.0)))))
		Ids.EVT_CREATURE_TAMED:
			tame(_creature_position(str(ev.get("creature", ""))))
		Ids.EVT_PET_LEVEL:
			var pet_pos := _creature_position(str(ev.get("creature", "")))
			level_up(pet_pos)
			floating_text(pet_pos + Vector3(0, 2.8, 0), "PET LV. %d" % int(ev.get("level", 1)), Color("#FFB8DE"))
		Ids.EVT_INVENTORY:
			if _local_event(ev):
				var gained: Dictionary = ev.get("gained", {})
				for item_id in gained:
					var item_name := str(item_id)
					if "fish" in item_name or "koi" in item_name or "glassfin" in item_name or "betta" in item_name:
						fishing_catch(_player_position(), item_name)
					else:
						loot(_player_position(), int(gained[item_id]), _item_label(item_name))
		Ids.EVT_CRAFTED:
			if _local_event(ev):
				var outputs: Dictionary = ev.get("outputs", {})
				var first_output := str(outputs.keys()[0]) if not outputs.is_empty() else "crafted"
				craft(_player_position(), _item_label(first_output))
		Ids.EVT_ITEM_BROKEN:
			if _local_event(ev):
				floating_text(_player_position() + Vector3(0, 1.8, 0), Localization.tr_key("vfx.broken"), Color("#FF8C83"))
				impact(_player_position() + Vector3.UP, true)
		Ids.EVT_PLAYER_DIED:
			if _local_event(ev):
				death_burst(_player_position())
		Ids.EVT_STATUS_EFFECT:
			if _local_event(ev):
				_update_status_effects(ev.get("effects", {}))
		Ids.EVT_WEATHER:
			weather_shift(_player_position(), str(ev.get("weather", "clear")))
		Ids.EVT_MOUNTED:
			if _local_event(ev):
				mount(_player_position(), true)
		Ids.EVT_DISMOUNTED:
			if _local_event(ev):
				mount(_player_position(), false)

# -- Public reusable effect API -------------------------------------------------

func spark(pos: Vector3) -> void:
	_burst(pos, Color("#FFD36B"), 0.35, 3.5, Vector3(0, -9.0, 0), 45.0, 14)

func dust(pos: Vector3) -> void:
	_burst(pos, Color("#BDB39A"), 0.8, 1.6, Vector3(0, -0.5, 0), 180.0, 20)

func level_up(pos: Vector3) -> void:
	_burst(pos + Vector3.UP * 0.25, Color("#7DFFB0"), 1.1, 3.0, Vector3(0, 2.0, 0), 180.0, 24)
	ring(pos, Color("#8DFFC0"), 2.4, 0.95)
	floating_text(pos + Vector3(0, 2.4, 0), Localization.tr_key("vfx.level_up"), Color("#A5FFC7"))

func heal(pos: Vector3) -> void:
	_burst(pos, Color("#6DFFB2"), 0.9, 2.1, Vector3(0, 1.4, 0), 150.0, 18)
	ring(pos, Color("#72FFC0"), 1.65, 0.8)
	floating_text(pos + Vector3(0, 1.5, 0), "+", Color("#83FFC0"))

func magic(pos: Vector3, ability_id: String = "") -> void:
	var tint := _ability_color(ability_id)
	_burst(pos + Vector3.UP * 0.7, tint, 0.85, 3.2, Vector3(0, 1.1, 0), 160.0, 22)
	ring(pos, tint, 2.0, 0.9)

func loot(pos: Vector3, amount: int = 1, item_name: String = "Loot") -> void:
	_burst(pos + Vector3.UP * 0.25, Color("#F5D779"), 0.75, 2.4, Vector3(0, 1.5, 0), 100.0, 16)
	floating_text(pos + Vector3(0, 1.3, 0), "+%d %s" % [amount, item_name], Color("#FFE59A"))

func craft(pos: Vector3, item_name: String = "crafted") -> void:
	_burst(pos, Color("#A9D7FF"), 0.55, 1.8, Vector3(0, 0.8, 0), 120.0, 14)
	floating_text(pos + Vector3(0, 1.2, 0), item_name, Color("#B9E2FF"))

func harvest(pos: Vector3) -> void:
	_burst(pos, Color("#A6D77A"), 0.7, 2.0, Vector3(0, 1.0, 0), 145.0, 18)
	floating_text(pos + Vector3(0, 1.0, 0), Localization.tr_key("vfx.gathered"), Color("#C8F2A2"))

func discovery(pos: Vector3, discovery_name: String = "New discovery") -> void:
	_burst(pos + Vector3.UP * 0.4, Color("#7EDCFF"), 1.2, 2.6, Vector3(0, 1.8, 0), 180.0, 24)
	ring(pos, Color("#80DFFF"), 2.8, 1.0)
	floating_text(pos + Vector3(0, 2.0, 0), "DISCOVERED", Color("#A8E9FF"))

func quest_complete(pos: Vector3) -> void:
	_burst(pos + Vector3.UP * 0.5, Color("#F4D16D"), 1.0, 3.4, Vector3(0, 2.0, 0), 180.0, 28)
	ring(pos, Color("#FFE08A"), 2.8, 1.0)
	floating_text(pos + Vector3(0, 2.2, 0), Localization.tr_key("vfx.quest_done"), Color("#FFE8A6"))

func teleport(pos: Vector3) -> void:
	_burst(pos, Color("#8CB8FF"), 0.65, 4.2, Vector3(0, 0.5, 0), 180.0, 26)
	ring(pos, Color("#9FC7FF"), 2.5, 0.95)

func buff(pos: Vector3, effect_name: String = "BUFF") -> void:
	_burst(pos, Color("#7DFFB0"), 0.8, 2.0, Vector3(0, 1.5, 0), 130.0, 18)
	floating_text(pos + Vector3(0, 1.7, 0), effect_name.to_upper(), Color("#A5FFC7"))

func debuff(pos: Vector3, effect_name: String = "WEAKENED") -> void:
	_burst(pos, Color("#B59AE8"), 0.8, 1.8, Vector3(0, -0.2, 0), 150.0, 18)
	floating_text(pos + Vector3(0, 1.5, 0), effect_name.to_upper(), Color("#D0B9FF"))

func splash(pos: Vector3) -> void:
	_burst(pos, Color("#82D9F5"), 0.55, 2.6, Vector3(0, -1.5, 0), 150.0, 20)
	ring(pos, Color("#9CEAFF"), 1.8, 0.55)

func tame(pos: Vector3) -> void:
	_burst(pos + Vector3.UP * 0.4, Color("#FF9CCB"), 0.9, 2.1, Vector3(0, 1.8, 0), 170.0, 20)
	floating_text(pos + Vector3(0, 1.8, 0), "TAMED!", Color("#FFC0DD"))

func mount(pos: Vector3, mounted: bool) -> void:
	var tint := Color("#E8C77B") if mounted else Color("#B9D5EA")
	_burst(pos, tint, 0.45, 1.7, Vector3(0, 0.8, 0), 130.0, 12)
	floating_text(pos + Vector3(0, 1.3, 0), "MOUNTED" if mounted else "DISMOUNTED", tint)

func treasure(pos: Vector3) -> void:
	_burst(pos + Vector3.UP * 0.35, Color("#FFD66F"), 1.0, 3.0, Vector3(0, 2.2, 0), 180.0, 26)
	ring(pos, Color("#FFD66F"), 2.2, 0.85)
	floating_text(pos + Vector3(0, 2.0, 0), "TREASURE!", Color("#FFE79A"))

func fishing_catch(pos: Vector3, fish_name: String = "Fish") -> void:
	splash(pos)
	_burst(pos + Vector3.UP * 0.35, Color("#9DEBFF"), 0.75, 2.0, Vector3(0, 1.6, 0), 140.0, 16)
	floating_text(pos + Vector3(0, 1.4, 0), _item_label(fish_name), Color("#B8F0FF"))

func weather_shift(pos: Vector3, weather: String) -> void:
	var label := weather.replace("_", " ").to_upper()
	var tint := Color("#9BCBFF")
	match weather:
		"rain": tint = Color("#8FC9F2")
		"storm": tint = Color("#B6A4E8")
		"fog": tint = Color("#C7D3D9")
		"clear": tint = Color("#FFE5A1")
	_burst(pos + Vector3.UP * 1.5, tint, 0.7, 1.5, Vector3(0, 0.8, 0), 180.0, 12)
	floating_text(pos + Vector3(0, 2.5, 0), label, tint)

func storm_flash(pos: Vector3) -> void:
	_burst(pos + Vector3.UP * 3.0, Color("#E7EFFF"), 0.18, 6.0, Vector3(0, -2.0, 0), 25.0, 30)
	ring(pos, Color("#AFCBFF"), 3.2, 0.35)

func firework(pos: Vector3, tint: Color = Color("#FFD66F")) -> void:
	_burst(pos, tint, 1.25, 5.2, Vector3(0, -1.2, 0), 180.0, 36)
	floating_text(pos + Vector3(0, 1.6, 0), "✦", tint)

func interact(pos: Vector3) -> void:
	_burst(pos + Vector3.UP * 0.6, Color("#E6D5A8"), 0.32, 1.2, Vector3(0, 0.3, 0), 80.0, 8)

func checkpoint(pos: Vector3) -> void:
	_burst(pos, Color("#8DE7D0"), 1.0, 2.8, Vector3(0, 1.5, 0), 180.0, 20)
	ring(pos, Color("#8DE7D0"), 2.5, 1.0)
	floating_text(pos + Vector3(0, 1.8, 0), "CHECKPOINT", Color("#A6F7E2"))

func shield(pos: Vector3, enabled: bool = true) -> void:
	var tint := Color("#8CCBFF") if enabled else Color("#AAB5C0")
	_burst(pos + Vector3.UP, tint, 0.65, 1.5, Vector3(0, 0.8, 0), 120.0, 16)
	floating_text(pos + Vector3(0, 1.8, 0), Localization.tr_key("vfx.shield_on") if enabled else Localization.tr_key("vfx.shield_off"), tint)

func celebration(pos: Vector3) -> void:
	firework(pos + Vector3.UP * 1.5, Color("#FFD66F"))
	firework(pos + Vector3(-0.8, 1.1, 0.3), Color("#91D9FF"))
	firework(pos + Vector3(0.8, 1.1, -0.3), Color("#FFA9D0"))

func resource_respawn(pos: Vector3) -> void:
	_burst(pos, Color("#9FE08D"), 0.9, 1.8, Vector3(0, 1.3, 0), 160.0, 18)
	ring(pos, Color("#A8E89B"), 1.45, 0.55)

func plant_growth(pos: Vector3) -> void:
	_burst(pos, Color("#B6E887"), 0.85, 1.5, Vector3(0, 1.6, 0), 90.0, 12)
	floating_text(pos + Vector3(0, 0.9, 0), "GROWTH", Color("#C9F5A6"))

func fishing_bite(pos: Vector3) -> void:
	_burst(pos, Color("#A3E8FF"), 0.3, 1.1, Vector3(0, 0.6, 0), 50.0, 8)
	floating_text(pos + Vector3(0, 0.8, 0), "BITE!", Color("#B8F0FF"))

func rare_drop(pos: Vector3, item_name: String) -> void:
	_burst(pos + Vector3.UP * 0.4, Color("#C79BFF"), 1.0, 3.8, Vector3(0, 2.0, 0), 180.0, 30)
	ring(pos, Color("#C79BFF"), 2.6, 1.0)
	floating_text(pos + Vector3(0, 2.1, 0), "RARE: " + item_name, Color("#DCC4FF"))

func boss_intro(pos: Vector3, boss_name: String) -> void:
	_burst(pos + Vector3.UP, Color("#FF8A72"), 1.1, 3.4, Vector3(0, 1.0, 0), 180.0, 30)
	ring(pos, Color("#FF8A72"), 3.4, 1.1)
	floating_text(pos + Vector3(0, 2.8, 0), boss_name.to_upper(), Color("#FFB1A0"))

func boss_defeated(pos: Vector3) -> void:
	celebration(pos)
	ring(pos, Color("#FFD77C"), 3.8, 1.2)
	floating_text(pos + Vector3(0, 3.0, 0), Localization.tr_key("vfx.boss_down"), Color("#FFE8A6"))

func pet_happy(pos: Vector3) -> void:
	_burst(pos + Vector3.UP * 0.7, Color("#FFB5D8"), 0.8, 1.7, Vector3(0, 1.4, 0), 150.0, 14)
	floating_text(pos + Vector3(0, 1.8, 0), "♥", Color("#FFB5D8"))

func dungeon_enter(pos: Vector3) -> void:
	_burst(pos, Color("#A78BE0"), 0.95, 3.2, Vector3(0, 0.8, 0), 180.0, 24)
	ring(pos, Color("#A78BE0"), 2.8, 0.95)
	floating_text(pos + Vector3(0, 2.0, 0), "DUNGEON", Color("#C9B6F3"))

func dungeon_exit(pos: Vector3) -> void:
	_burst(pos, Color("#8ADFC5"), 0.75, 2.4, Vector3(0, 1.4, 0), 180.0, 18)
	ring(pos, Color("#8ADFC5"), 2.0, 0.75)
	floating_text(pos + Vector3(0, 1.8, 0), Localization.tr_key("vfx.safe_zone"), Color("#B1F3DE"))

func nightfall(pos: Vector3) -> void:
	_burst(pos + Vector3.UP * 2.0, Color("#9BA9E8"), 1.2, 1.1, Vector3(0, 0.15, 0), 180.0, 12)
	floating_text(pos + Vector3(0, 2.5, 0), "NIGHTFALL", Color("#C0C8FF"))

func hurt(pos: Vector3, damage: int = 0) -> void:
	_burst(pos + Vector3.UP * 0.8, Color("#FF7777"), 0.35, 2.0, Vector3(0, -1.0, 0), 100.0, 12)
	if damage > 0:
		floating_text(pos + Vector3(0, 1.7, 0), "-%d" % damage, Color("#FF9B9B"))

func impact(pos: Vector3, critical: bool = false) -> void:
	var tint := Color("#FFE08A") if critical else Color("#D8E5F2")
	_burst(pos, tint, 0.22, 2.8 if critical else 1.8, Vector3(0, -5.0, 0), 70.0, 10)

func death_burst(pos: Vector3) -> void:
	_burst(pos + Vector3.UP * 0.8, Color("#B8A1D9"), 0.65, 2.2, Vector3(0, 0.6, 0), 150.0, 22)
	ring(pos, Color("#B8A1D9"), 1.65, 0.7)

func ring(pos: Vector3, tint: Color = Color.WHITE, max_scale: float = 2.0, duration: float = RING_LIFETIME) -> void:
	var index := _next_ring
	_next_ring = (_next_ring + 1) % RING_POOL
	var visual := _rings[index] as MeshInstance3D
	_ring_age[index] = 0.0
	_ring_lifetime[index] = maxf(0.1, duration)
	_ring_start_scale[index] = maxf(0.1, max_scale)
	visual.global_position = pos + Vector3.UP * 0.06
	visual.scale = Vector3.ONE * 0.12
	visual.visible = true
	var material := visual.material_override as StandardMaterial3D
	material.albedo_color = Color(tint.r, tint.g, tint.b, tint.a)
	visual.set_meta("ring_tint", tint)
	visual.set_meta("ring_max_scale", maxf(0.1, max_scale))

func _burst(pos: Vector3, tint: Color, life: float, velocity: float, gravity: Vector3, spread_deg: float, amount: int = DEFAULT_PARTICLES) -> void:
	if _particles.is_empty():
		return
	var particle := _particles[_next_particle] as CPUParticles3D
	_next_particle = (_next_particle + 1) % PARTICLE_POOL
	particle.global_position = pos
	particle.visible = true
	particle.color = tint
	particle.lifetime = maxf(0.1, life)
	particle.amount = _scaled_amount(amount)
	particle.initial_velocity_min = velocity * 0.5
	particle.initial_velocity_max = velocity
	particle.gravity = gravity
	particle.spread = spread_deg
	particle.direction = Vector3.UP
	particle.restart()
	particle.emitting = true

func _scaled_amount(amount: int) -> int:
	var multiplier := 1.0
	match _quality:
		"low": multiplier = 0.45
		"medium": multiplier = 0.72
	return maxi(3, int(round(float(amount) * multiplier)))

func _ability_color(ability_id: String) -> Color:
	var id := ability_id.to_lower()
	if "heal" in id or "life" in id: return Color("#75F3B0")
	if "fire" in id or "flame" in id: return Color("#FF985E")
	if "ice" in id or "frost" in id: return Color("#8BE6FF")
	if "shadow" in id or "dark" in id: return Color("#B59AE8")
	if "light" in id or "holy" in id: return Color("#FFE58B")
	return Color("#9BCBFF")

func floating_text(pos: Vector3, text: String, color: Color = Color.WHITE) -> void:
	if _labels.is_empty() or text.is_empty():
		return
	var label := _labels[_next_label] as Label3D
	_label_age[_next_label] = 0.0
	_next_label = (_next_label + 1) % LABEL_POOL
	label.text = text
	label.modulate = color
	label.position = to_local(pos)
	label.visible = true

func _process(delta: float) -> void:
	_update_labels(delta)
	_update_rings(delta)

func _update_labels(delta: float) -> void:
	for i in LABEL_POOL:
		var label := _labels[i] as Label3D
		if not label.visible:
			continue
		var age := float(_label_age[i]) + delta
		_label_age[i] = age
		if age >= LABEL_LIFETIME:
			label.visible = false
			continue
		label.position.y += delta * 1.2
		var tint := label.modulate
		tint.a = 1.0 - age / LABEL_LIFETIME
		label.modulate = tint

func _update_rings(delta: float) -> void:
	for i in RING_POOL:
		var visual := _rings[i] as MeshInstance3D
		if not visual.visible:
			continue
		var age := float(_ring_age[i]) + delta
		_ring_age[i] = age
		var duration := float(_ring_lifetime[i])
		if age >= duration:
			visual.visible = false
			continue
		var progress := clampf(age / duration, 0.0, 1.0)
		var max_scale := float(_ring_start_scale[i])
		var eased := 1.0 - pow(1.0 - progress, 2.0)
		visual.scale = Vector3.ONE * lerpf(0.12, max_scale, eased)
		var material := visual.material_override as StandardMaterial3D
		var tint: Color = visual.get_meta("ring_tint", Color.WHITE)
		material.albedo_color = Color(tint.r, tint.g, tint.b, (1.0 - progress) * tint.a)

## Localized display name of an item id (falls back to a readable id).
static func _item_label(id: String) -> String:
	var key := "item." + id
	var t := Localization.tr_key(key)
	return t if t != key else id.replace("_", " ").capitalize()
