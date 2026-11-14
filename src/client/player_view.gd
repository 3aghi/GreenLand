# STATUS: DONE
# PHASE: 1
# DEPENDS: client/placeholder_factory.gd, client/animation_driver.gd
# SPEC: Visual player avatar with name tag, equipment sockets, animation and smoothed remote movement.
class_name PlayerView
extends Node3D

const REMOTE_SMOOTH := 12.0
var player_id := ""
var display_name := ""
var avatar: Node3D
var name_tag: Label3D
var equipment_points: Dictionary = {}
var animation := AnimationDriver.new()
var _target_position := Vector3.ZERO
var _target_yaw := 0.0
var _has_target := false

func setup(p_id: String, p_name: String = "", gender: String = "male", outfit_id: String = "starter") -> void:
	player_id = p_id
	display_name = p_name if not p_name.is_empty() else p_id
	if avatar != null:
		avatar.queue_free()
	avatar = PlaceholderFactory.make_player(p_id, gender, outfit_id)
	add_child(avatar)
	animation.bind(PlaceholderFactory.parts_of(avatar))
	_create_name_tag()
	_create_equipment_points()

func set_display_name(value: String) -> void:
	display_name = value
	if is_instance_valid(name_tag):
		name_tag.text = value

## Utopia-style nametag: white in safe zone, green peace, red chaos.
func set_name_style(in_safe_zone: bool, pvp_on: bool) -> void:
	if not is_instance_valid(name_tag):
		return
	if in_safe_zone:
		name_tag.modulate = Color(1.0, 1.0, 1.0)
	elif pvp_on:
		name_tag.modulate = Color(1.0, 0.35, 0.3)
	else:
		name_tag.modulate = Color(0.55, 1.0, 0.65)

func set_remote_target(pos: Vector3, yaw: float) -> void:
	_target_position = pos
	_target_yaw = yaw
	_has_target = true

func set_motion(moving: bool, speed: float = 1.0) -> void:
	if not moving:
		animation.set_state("idle", 0.0)
	elif speed > 1.35:
		animation.set_state("run", speed)
	else:
		animation.set_state("walk", speed)

func set_action(action: String) -> void:
	# Map generic actions to richer one-shots when possible
	var a := action
	if a == "swing":
		a = "attack"
	animation.set_state(a, 1.0)

## Used by the controller to pick chop/mine vs generic attack.
func held_tool_kind() -> String:
	var id := _held_item.to_lower()
	if id.ends_with("pickaxe") or "pickaxe" in id:
		return "pickaxe"
	if id.ends_with("axe") or "axe" in id:
		return "axe"
	if "bow" in id or "crossbow" in id:
		return "bow"
	if id.ends_with("sword") or "sword" in id:
		return "sword"
	return ""

var _equip: Dictionary = {}
var _held_slot := "weapon"
var _held_item := ""
var _held_node: Node3D = null
var _held_timer := 0.0

## Remember the equipped items (slot -> item id) and refresh the 3D item in the right hand.
func set_equipment(equip: Dictionary, data: GameData) -> void:
	_equip = equip.duplicate()
	_refresh_held(data)

## Switch which equipped item is shown in hand: "weapon" or "tool". Reverts to the weapon after 4 s.
func show_held(slot: String, data: GameData) -> void:
	_held_slot = slot
	_held_timer = 4.0
	_refresh_held(data)

func _refresh_held(data: GameData) -> void:
	var item_id := str(_equip.get(_held_slot, ""))
	if item_id.is_empty(): item_id = str(_equip.get("weapon" if _held_slot == "tool" else "tool", ""))
	if item_id == _held_item and is_instance_valid(_held_node): return
	_held_item = item_id
	if is_instance_valid(_held_node): _held_node.queue_free()
	_held_node = null
	var parts: Dictionary = PlaceholderFactory.parts_of(avatar)
	var arm := parts.get("arm_r") as Node3D
	if arm == null or item_id.is_empty() or data == null: return
	var model := HeldItemBuilder.build(item_id, data.get_def("items", item_id))
	if model == null: return
	# Hand sits at the bottom of the arm pivot; tilt so the blade points forward-up.
	model.position = Vector3(0, -0.62, -0.02)
	model.rotation = Vector3(-1.25, 0, 0)
	arm.add_child(model)
	_held_node = model

func attach_equipment(slot: String, visual: Node3D) -> void:
	if not equipment_points.has(slot) or visual == null:
		return
	var socket := equipment_points[slot] as Node3D
	for child in socket.get_children():
		child.queue_free()
	socket.add_child(visual)

func _process(delta: float) -> void:
	animation.update(delta)
	if _held_timer > 0.0:
		_held_timer -= delta
		if _held_timer <= 0.0 and _held_slot != "weapon":
			_held_slot = "weapon"
			_refresh_held(Game.data)
	if _has_target:
		var weight := 1.0 - exp(-REMOTE_SMOOTH * delta)
		global_position = global_position.lerp(_target_position, weight)
		rotation.y = lerp_angle(rotation.y, _target_yaw, weight)

func _create_name_tag() -> void:
	name_tag = Label3D.new()
	name_tag.name = "NameTag"
	name_tag.text = display_name
	name_tag.position = Vector3(0, 2.25, 0)
	name_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_tag.font_size = 30
	name_tag.outline_size = 6
	add_child(name_tag)

func _create_equipment_points() -> void:
	for slot in ["head", "back", "hand_r", "hand_l"]:
		var socket := Node3D.new()
		socket.name = "Equipment_" + slot
		match slot:
			"head": socket.position = Vector3(0, 2.0, 0)
			"back": socket.position = Vector3(0, 1.2, 0.25)
			"hand_r": socket.position = Vector3(0.48, 1.25, 0)
			"hand_l": socket.position = Vector3(-0.48, 1.25, 0)
		add_child(socket)
		equipment_points[slot] = socket
