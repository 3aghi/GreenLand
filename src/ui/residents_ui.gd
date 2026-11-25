# STATUS: PARTIAL
# NOTE: headless-built only; not looked at on a phone.
# SPEC: "Residents": the colonies of the offline world and the AI players living in them (name, job, what they are doing, wealth, pets).
class_name ResidentsUI
extends Control

var client: GameClient
var _list: VBoxContainer

func _ready() -> void:
	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.add_theme_constant_override("separation", 6)
	add_child(column)
	var title := Label.new()
	title.text = Localization.tr_key("residents.title")
	title.add_theme_font_size_override("font_size", 22)
	column.add_child(title)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	column.add_child(PanelKit.close_button(self))

func bind(p_client: GameClient) -> void:
	client = p_client
	if not client.event_received.is_connected(_on_event): client.event_received.connect(_on_event)
	refresh()

static func role_text(role: String) -> String:
	var key := "ai.role." + role
	var t := Localization.tr_key(key)
	return role.capitalize() if t == key else t

static func activity_text(act: String) -> String:
	if act == "": return Localization.tr_key("ai.act.idle")
	var key := "ai.act." + act
	var t := Localization.tr_key(key)
	return act if t == key else t

func _label(text: String, size: int = 15, color: Color = Color("#E8EFEA")) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

func refresh() -> void:
	if _list == null or client == null: return
	PanelKit.clear(_list)
	var data: Dictionary = client.mirror.flags.get("ai_residents", {})
	var agents: Array = data.get("agents", [])
	if agents.is_empty():
		_list.add_child(_label(Localization.tr_key("residents.empty")))
		return
	var fa := Localization.language == "fa"
	var groups := {}
	for a in agents:
		var k := int(a.get("colony", -1))
		if not groups.has(k): groups[k] = []
		groups[k].append(a)
	var keys: Array = groups.keys()
	keys.sort()
	for k in keys:
		var head := Localization.tr_key("residents.wanderers")
		for c in data.get("colonies", []):
			if int(c["id"]) == int(k): head = str(c["name_fa"] if fa else c["name"])
		_list.add_child(_label("%s  (%d)" % [head, groups[k].size()], 18, Color("#F1D58C")))
		for a in groups[k]:
			var pets := ("  🐾%d" % int(a["pets"])) if int(a.get("pets", 0)) > 0 else ""
			_list.add_child(_label("%s — %s\n%s · %s%s" % [str(a["name"]), role_text(str(a["role"])), activity_text(str(a["activity"])), Currency.text(int(a["wealth"])), pets]))

func _on_event(ev: Dictionary) -> void:
	if ev.has("mirror_flags") and (ev["mirror_flags"] as Dictionary).has("ai_residents"): refresh()

func _exit_tree() -> void:
	if client != null and client.event_received.is_connected(_on_event): client.event_received.disconnect(_on_event)
