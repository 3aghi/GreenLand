# STATUS: DONE
# SPEC: Pick a Utopia-style magic draw shape and cast.
class_name MagicDrawUI
extends Control

var client: GameClient
const SHAPES := [
	{"id": "lightning", "label": "Lightning (damage)"},
	{"id": "circle", "label": "Circle (heal)"},
	{"id": "triangle", "label": "Triangle (wall)"},
	{"id": "v", "label": "V (short fly)"},
]

func _ready() -> void:
	var parts: Array = PanelKit.scaffold(self, "Draw Magic", 1)
	var grid: GridContainer = parts[1]
	var col := VBoxContainer.new()
	grid.add_child(col)
	for s in SHAPES:
		var b := Button.new()
		b.text = str(s.label)
		b.pressed.connect(_cast.bind(str(s.id)))
		col.add_child(b)
	parts[0].add_child(PanelKit.close_button(self))

func bind(p_client: GameClient) -> void:
	client = p_client

func _cast(draw: String) -> void:
	if client == null: return
	client.send_command({"type": Ids.CMD_CAST, "draw": draw})
	queue_free()
