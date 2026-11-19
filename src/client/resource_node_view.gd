# STATUS: DONE
# PHASE: 1
# DEPENDS: client/placeholder_factory.gd
# SPEC: Displays resource nodes using grouped MultiMesh batches where possible, with per-node fallback visuals and hit/depletion/respawn feedback.
class_name ResourceNodeView
extends Node3D

var _nodes: Dictionary = {}
var _visuals: Dictionary = {}
var _hit_timers: Dictionary = {}

const FAR_M := 75.0

func add_node(node_id: String, node_type: String, world_pos: Vector3, yaw: float = 0.0) -> void:
	remove_node(node_id)
	position = world_pos
	var visual := AssetCatalog.make_visual("node", node_type)
	visual.position = Vector3.ZERO
	visual.rotation.y = yaw
	for mi in visual.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.visibility_range_end <= 0.0:
			m.visibility_range_end = FAR_M       # distant resources are fog-covered anyway; do not pay draw calls for them
			m.visibility_range_end_margin = 6.0
	for l in visual.find_children("*", "OmniLight3D", true, false):
		var light := l as OmniLight3D
		light.distance_fade_enabled = true       # glowing plants: no dynamic light cost when far away
		light.distance_fade_begin = 30.0
		light.distance_fade_length = 15.0
	add_child(visual)
	_nodes[node_id] = {"type": node_type, "position": world_pos, "yaw": yaw, "active": true}
	_visuals[node_id] = visual
	var height := 4.8 if ("tree" in node_type or "pine" in node_type) else 1.8
	WorldLod.attach(self, "node", node_type, height)

func remove_node(node_id: String) -> void:
	if _visuals.has(node_id):
		var old := _visuals[node_id] as Node3D
		if is_instance_valid(old): old.queue_free()
		_visuals.erase(node_id)
	_nodes.erase(node_id)
	_hit_timers.erase(node_id)

func hit(node_id: String) -> void:
	if not _visuals.has(node_id): return
	_hit_timers[node_id] = 0.22
	var visual := _visuals[node_id] as Node3D
	visual.scale = Vector3(1.12, 0.88, 1.12)

func deplete(node_id: String) -> void:
	if not _nodes.has(node_id): return
	(_nodes[node_id] as Dictionary)["active"] = false
	WorldLod.set_impostor_active(self, false)
	var visual := _visuals.get(node_id) as Node3D
	if is_instance_valid(visual):
		var tween := create_tween()
		tween.tween_property(visual, "scale", Vector3(0.05, 0.05, 0.05), 0.2)
		tween.parallel().tween_property(visual, "position:y", visual.position.y - 0.35, 0.2)

func respawn(node_id: String) -> void:
	if not _nodes.has(node_id): return
	(_nodes[node_id] as Dictionary)["active"] = true
	WorldLod.set_impostor_active(self, true)
	var visual := _visuals.get(node_id) as Node3D
	if is_instance_valid(visual):
		visual.scale = Vector3.ZERO
		var tween := create_tween()
		tween.tween_property(visual, "scale", Vector3.ONE, 0.28).set_trans(Tween.TRANS_BACK)

func _process(delta: float) -> void:
	for id in _hit_timers.keys():
		var remaining: float = float(_hit_timers[id]) - delta
		if remaining <= 0.0:
			_hit_timers.erase(id)
			var visual := _visuals.get(id) as Node3D
			if is_instance_valid(visual): visual.scale = Vector3.ONE
		else:
			_hit_timers[id] = remaining
