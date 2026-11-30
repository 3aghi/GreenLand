# STATUS: DONE
# SPEC: 3D markers for loot piles (killed creatures) and death bags: a small sack with a golden glow ring that
#   bobs gently so it can be spotted. sync() diffs against mirror.flags.loot_piles / death_bags once in a while.
class_name LootPileView
extends Node3D

const COLORS := {"pile": Color("#F2C94C"), "bag": Color("#9B6BD6")}
var _views: Dictionary = {}          # id -> Node3D
var _t := 0.0

func sync(flags: Dictionary, map_id: int) -> void:
	var want := {}
	for id in flags.get("loot_piles", {}): want[str(id)] = ["pile", flags["loot_piles"][id]]
	for id in flags.get("death_bags", {}): want[str(id)] = ["bag", flags["death_bags"][id]]
	for id in _views.keys():
		if not want.has(id) or int(want[id][1].get("map_id", 1)) != map_id:
			(_views[id] as Node3D).queue_free()
			_views.erase(id)
	for id in want:
		if _views.has(id) or int(want[id][1].get("map_id", 1)) != map_id: continue
		var node := _build(str(want[id][0]))
		add_child(node)
		node.position = want[id][1].get("pos", Vector3.ZERO)
		_views[id] = node

func _build(kind: String) -> Node3D:
	var root := Node3D.new()
	var sack := NodeModels.make("abandoned_pack")
	if sack != null:
		root.add_child(sack)
		if kind == "bag": sack.scale = Vector3(1.3, 1.3, 1.3)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.42
	torus.outer_radius = 0.5
	ring.mesh = torus
	ring.position = Vector3(0, 0.06, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = COLORS[kind]
	mat.emission_enabled = true
	mat.emission = COLORS[kind]
	mat.emission_energy_multiplier = 1.6
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = mat
	root.add_child(ring)
	return root

func _process(delta: float) -> void:
	_t += delta
	for id in _views:
		var n := _views[id] as Node3D
		if n.get_child_count() > 1: (n.get_child(1) as Node3D).scale = Vector3.ONE * (1.0 + 0.12 * sin(_t * 3.0))
