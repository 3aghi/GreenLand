# STATUS: DONE
# PHASE: 6
# DEPENDS: client/interaction_finder.gd, ui/round_button.gd
# SPEC: Right-hand action cluster (bottom-right), laid out like a typical mobile action RPG:
#   big attack/context button, interact button, pet-wheel button, jump, sprint, mount and camera buttons.
#   Sends only client commands; the simulation validates them.
# BUTTONS: attack (sword; context: attack / gather / drink), interact (burst icon), pets (beast wheel),
#   jump (wing), sprint (chevrons, toggle), mount (horseshoe), camera (eye).
class_name ActionButtonsUI
extends Control

var client: GameClient
var finder: InteractionFinder
var attack_button: RoundButton
var interact_button: RoundButton
var pets_button: RoundButton
var jump_button: RoundButton
var sprint_button: RoundButton
var mount_button: RoundButton
var camera_button: RoundButton
var pickup_button: RoundButton      # shows next to your own parked boat / car / airship: fold it back into its kit
var _pickup_id := ""
var skill_a: RoundButton
var skill_b: RoundButton
var _target: Dictionary = {}
var _hint: Label   # creature inspector: name + favourite foods of tameable animals
const CHARGE_S := 0.9          # hold the attack button this long with a chargeable weapon for the heavy / drawn attack
var _charge_from_ms := -1      # tick (ms) when the current hold began, -1 = not charging
var _charged_pending := false  # the release that follows sends a charged attack
## Ability ids bound to skill buttons A and B (changed in the Skills panel; session only - TODO persist in SettingsStore).
static var slots: Array = ["power_strike", "dash"]
var _ready_at_ms: Dictionary = {}   # ability_id -> Time ticks (ms) when usable again (local estimate)

func _ready() -> void:
	add_to_group("hud_action_buttons")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var saved_slots: Variant = SettingsStore.get_value("hud", "skill_slots", ["power_strike", "dash"])
	if saved_slots is Array and saved_slots.size() == 2:
		slots = saved_slots.duplicate()
	_build()
	EventBus.target_changed.connect(_on_target_changed)

func bind(p_client: GameClient, p_finder: InteractionFinder = null) -> void:
	client = p_client
	if p_finder != null: finder = p_finder

func _make(kind: String, radius: float, anchor_offset: Vector2, action_style: bool = true) -> RoundButton:
	var b := RoundButton.new()
	b.kind = kind
	b.radius = radius
	if action_style:
		b.fill = UiKit.GREEN_ACTION
		b.ring = UiKit.GREEN_RING
	UiKit.place(b, Vector2(1.0, 1.0), anchor_offset, Vector2.ONE * radius * 2.0)
	add_child(b)
	return b

