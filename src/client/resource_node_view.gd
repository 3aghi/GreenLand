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
	visual.position.y = -_ground_sink(visual, world_pos)
	add_child(visual)
	_nodes[node_id] = {"type": node_type, "position": world_pos, "yaw": yaw, "active": true}
	_visuals[node_id] = visual
	var height := 4.8 if ("tree" in node_type or "pine" in node_type) else 1.8
	WorldLod.attach(self, "node", node_type, height)

## Wide rocks/veins stood on one sampled height, so on a slope their downhill edge hung in the air. Sink the model to the
## lowest ground point under its footprint (never more than half its height, so it does not vanish).
func _ground_sink(visual: Node3D, world_pos: Vector3) -> float:
	var box: Variant = null
	for mi in visual.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null: continue
		var b: AABB = _local_to(visual, m) * m.mesh.get_aabb()
		box = b if box == null else (box as AABB).merge(b)
	if box == null: return 0.0
	var bb: AABB = box
	var radius := minf(maxf(bb.size.x, bb.size.z) * 0.4, 2.2)
	if radius < 0.45: return 0.0
	var ws := _world_seed()
	if ws == 0: return 0.0
	var low := world_pos.y
	for k in 8:
		var a := TAU * float(k) / 8.0
		low = minf(low, TerrainSampler.height_at(ws, world_pos.x + cos(a) * radius, world_pos.z + sin(a) * radius))
	return clampf(world_pos.y - low, 0.0, bb.size.y * 0.5)

static func _local_to(root: Node3D, node: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != root:
		if cur is Node3D: t = (cur as Node3D).transform * t
		cur = cur.get_parent()
	return t

func _world_seed() -> int:
	var tree := get_tree()
	if tree == null or tree.root == null: return 0
	var g := tree.root.get_node_or_null("Game")
	if g == null or g.get("client") == null: return 0
	var cl: Object = g.get("client")
	var mirror: Object = cl.get("mirror")
	return int(mirror.get("world_seed")) if mirror != null else 0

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
