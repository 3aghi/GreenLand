# STATUS: DONE
# SPEC: Menu for one of your own structures that has nothing to collect: shows what demolishing refunds (50% of the
#   cost, rounded down) and a Demolish button (CMD_REMOVE_STRUCTURE). Closes itself when the structure disappears
#   or you walk away.
class_name StructureMenuUI
extends Control

var client: GameClient
var data: GameData
var structure_id := ""

static func refund_of(data: GameData, building_id: String) -> Dictionary:
	var out := {}
	var cost: Dictionary = data.get_def("buildings", building_id).get("cost", {})
	for item_id in cost:
		var n := int(floor(float(cost[item_id]) * 0.5))
		if n > 0: out[str(item_id)] = n
	return out

func bind(p_client: GameClient, p_data: GameData, p_structure_id: String) -> void:
	client = p_client
	data = p_data
	structure_id = p_structure_id
	var st: Dictionary = client.mirror.structures.get(structure_id, {})
	var building_id := str(st.get("building_id", st.get("type", "")))
	var name_key := str(data.get_def("buildings", building_id).get("name_key", building_id))
	var parts := PanelKit.scaffold(self, Localization.tr_key(name_key), 4)
	var column: VBoxContainer = parts[0]
	var grid: GridContainer = parts[1]
	var refund := refund_of(data, building_id)
	for item_id in refund: grid.add_child(ItemTile.for_item(data, item_id, int(refund[item_id])))
	var hint := Label.new()
	hint.text = Localization.tr_key("ui.demolish_refund") if not refund.is_empty() else Localization.tr_key("ui.demolish_nothing")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(hint)
	column.add_child(PanelKit.action_button(Localization.tr_key("ui.demolish"), _demolish))
	column.add_child(PanelKit.close_button(self))

func _demolish() -> void:
	client.send_command({"type": Ids.CMD_REMOVE_STRUCTURE, "structure_id": structure_id})
	queue_free()

func _process(_dt: float) -> void:
	if client == null: return
	var me: Dictionary = client.mirror.players.get(client.player_id, {})
	var st: Dictionary = client.mirror.structures.get(structure_id, {})
	if st.is_empty() or me.is_empty(): queue_free(); return
	var a: Vector3 = me.get("pos", Vector3.ZERO)
	var b: Vector3 = st.get("pos", Vector3.ZERO)
	if Vector2(a.x - b.x, a.z - b.z).length() > Rules.INTERACT_REACH + 2.0: queue_free()