func _build() -> void:
	_hint = Label.new()
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.add_theme_font_size_override("font_size", 18)
	_hint.add_theme_color_override("font_color", Color(1, 0.95, 0.75))
	_hint.add_theme_constant_override("outline_size", 6)
	_hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	UiKit.place(_hint, Vector2(1.0, 1.0), Vector2(-470.0, -300.0), Vector2(440.0, 64.0))
	add_child(_hint)
	attack_button = _make("sword", 74.0, Vector2(-150.0, -128.0))
	attack_button.icon_scale = 0.62
	attack_button.hold_interval = 0.6
	attack_button.pressed.connect(_on_main_action)
	attack_button.held.connect(_on_main_action)
	attack_button.press_started.connect(_on_attack_down)
	attack_button.press_ended.connect(_on_attack_up)
	interact_button = _make("burst", 50.0, Vector2(-130.0, -268.0))
	interact_button.pressed.connect(_on_interact)
	pets_button = _make("beasts", 52.0, Vector2(-330.0, -252.0))
	pets_button.pressed.connect(func(): EventBus.ui_panel_requested.emit("pets"))
	jump_button = _make("jump", 36.0, Vector2(-48.0, -330.0))
	jump_button.fill = Color(0.10, 0.20, 0.30, 0.65)
	jump_button.ring = Color(0.75, 0.9, 1.0, 0.85)
	jump_button.pressed.connect(func(): EventBus.hud_action.emit("jump"))
	sprint_button = _make("chevrons", 32.0, Vector2(-50.0, -212.0))
	sprint_button.fill = Color(0.10, 0.20, 0.30, 0.65)
	sprint_button.ring = Color(0.75, 0.9, 1.0, 0.85)
	sprint_button.pressed.connect(func(): EventBus.hud_action.emit("sprint_toggle"))
	mount_button = _make("horseshoe", 44.0, Vector2(-232.0, -330.0), false)
	mount_button.fill = Color(0.30, 0.30, 0.34, 0.60)
	mount_button.ring = Color(0.85, 0.85, 0.9, 0.7)
	mount_button.pressed.connect(_on_mount)
	pickup_button = _make("drop", 40.0, Vector2(-232.0, -432.0), false)
	pickup_button.fill = Color(0.20, 0.32, 0.40, 0.75)
	pickup_button.ring = Color(0.7, 0.95, 1.0, 0.9)
	pickup_button.visible = false
	pickup_button.pressed.connect(func(): client.send_command({"type": Ids.CMD_VESSEL_PICKUP, "structure_id": _pickup_id}))
	camera_button = _make("eye", 22.0, Vector2(-318.0, -396.0), false)
	camera_button.fill = Color(0.30, 0.30, 0.34, 0.50)
	camera_button.ring = Color(0.85, 0.85, 0.9, 0.6)
	camera_button.pressed.connect(func(): EventBus.hud_action.emit("camera_cycle"))
	skill_a = _make("sword", 30.0, Vector2(-268.0, -110.0))
	skill_a.pressed.connect(_on_skill.bind(0))
	skill_b = _make("wing", 30.0, Vector2(-232.0, -208.0))
	skill_b.pressed.connect(_on_skill.bind(1))
	var skills_button := _make("star", 20.0, Vector2(-332.0, -110.0), false)
	skills_button.fill = Color(0.30, 0.30, 0.34, 0.55)
	skills_button.ring = Color(0.85, 0.85, 0.9, 0.7)
	skills_button.pressed.connect(func(): EventBus.ui_panel_requested.emit("skills"))
	_refresh_skill_icons()

func _refresh_skill_icons() -> void:
	if Game.data == null: return
	for i in 2:
		var b: RoundButton = skill_a if i == 0 else skill_b
		var def: Dictionary = Game.data.get_def("abilities", str(slots[i]))
		b.kind = str(def.get("icon", "burst"))
		b.queue_redraw()

## The pick-up button appears only on foot, next to your own empty vessel.
func _update_pickup() -> void:
	_pickup_id = ""
	if client != null and client.connected:
		var me: Dictionary = client.mirror.players.get(client.player_id, {})
		if str(me.get("vessel_id", "")).is_empty() and str(me.get("on_vessel", "")).is_empty():
			var pos: Vector3 = me.get("pos", Vector3.ZERO)
			for sid in client.mirror.structures:
				var st: Dictionary = client.mirror.structures[sid]
				if str(st.get("owner", "")) != client.player_id or not VesselDeck.is_vessel(Game.data, st): continue
				var sp: Vector3 = st.get("pos", Vector3.ZERO)
				if Vector2(sp.x - pos.x, sp.z - pos.z).length() <= Rules.INTERACT_REACH + float(VesselDeck.def_of(Game.data, st).get("radius", 2.0)):
					_pickup_id = str(sid)
					break
	if pickup_button != null: pickup_button.visible = not _pickup_id.is_empty()

func _process(_delta: float) -> void:
	if Engine.get_process_frames() % 15 == 0: _update_pickup()
	if _charge_from_ms >= 0 and attack_button != null:
		attack_button.progress = clampf(float(Time.get_ticks_msec() - _charge_from_ms) / 1000.0 / CHARGE_S, 0.0, 1.0)
		attack_button.progress_color = Color(1.0, 0.8, 0.3, 0.95) if attack_button.progress >= 1.0 else Color(0.6, 0.9, 1.0, 0.8)
		attack_button.queue_redraw()
	if skill_a == null or Game.data == null: return
	var now := Time.get_ticks_msec()
	for i in 2:
		var b: RoundButton = skill_a if i == 0 else skill_b
		var id := str(slots[i])
		var left_ms := int(_ready_at_ms.get(id, 0)) - now
		var total_ms := maxf(1.0, float(Game.data.get_def("abilities", id).get("cooldown_s", 5.0)) * 1000.0)
		var cd := clampf(float(left_ms) / total_ms, 0.0, 1.0)
		if absf(b.cooldown - cd) > 0.01 or (cd == 0.0 and b.cooldown != 0.0):
			b.cooldown = cd
			b.queue_redraw()

