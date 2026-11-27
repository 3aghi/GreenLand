# STATUS: DONE
# Full pet stable: companion/mount collections, 3D preview, growth stats, feeding, skills and star fusion.
class_name PetsUI
extends Control

var client: GameClient
var _pet_grid: GridContainer
var _preview: ModelPreview
var _stats: VBoxContainer
var _detail_name: Label
var _level_label: Label
var _exp_bar: ProgressBar
var _stars_label: Label
var _hp_label: Label
var _attack_label: Label
var _defense_label: Label
var _magic_label: Label
var _care_label: Label
var _products_label: Label
var _name_edit: LineEdit
var _action_row: HBoxContainer
var _skill_row: HBoxContainer
var _merge_row: HBoxContainer
var _selected_id := ""
var _merge_first_id := ""
var _merge_second_id := ""
var _tab := "companion"
var _pet_ids: Array[String] = []

func _ready() -> void:
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var outer := VBoxContainer.new()
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outer.add_theme_constant_override("separation", 8)
	add_child(outer)
	var header := HBoxContainer.new()
	outer.add_child(header)
	var title := Label.new()
	title.text = Localization.tr_key("petui.title")
	title.add_theme_font_size_override("font_size", 22)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var tabs := HBoxContainer.new()
	outer.add_child(tabs)
	for entry in [["companion", "petui.companion"], ["mount", "petui.mount"], ["merge", "petui.merge"]]:
		var button := Button.new()
		button.text = Localization.tr_key(str(entry[1]))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_set_tab.bind(str(entry[0])))
		tabs.add_child(button)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	outer.add_child(body)
	var left_panel := VBoxContainer.new()
	left_panel.custom_minimum_size = Vector2(210, 0)
	left_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(left_panel)
	var list_title := Label.new()
	list_title.text = Localization.tr_key("petui.companion")
	list_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left_panel.add_child(list_title)
	var list_scroll := ScrollContainer.new()
	list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_panel.add_child(list_scroll)
	_pet_grid = GridContainer.new()
	_pet_grid.columns = 2
	_pet_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pet_grid.add_theme_constant_override("h_separation", 4)
	_pet_grid.add_theme_constant_override("v_separation", 4)
	list_scroll.add_child(_pet_grid)
	var centre := VBoxContainer.new()
	centre.custom_minimum_size = Vector2(230, 0)
	centre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	centre.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(centre)
	_preview = ModelPreview.new()
	_preview.custom_minimum_size = Vector2(220, 280)
	_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	centre.add_child(_preview)
	var command_row := HBoxContainer.new()
	centre.add_child(command_row)
	command_row.add_child(PanelKit.action_button(Localization.tr_key("petui.call"), _call_selected))
	command_row.add_child(PanelKit.action_button(Localization.tr_key("petui.stay"), _stay_selected))
	var right_scroll := ScrollContainer.new()
	right_scroll.custom_minimum_size = Vector2(270, 0)
	right_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(right_scroll)
	_stats = VBoxContainer.new()
	_stats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stats.add_theme_constant_override("separation", 5)
	right_scroll.add_child(_stats)
	_detail_name = Label.new()
	_detail_name.add_theme_font_size_override("font_size", 20)
	_detail_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stats.add_child(_detail_name)
	_level_label = Label.new()
	_stats.add_child(_level_label)
	_exp_bar = ProgressBar.new()
	_exp_bar.custom_minimum_size = Vector2(0, 14)
	_exp_bar.show_percentage = false
	_stats.add_child(_exp_bar)
	_stars_label = Label.new()
	_stats.add_child(_stars_label)
	_hp_label = Label.new()
	_attack_label = Label.new()
	_defense_label = Label.new()
	_magic_label = Label.new()
	_care_label = Label.new()
	_products_label = Label.new()
	for stat_label in [_hp_label, _attack_label, _defense_label, _magic_label, _care_label, _products_label]: _stats.add_child(stat_label)
	var rename_row := HBoxContainer.new()
	_stats.add_child(rename_row)
	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = Localization.tr_key("petui.name_hint")
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rename_row.add_child(_name_edit)
	rename_row.add_child(PanelKit.action_button(Localization.tr_key("petui.rename"), _rename_selected))
	_action_row = HBoxContainer.new()
	_stats.add_child(_action_row)
	_skill_row = HBoxContainer.new()
	_stats.add_child(_skill_row)
	_merge_row = HBoxContainer.new()
	_stats.add_child(_merge_row)
	outer.add_child(PanelKit.close_button(self))

func bind(p_client: GameClient) -> void:
	client = p_client
	if not client.event_received.is_connected(_on_event): client.event_received.connect(_on_event)
	refresh()

