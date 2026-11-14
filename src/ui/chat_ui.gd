# STATUS: DONE
# PHASE: 4
# DEPENDS: net/game_client.gd
# SPEC: RTL-aware multiplayer chat overlay using CMD_CHAT and EVT_CHAT.
class_name ChatUI
extends Control

var client: GameClient
var messages: RichTextLabel
var input: LineEdit
var _history: Array[String] = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel := PanelContainer.new()
	UiKit.place(panel, Vector2(0.5, 1.0), Vector2(-30.0, -260.0), Vector2(560.0, 230.0))
	add_child(panel)
	var column := VBoxContainer.new()
	panel.add_child(column)
	messages = RichTextLabel.new()
	messages.bbcode_enabled = true
	messages.scroll_following = true
	messages.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(messages)
	var row := HBoxContainer.new()
	column.add_child(row)
	input = LineEdit.new()
	input.placeholder_text = Localization.tr_key("chat.placeholder")
	input.text_direction = Control.TEXT_DIRECTION_RTL
	input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	input.text_submitted.connect(_send)
	row.add_child(input)
	var send := Button.new()
	send.text = Localization.tr_key("ui.send")
	send.pressed.connect(_send.bind(input.text))
	row.add_child(send)

func bind(p_client: GameClient) -> void:
	client = p_client
	if not client.event_received.is_connected(_on_event): client.event_received.connect(_on_event)

func _send(value: String = "") -> void:
	var text_value := value if not value.is_empty() else input.text
	if client == null or not client.connected or text_value.strip_edges().is_empty(): return
	client.send_command({"type": Ids.CMD_CHAT, "text": text_value})
	input.clear()

func _on_event(ev: Dictionary) -> void:
	if str(ev.get("type", "")) != Ids.EVT_CHAT: return
	var name := str(ev.get("name", "Player")).replace("[", "").replace("]", "")
	var text := str(ev.get("text", "")).replace("[", "(").replace("]", ")")
	messages.append_text("[color=#8fc6ff]%s[/color]: %s\n" % [name, text])

func _exit_tree() -> void:
	if client != null and client.event_received.is_connected(_on_event): client.event_received.disconnect(_on_event)