func _on_skill(index: int) -> void:
	if client == null or not client.connected: return
	var id := str(slots[index])
	var def: Dictionary = Game.data.get_def("abilities", id)
	var me: Dictionary = client.mirror.players.get(client.player_id, {})
	if int(me.get("level", 1)) < int(def.get("unlock_level", 1)):
		EventBus.toast_requested.emit("ui.ability_locked", [int(def.get("unlock_level", 1))])
		return
	if Time.get_ticks_msec() < int(_ready_at_ms.get(id, 0)):
		EventBus.toast_requested.emit("ui.ability_cooldown", [])
		return
	var cmd := {"type": Ids.CMD_USE_ABILITY, "ability_id": id}
	if str(_target.get("kind", "")) == "creature": cmd["target_id"] = str(_target.get("id", ""))
	client.send_command(cmd)
	if str(def.get("kind", "")) in ["strike", "aoe"]: EventBus.hud_action.emit("swing")
	# Optimistic local cooldown; the server stays authoritative and rejects early re-use.
	_ready_at_ms[id] = Time.get_ticks_msec() + int(float(def.get("cooldown_s", 5.0)) * 1000.0)

func on_slots_changed() -> void:
	SettingsStore.set_value("hud", "skill_slots", slots.duplicate())
	_refresh_skill_icons()

func set_sprint_active(active: bool) -> void:
	if sprint_button != null:
		sprint_button.selected = active
		sprint_button.queue_redraw()

## Pure helper (unit-tested): the inspector line for a creature target, or "" when there is nothing useful to say.
static func creature_hint(data: GameData, creature_type: String, tamed: bool, stunned: bool) -> String:
	var def := data.get_def("creatures", creature_type)
	if def.is_empty() or not bool(def.get("tameable", false)) or tamed: return ""
	var foods: Array = []
	for f in (def.get("taming", {}) as Dictionary).get("foods", []):
		foods.append(Localization.tr_key(str(data.get_def("items", str(f)).get("name_key", f))))
	var line := "%s — %s: %s" % [Localization.tr_key(str(def.get("name_key", creature_type))), Localization.tr_key("ui.target.likes"), ", ".join(foods)]
	if bool((def.get("taming", {}) as Dictionary).get("requires_stun", false)) and not stunned: line += "\n" + Localization.tr_key("ui.target.stun_first")
	return line

func _on_target_changed(target: Dictionary) -> void:
	_target = target.duplicate(true)
	if _hint != null:
		_hint.text = ""
		if str(target.get("kind", "")) == "creature" and client != null and Game.data != null:
			var cr: Dictionary = client.mirror.creatures.get(str(target.get("id", "")), {})
			_hint.text = creature_hint(Game.data, str(target.get("type", "")), bool(cr.get("tamed", false)), bool(cr.get("stunned", false)))
	if attack_button == null: return
	# Combat stays on the sword button; gathering uses the contextual hand button.
	attack_button.kind = "sword"
	var action := str(target.get("action", ""))
	match action:
		"gather", "feed", "interact", "loot": interact_button.kind = "hand"
		"drink": interact_button.kind = "drop"
		_: interact_button.kind = "burst"
	interact_button.selected = action in ["gather", "feed", "interact", "drink", "loot"]
	interact_button.modulate = Color.WHITE if interact_button.selected else Color(1, 1, 1, 0.78)
	attack_button.queue_redraw()
	interact_button.queue_redraw()

## Weapons with charge_mult (greatswords, scythes, bows) charge while the button is held instead of auto-repeating.
func _equipped_charge_mult() -> float:
	var me: Dictionary = client.mirror.players.get(client.player_id, {}) if client != null else {}
	return float(Game.data.get_def("items", str(me.get("equip", {}).get("weapon", ""))).get("charge_mult", 0.0))

func _on_attack_down() -> void:
	var chargeable := _equipped_charge_mult() > 1.0
	attack_button.hold_interval = 0.0 if chargeable else 0.6
	_charge_from_ms = Time.get_ticks_msec() if chargeable else -1
	_charged_pending = false

func _on_attack_up() -> void:
	_charged_pending = _charge_from_ms >= 0 and float(Time.get_ticks_msec() - _charge_from_ms) / 1000.0 >= CHARGE_S
	_charge_from_ms = -1
	attack_button.progress = -1.0
	attack_button.queue_redraw()