func _set_tab(value: String) -> void:
	_tab = value
	_merge_first_id = ""
	_merge_second_id = ""
	refresh()

func refresh() -> void:
	if _pet_grid == null or client == null: return
	PanelKit.clear(_pet_grid)
	_pet_ids.clear()
	for cid in client.mirror.creatures:
		var pet: Dictionary = client.mirror.creatures[cid]
		if not bool(pet.get("alive", true)) or not bool(pet.get("tamed", false)) or str(pet.get("owner", "")) != client.player_id: continue
		var role := str(pet.get("role", "companion"))
		if _tab == "companion" and role not in ["companion", "farm"]: continue
		if _tab == "mount" and role != "mount": continue
		_pet_ids.append(str(cid))
	_pet_ids.sort()
	if not _pet_ids.has(_selected_id): _selected_id = _pet_ids[0] if not _pet_ids.is_empty() else ""
	for cid in _pet_ids:
		var pet: Dictionary = client.mirror.creatures[cid]
		var def := Game.data.get_def("creatures", str(pet.get("type", "")))
		var pet_name := _display_name(pet, def)
		var level := int(pet.get("pet_level", 1))
		var star := int(pet.get("pet_star", 0))
		var tile := ItemTile.make("creature:" + str(pet.get("type", "")), pet_name, PlaceholderFactory.color_for(str(pet.get("type", "")), 0.4, 0.95).lightened(0.15), RarityStyle.color_of(Game.data, str(def.get("rarity", "uncommon"))), Localization.tr_key("ui.lv_star") % [level, star])
		tile.custom_minimum_size = Vector2(98, 96)
		tile.set_selected(cid == _selected_id or cid == _merge_first_id or cid == _merge_second_id)
		tile.pressed.connect(_select_pet.bind(cid))
		_pet_grid.add_child(tile)
	if _pet_ids.is_empty():
		var empty := Label.new()
		empty.text = Localization.tr_key("petui.empty")
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.custom_minimum_size = Vector2(220, 0)   # a 2-column grid would otherwise squeeze it to one letter per line
		_pet_grid.add_child(empty)
	_refresh_details()

func _display_name(pet: Dictionary, def: Dictionary) -> String:
	var custom_name := str(pet.get("pet_name", "")).strip_edges()
	if not custom_name.is_empty(): return custom_name
	return Localization.tr_key(str(def.get("name_key", pet.get("type", "creature"))))

func _refresh_details() -> void:
	if _stats == null: return
	var has_pet := not _selected_id.is_empty() and client.mirror.creatures.has(_selected_id)
	for control in [_detail_name, _level_label, _exp_bar, _stars_label, _hp_label, _attack_label, _defense_label, _magic_label, _care_label, _products_label, _name_edit, _action_row, _skill_row]:
		control.visible = has_pet
	PanelKit.clear(_action_row)
	PanelKit.clear(_skill_row)
	PanelKit.clear(_merge_row)
	if not has_pet:
		_detail_name.text = ""
		if _preview != null: _preview.clear_model()
		if _tab == "merge": _build_merge_controls()
		return
	var pet: Dictionary = client.mirror.creatures[_selected_id]
	var def := Game.data.get_def("creatures", str(pet.get("type", "")))
	var cfg := Game.data.get_def("progression", "pets")
	var level := int(pet.get("pet_level", 1))
	var max_level := int(cfg.get("max_level", 10))
	var xp := int(pet.get("pet_xp", 0))
	var per_level := maxi(1, int(cfg.get("xp_per_level", 40)))
	var star := int(pet.get("pet_star", 0))
	_detail_name.text = _display_name(pet, def)
	var exp_text := "%d / %d" % [xp % per_level, per_level] if level < max_level else "MAX"
	_level_label.text = "%s: %s    %s: %d" % [Localization.tr_key("petui.exp"), exp_text, Localization.tr_key("petui.max_level"), max_level]
	_exp_bar.max_value = per_level
	_exp_bar.value = xp % per_level if level < max_level else per_level
	_stars_label.text = "%s: %s" % [Localization.tr_key("petui.stars"), "◆".repeat(star) + "◇".repeat(5 - star)]
	var hp_factor := (1.0 + 0.10 * float(level - 1)) * (1.0 + 0.12 * float(star))
	var attack_factor := (1.0 + 0.12 * float(level - 1)) * (1.0 + 0.10 * float(star))
	var defense_factor := 1.0 + 0.08 * float(star)
	var magic_factor := 0.0
	_hp_label.text = "%s: %.3f" % [Localization.tr_key("petui.hp_factor"), hp_factor]
	_attack_label.text = "%s: %.3f" % [Localization.tr_key("petui.attack_factor"), attack_factor]
	_defense_label.text = "%s: %.3f" % [Localization.tr_key("petui.defense_factor"), defense_factor]
	_magic_label.text = "%s: %.3f" % [Localization.tr_key("petui.magic_factor"), magic_factor]
	_care_label.text = "%s  •  %s: %d%%  |  %s: %d%%  |  %s: %d%%" % [Localization.tr_key("petui.care"), Localization.tr_key("petui.hunger"), int(pet.get("pet_hunger", 100)), Localization.tr_key("petui.happiness"), int(pet.get("pet_happiness", 100)), Localization.tr_key("petui.stamina"), int(pet.get("pet_stamina", 100))]
	var stored_products: Dictionary = pet.get("pet_products", {})
	var product_parts: PackedStringArray = []
	for product_id in stored_products:
		product_parts.append("%s ×%d" % [Localization.tr_key("item." + str(product_id)), int(stored_products[product_id])])
	_products_label.text = Localization.tr_key("petui.stored") + ": " + (", ".join(product_parts) if not product_parts.is_empty() else Localization.tr_key("petui.none"))
	_name_edit.text = str(pet.get("pet_name", ""))
	if _preview != null: _preview.show_creature(str(pet.get("type", "")))
	_build_actions(pet)
	_build_skills(pet)
	if _tab == "merge": _build_merge_controls()

