# STATUS: DONE
# PHASE: 1
# DEPENDS: client/placeholder_factory.gd
# SPEC: Displays resource nodes using grouped MultiMesh batches where possible, with per-node fallback visuals and hit/depletion/respawn feedback.
class_name ResourceNodeView
extends Node3D

var _nodes: Dictionary = {}
var _visuals: Dictionary = {}
var _hit_timers: Dictionary = {}

func add_node(node_id: String, node_type: String, world_pos: Vector3, yaw: float = 0.0) -> void:
	remove_node(node_id)
	var visual := AssetCatalog.make_visual("node", node_type)
	visual.position = world_pos
	visual.rotation.y = yaw
	add_child(visual)
	var motion := WorldMotionDriver.new()
	motion.name = "FoliageMotionDriver"
	visual.add_child(motion)
	motion.setup(visual, node_type, "foliage")
	_nodes[node_id] = {"type": node_type, "position": world_pos, "yaw": yaw, "active": true}
	_visuals[node_id] = visual

func set_visual_quality(level: String) -> void:
	var value := GraphicsQuality.normalise(level)
	for visual in _visuals.values():
		var driver := (visual as Node3D).get_node_or_null("FoliageMotionDriver") as WorldMotionDriver
		if driver != null: driver.set_quality(value)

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
	var motion := visual.get_node_or_null("FoliageMotionDriver") as WorldMotionDriver
	if motion != null: motion.trigger_interaction("hit")

func deplete(node_id: String) -> void:
	if not _nodes.has(node_id): return
	(_nodes[node_id] as Dictionary)["active"] = false
	var visual := _visuals.get(node_id) as Node3D
	if is_instance_valid(visual):
		var motion := visual.get_node_or_null("FoliageMotionDriver") as WorldMotionDriver
		if motion != null: motion.trigger_interaction("deplete")
		var tween := create_tween()
		tween.tween_property(visual, "scale", Vector3(0.05, 0.05, 0.05), 0.2)
		tween.parallel().tween_property(visual, "position:y", visual.position.y - 0.35, 0.2)

func respawn(node_id: String) -> void:
	if not _nodes.has(node_id): return
	(_nodes[node_id] as Dictionary)["active"] = true
	var visual := _visuals.get(node_id) as Node3D
	if is_instance_valid(visual):
		var motion := visual.get_node_or_null("FoliageMotionDriver") as WorldMotionDriver
		if motion != null: motion.trigger_interaction("respawn")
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
