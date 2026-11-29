# STATUS: DONE
# PHASE: 9
# DEPENDS: net/game_client.gd, sim/systems/dungeon_system.gd (tick emits dungeon, dungeon_room, dungeon_room_total, dungeon_room_cleared)
# SPEC: Small banner under the top bar while the local player is inside a dungeon: "Room 2 / 4" (last = boss hall), a lock while the
#   room's guardians live and an open door once they are defeated. `read(player)` is pure and unit-tested.
class_name DungeonBannerUI
extends Control

var client: GameClient
var _label: Label
var _panel: PanelContainer

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.09, 0.1, 0.78)
	style.set_corner_radius_all(14)
	style.content_margin_left = 16.0
	style.content_margin_right = 16.0
	style.content_margin_top = 6.0
	style.content_margin_bottom = 6.0
	_panel.add_theme_stylebox_override("panel", style)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_panel.position.y = 70.0
	add_child(_panel)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 18)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_label)
	visible = false

func bind(p_client: GameClient) -> void:
	client = p_client

static func read(player: Dictionary, persian: bool = true) -> Dictionary:
	var did := str(player.get("dungeon", ""))
	if did.is_empty(): return {"shown": false, "text": "", "locked": false}
	var room := int(player.get("dungeon_room", 0))
	var total := maxi(1, int(player.get("dungeon_room_total", 1)))
	var cleared := bool(player.get("dungeon_room_cleared", false))
	var boss_hall := room >= total - 1
	var where := ""
	if persian: where = "تالار باس" if boss_hall else "اتاق %d از %d" % [room + 1, total]
	else: where = "Boss hall" if boss_hall else "Room %d / %d" % [room + 1, total]
	var state := ""
	if persian: state = ("✔ پاک شد" if boss_hall else "✔ در باز است") if cleared else "🔒 نگهبانان زنده‌اند"
	else: state = ("✔ Cleared" if boss_hall else "✔ Door open") if cleared else "🔒 Guardians alive"
	var title := cave_title(did)
	if title != "": where = "%s · %s" % [title, where]
	return {"shown": true, "text": "%s · %s" % [where, state], "locked": not cleared}

## "Whispering Den" / "کهف نجواگر" for generated caves, "" for fixed dungeons.
static func cave_title(did: String) -> String:
	var parts := DungeonSystem.cave_name_parts(did)
	if parts.is_empty(): return ""
	return Localization.tr_key("cave.fmt").replace("{0}", Localization.tr_key("cave.adj.%d" % int(parts[0]))).replace("{1}", Localization.tr_key("cave.noun.%d" % int(parts[1])))

func _process(_delta: float) -> void:
	if client == null: return
	var st := read(client.mirror.players.get(client.player_id, {}), Localization.language == "fa")
	visible = bool(st["shown"])
	if visible and _label.text != str(st["text"]):
		_label.text = str(st["text"])
		_label.add_theme_color_override("font_color", Color("#FFB4A2") if bool(st["locked"]) else Color("#B8F2C4"))