func _build_actions(pet: Dictionary) -> void:
	var role := str(pet.get("role", "companion"))
	if role == "mount":
		var player: Dictionary = client.mirror.players.get(client.player_id, {})
		var is_mounted := str(player.get("mount_id", "")) == _selected_id
		_action_row.add_child(PanelKit.action_button(Localization.tr_key("petui.dismount") if is_mounted else Localization.tr_key("petui.ride"), _ride_selected))
	else:
		_action_row.add_child(PanelKit.action_button(Localization.tr_key("petui.call"), _call_selected))
		_action_row.add_child(PanelKit.action_button(Localization.tr_key("petui.stay"), _stay_selected))
	_action_row.add_child(PanelKit.action_button(Localization.tr_key("petui.feed"), _feed_selected))
	if role == "farm":
		_action_row.add_child(PanelKit.action_button(Localization.tr_key("petui.collect"), _collect_products))
	_action_row.add_child(PanelKit.action_button(Localization.tr_key("petui.release"), _confirm_release))

func _build_skills(pet: Dictionary) -> void:
	if str(pet.get("role", "")) != "companion": return
	var star := int(pet.get("pet_star", 0))
	_skill_row.add_child(PanelKit.action_button(Localization.tr_key("petui.pounce"), _use_skill.bind("pounce"), star >= 1))
	_skill_row.add_child(PanelKit.action_button(Localization.tr_key("petui.mend"), _use_skill.bind("mend"), star >= 2))

func _build_merge_controls() -> void:
	var hint := Label.new()
	hint.text = Localization.tr_key("petui.merge_hint")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_merge_row.add_child(hint)
	var status := Label.new()
	if _merge_first_id.is_empty(): status.text = Localization.tr_key("petui.select_first")
	elif _merge_second_id.is_empty(): status.text = Localization.tr_key("petui.select_second")
	else: status.text = "%s + %s" % [_merge_first_id, _merge_second_id]
	_merge_row.add_child(status)
	var valid := _merge_pair_valid()
	_merge_row.add_child(PanelKit.action_button(Localization.tr_key("petui.merge_action"), _merge_selected, valid))
	var both := not _merge_first_id.is_empty() and not _merge_second_id.is_empty()
	_merge_row.add_child(PanelKit.action_button(Localization.tr_key("petui.evolve_action"), _evolve_selected, both and not valid))

func _merge_pair_valid() -> bool:
	if _merge_first_id.is_empty() or _merge_second_id.is_empty(): return false
	if not client.mirror.creatures.has(_merge_first_id) or not client.mirror.creatures.has(_merge_second_id): return false
	var a: Dictionary = client.mirror.creatures[_merge_first_id]
	var b: Dictionary = client.mirror.creatures[_merge_second_id]
	return str(a.get("type", "")) == str(b.get("type", "")) and int(a.get("pet_star", 0)) == int(b.get("pet_star", 0)) and int(a.get("pet_star", 0)) < 5 and str(a.get("role", "")) == str(b.get("role", ""))

func _select_pet(cid: String) -> void:
	_selected_id = cid
	if _tab == "merge":
		if _merge_first_id.is_empty() or _merge_first_id == cid:
			_merge_first_id = cid
			_merge_second_id = ""
		elif _merge_second_id.is_empty():
			_merge_second_id = cid
		else:
			_merge_first_id = cid
			_merge_second_id = ""
	refresh()

