# STATUS: DONE
# PHASE: 7
# DEPENDS: net/game_client.gd, sim/systems/beacon_system.gd
# SPEC: Fast-travel list opened by EVT_BEACON_MENU. One button per discovered beacon with distance;
#   pressing sends CMD_BEACON_TRAVEL {structure_id} and closes the panel.
class_name BeaconUI
extends Control

var client: GameClient
var beacons: Array = []
var from_id := ""

func bind(p_client: GameClient, p_beacons: Array, p_from: String) -> void:
	client = p_client
	beacons = p_beacons
	from_id = p_from
	_build()

func _build() -> void:
	var parts := PanelKit.scaffold(self, Localization.tr_key("ui.beacons"), 3)
	var column: VBoxContainer = parts[0]
	var grid: GridContainer = parts[1]
	var me: Dictionary = client.mirror.players.get(client.player_id, {})
	var my_pos: Vector3 = me.get("pos", Vector3.ZERO)
	var count := 0
	for entry in beacons:
		var sid := str(entry.get("id", ""))
		if sid == from_id: continue
		var pos: Vector3 = entry.get("pos", Vector3.ZERO)
		var dist := Vector2(pos.x - my_pos.x, pos.z - my_pos.z).length()
		var tile := ItemTile.make("wing", "%s %dm" % [Localization.tr_key("ui.travel"), int(dist)], Color(0.6, 0.95, 1.0), Color(0.4, 0.8, 1.0), "%d" % (2 + int(dist / 50.0)))
		tile.pressed.connect(_travel.bind(sid))
		grid.add_child(tile)
		count += 1
	if count == 0:
		var none := ItemTile.make("map", Localization.tr_key("ui.no_beacons"), Color(1, 1, 1, 0.3), Color(0.4, 0.4, 0.5, 0.6))
		none.dimmed = true
		grid.add_child(none)
	column.add_child(PanelKit.close_button(self))

func _travel(structure_id: String) -> void:
	client.send_command({"type": Ids.CMD_BEACON_TRAVEL, "structure_id": structure_id})
	queue_free()
