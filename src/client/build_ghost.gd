# STATUS: DONE
# PHASE: 1
# DEPENDS: sim/building_rules.gd
# SPEC: Snapped placement preview with validity tint, rotation and authoritative confirmation.
class_name BuildGhost
extends Node3D

var client: GameClient
var building_id := "campfire"
var preview: Node3D
var valid := false
var rotation_y := 0.0
var _material: StandardMaterial3D

func _ready() -> void:
	preview = AssetCatalog.make_visual("structure", building_id)
	add_child(preview)
	_material = StandardMaterial3D.new()
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.albedo_color = Color(0.2, 1.0, 0.35, 0.48)
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_apply_preview_material(preview)

func bind(p_client: GameClient) -> void:
	client = p_client

func set_building(value: String) -> void:
	building_id = value
	if preview != null:
		preview.queue_free()
	preview = AssetCatalog.make_visual("structure", building_id)
	add_child(preview)
	_apply_preview_material(preview)

func rotate_piece(step: float = PI * 0.5) -> void:
	rotation_y = wrapf(rotation_y + step, 0.0, TAU)

func update_preview(pos: Vector3) -> void:
	if client == null: return
	var snapped := BuildingRules.snap(client.mirror, Game.data, building_id, pos, rotation_y)
	global_position = snapped.pos
	rotation.y = float(snapped.yaw)
	var player: Dictionary = client.mirror.players.get(client.player_id, {})
	var player_pos: Vector3 = player.get("pos", Vector3.ZERO)
	var in_reach := Vector2(player_pos.x - pos.x, player_pos.z - pos.z).length() <= Rules.BUILD_REACH
	var result := BuildingRules.can_place(client.mirror, Game.data, building_id, global_position, rotation.y)
	valid = in_reach and bool(result.get("ok", false))
	_material.albedo_color = Color(0.2, 1.0, 0.35, 0.48) if valid else Color(1.0, 0.15, 0.12, 0.48)

func confirm() -> bool:
	if not valid or client == null or not client.connected: return false
	client.send_command({"type": Ids.CMD_PLACE_STRUCTURE, "building_id": building_id, "pos": global_position, "yaw": rotation.y})
	return true

func _apply_preview_material(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).material_override = _material
	for child in node.get_children(): _apply_preview_material(child)
