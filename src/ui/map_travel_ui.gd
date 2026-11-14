# STATUS: DONE
# PHASE: 8
# DEPENDS: data/maps.json, net/game_client.gd
# SPEC: Choose one of 10 maps. Sends CMD_MAP_TRAVEL while standing at a map portal.
class_name MapTravelUI
extends Control

var client: GameClient
var body: VBoxContainer

func _ready() -> void:
	var parts: Array = PanelKit.scaffold(self, "Travel — 10 Maps", 1)
	var column: VBoxContainer = parts[0]
	var grid: GridContainer = parts[1]
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(body)
	column.add_child(PanelKit.close_button(self))

func bind(p_client: GameClient) -> void:
	client = p_client
	_refresh()

func _refresh() -> void:
	if body == null or client == null:
		return
	for c in body.get_children():
		c.queue_free()
	var me: Dictionary = client.mirror.players.get(client.player_id, {})
	var cur := int(me.get("map_id", 1))
	var info := Label.new()
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.text = "Current: Map %d — %s\nStand at a glowing Map Portal near spawn, then pick a destination." % [
		cur, str(Game.data.get_def("maps", str(cur)).get("display_name", ""))
	]
	body.add_child(info)
	for i in range(1, 11):
		var def: Dictionary = Game.data.get_def("maps", str(i))
		var b := Button.new()
		var cost := int(def.get("portal_cost", 3))
		b.text = "Map %d — %s  (%d coins)" % [i, str(def.get("display_name", "")), cost]
		if i == cur:
			b.disabled = true
			b.text += "  [here]"
		b.pressed.connect(_go.bind(i))
		body.add_child(b)

func _go(map_id: int) -> void:
	if client == null:
		return
	client.send_command({"type": Ids.CMD_MAP_TRAVEL, "map_id": map_id})
	queue_free()