func _call_selected() -> void:
	if _selected_id.is_empty(): return
	client.send_command({"type": Ids.CMD_PET_COMMAND, "creature_id": _selected_id, "command": "follow"})

func _stay_selected() -> void:
	if _selected_id.is_empty(): return
	client.send_command({"type": Ids.CMD_PET_COMMAND, "creature_id": _selected_id, "command": "stay"})

func _ride_selected() -> void:
	if _selected_id.is_empty(): return
	var player: Dictionary = client.mirror.players.get(client.player_id, {})
	if str(player.get("mount_id", "")) == _selected_id:
		client.send_command({"type": Ids.CMD_DISMOUNT})
	else:
		client.send_command({"type": Ids.CMD_MOUNT, "creature_id": _selected_id})

func _feed_selected() -> void:
	if _selected_id.is_empty(): return
	var pet: Dictionary = client.mirror.creatures.get(_selected_id, {})
	var def := Game.data.get_def("creatures", str(pet.get("type", "")))
	var foods: Array = def.get("taming", {}).get("foods", [])
	var inv: Dictionary = client.mirror.players.get(client.player_id, {}).get("inv", {})
	var chosen := ""
	for food in foods:
		if int(inv.get(str(food), 0)) > 0:
			chosen = str(food)
			break
	if chosen.is_empty():
		for item_id in inv:
			var item := Game.data.get_def("items", str(item_id))
			if str(item.get("category", "")) == "food" and int(inv[item_id]) > 0:
				chosen = str(item_id)
				break
	if chosen.is_empty():
		EventBus.toast_requested.emit("petui.no_food", [])
		return
	client.send_command({"type": "petui_feed", "creature_id": _selected_id, "item_id": chosen})

func _collect_products() -> void:
	if _selected_id.is_empty(): return
	client.send_command({"type": "petui_collect_products", "creature_id": _selected_id})

func _use_skill(skill_id: String) -> void:
	if _selected_id.is_empty(): return
	var target_id := ""
	var target: Dictionary = client.mirror.flags.get("current_target", {})
	if str(target.get("kind", "")) == "creature": target_id = str(target.get("id", ""))
	client.send_command({"type": "petui_skill", "creature_id": _selected_id, "skill_id": skill_id, "target_id": target_id})

func _rename_selected() -> void:
	if _selected_id.is_empty(): return
	client.send_command({"type": "petui_rename", "creature_id": _selected_id, "name": _name_edit.text})

func _confirm_release() -> void:
	if _selected_id.is_empty(): return
	var dialog := ConfirmationDialog.new()
	var release_id := _selected_id
	dialog.dialog_text = Localization.tr_key("petui.confirm_release")
	add_child(dialog)
	dialog.confirmed.connect(func(): client.send_command({"type": "petui_release", "creature_id": release_id}))
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()

func _merge_selected() -> void:
	if not _merge_pair_valid(): return
	var target_id := _merge_first_id
	var sacrifice_id := _merge_second_id
	var dialog := ConfirmationDialog.new()
	dialog.dialog_text = Localization.tr_key("petui.confirm_merge")
	add_child(dialog)
	dialog.confirmed.connect(func(): client.send_command({"type": "petui_merge", "target_id": target_id, "sacrifice_id": sacrifice_id}))
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()

## Family evolution (wolf -> werewolf ... -> maiden): the first selected pet evolves, the second is consumed.
func _evolve_selected() -> void:
	if _merge_first_id.is_empty() or _merge_second_id.is_empty(): return
	var target_id := _merge_first_id
	var partner_id := _merge_second_id
	var dialog := ConfirmationDialog.new()
	dialog.dialog_text = Localization.tr_key("petui.confirm_evolve")
	add_child(dialog)
	dialog.confirmed.connect(func(): client.send_command({"type": "pet_evolve", "target_id": target_id, "partner_id": partner_id}))
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()

func _on_event(ev: Dictionary) -> void:
	var event_type := str(ev.get("type", ""))
	if event_type == "petui_updated" and str(ev.get("player", "")) != client.player_id: return
	if event_type in ["petui_updated", Ids.EVT_CREATURE_SPAWNED, Ids.EVT_CREATURE_TAMED, Ids.EVT_CREATURE_DIED, Ids.EVT_PET_LEVEL, Ids.EVT_INVENTORY, Ids.EVT_MOUNTED, Ids.EVT_DISMOUNTED]:
		refresh()

func _exit_tree() -> void:
	if client != null and client.event_received.is_connected(_on_event): client.event_received.disconnect(_on_event)