func _on_main_action() -> void:
	var charged := _charged_pending
	_charged_pending = false
	if client == null or not client.connected: return
	var me_v: Dictionary = client.mirror.players.get(client.player_id, {})
	if str(me_v.get("vehicle", "")) == "vessel":
		var vst: Dictionary = client.mirror.structures.get(str(me_v.get("vessel_id", "")), {})
		if int(Game.data.get_def("buildings", str(vst.get("building_id", ""))).get("vessel", {}).get("cannons", 0)) > 0:
			client.send_command({"type": Ids.CMD_VESSEL_FIRE})
			return
	var action := str(_target.get("action", ""))
	if action in ["attack", "attack_player"]: EventBus.hud_action.emit("swing")
	match action:
		"attack":
			var cmd := {"type": Ids.CMD_ATTACK, "target_id": str(_target.get("id", ""))}
			if charged: cmd["charged"] = true
			client.send_command(cmd)
		"attack_player": client.send_command({"type": Ids.CMD_ATTACK_PLAYER, "target_player": str(_target.get("id", ""))})
		_:
			EventBus.hud_action.emit("swing")

func _on_interact() -> void:
	if client == null or not client.connected: return
	match str(_target.get("action", "")):
		"interact": client.send_command({"type": Ids.CMD_INTERACT, "structure_id": str(_target.get("id", ""))})
		"drink": client.send_command({"type": Ids.CMD_DRINK_WATER})
		"gather": _send_gather()
		"loot":
			if str(_target.get("type", "")) == "bag": client.send_command({"type": Ids.CMD_RECOVER_DEATH_BAG, "bag_id": str(_target.get("id", ""))})
			else: client.send_command({"type": Ids.CMD_TAKE_LOOT, "pile_id": str(_target.get("id", ""))})
		"feed": _feed_target()
		_: EventBus.toast_requested.emit("ui.nothing_to_interact", [])

func _send_gather() -> void:
	if client == null or not client.connected: return
	EventBus.hud_action.emit("gather")
	client.send_command({"type": Ids.CMD_GATHER, "node_id": str(_target.get("id", ""))})

func _on_mount() -> void:
	if client == null or not client.connected: return
	var me: Dictionary = client.mirror.players.get(client.player_id, {})
	if not str(me.get("mount_id", "")).is_empty():
		client.send_command({"type": Ids.CMD_DISMOUNT})
		return
	var pos: Vector3 = me.get("pos", Vector3.ZERO)
	var best := ""
	var best_d := 6.0
	for cid in client.mirror.creatures:
		var cr: Dictionary = client.mirror.creatures[cid]
		if not bool(cr.get("tamed", false)) or str(cr.get("owner", "")) != client.player_id: continue
		var d := Vector2((cr.get("pos", Vector3.ZERO) as Vector3).x - pos.x, (cr.get("pos", Vector3.ZERO) as Vector3).z - pos.z).length()
		if d < best_d:
			best_d = d
			best = str(cid)
	if best.is_empty():
		EventBus.toast_requested.emit("ui.no_mount_nearby", [])
	else:
		client.send_command({"type": Ids.CMD_MOUNT, "creature_id": best})

func _exit_tree() -> void:
	if EventBus.target_changed.is_connected(_on_target_changed): EventBus.target_changed.disconnect(_on_target_changed)

## Feed the stunned creature in front of us with the best food we carry (favourite first).
func _feed_target() -> void:
	var creature_id := str(_target.get("id", ""))
	var creature: Dictionary = client.mirror.creatures.get(creature_id, {})
	var cdef := Game.data.get_def("creatures", str(creature.get("type", "")))
	var me: Dictionary = client.mirror.players.get(client.player_id, {})
	var inv: Dictionary = me.get("inv", {})
	if float(creature.get("tame_progress", 0.0)) >= 1.0:
		var role := str(cdef.get("taming", {}).get("role", "companion"))
		var capture_item := "saddle" if role == "mount" else ("petui_collar" if role == "farm" else "petui_snare")
		if int(inv.get(capture_item, 0)) > 0:
			client.send_command({"type": "petui_capture", "creature_id": creature_id})
		else:
			EventBus.toast_requested.emit("petui.need_capture_tool", [Localization.tr_key(str(Game.data.get_def("items", capture_item).get("name_key", capture_item)))])
		return
	var foods: Array = cdef.get("taming", {}).get("foods", [])
	for food in foods:
		if int(inv.get(str(food), 0)) > 0:
			client.send_command({"type": Ids.CMD_TAME_FEED, "creature_id": creature_id, "item_id": str(food)})
			return
	var names: Array = []
	for food in foods: names.append(Localization.tr_key("item.%s" % str(food)))
	EventBus.toast_requested.emit("ui.need_food", [", ".join(names)])
