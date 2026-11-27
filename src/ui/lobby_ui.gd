# STATUS: DONE
# PHASE: 4
# DEPENDS: net/session_manager.gd, core/settings_store.gd
# SPEC: Local Wi-Fi / hotspot multiplayer lobby.
#   Host creates the map server. Join scans or enters IP.
#   Username is the account key on that host — reconnect restores the same character.
class_name LobbyUI
extends Control

signal session_started

var name_input: LineEdit
var server_name_input: LineEdit
var port_input: SpinBox
var ip_input: LineEdit
var hosts_list: VBoxContainer
var status_label: Label
var ip_label: Label
var join_code_input: LineEdit
var continue_host_check: CheckBox

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.03, 0.07, 0.14, 0.94)
	add_child(bg)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.offset_left = 20
	scroll.offset_right = -20
	scroll.offset_top = 16
	scroll.offset_bottom = -16
	add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 10)
	scroll.add_child(column)

	var title := Label.new()
	title.text = Localization.tr_key("lobby.title")
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.7, 0.9, 1.0))
	column.add_child(title)

	var rules := Label.new()
	rules.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rules.text = Localization.tr_key("lobby.intro")
	rules.add_theme_font_size_override("font_size", 13)
	column.add_child(rules)

	var name_lbl := Label.new()
	name_lbl.text = Localization.tr_key("lobby.username_hint")
	column.add_child(name_lbl)
	name_input = LineEdit.new()
	name_input.placeholder_text = Localization.tr_key("lobby.username")
	name_input.text = str(SettingsStore.get_value("player", "name", "Player"))
	column.add_child(name_input)

	var host_hdr := Label.new()
	host_hdr.text = Localization.tr_key("lobby.host_header")
	host_hdr.add_theme_color_override("font_color", Color(0.55, 1.0, 0.7))
	column.add_child(host_hdr)

	server_name_input = LineEdit.new()
	server_name_input.placeholder_text = Localization.tr_key("lobby.server_name")
	server_name_input.text = str(SettingsStore.get_value("lan", "server_name", Localization.tr_key("ui.game_title")))
	column.add_child(server_name_input)

	port_input = SpinBox.new()
	port_input.min_value = 1024
	port_input.max_value = 65535
	port_input.value = int(SettingsStore.get_value("lan", "port", 47778))
	column.add_child(port_input)

	continue_host_check = CheckBox.new()
	continue_host_check.text = Localization.tr_key("lobby.continue_world")
	continue_host_check.button_pressed = SaveSystem.has_slot("lan_world")
	continue_host_check.disabled = not SaveSystem.has_slot("lan_world")
	column.add_child(continue_host_check)

	ip_label = Label.new()
	ip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ip_label.text = Localization.tr_key("lobby.your_ips") + _local_ips_text()
	column.add_child(ip_label)

	var host := Button.new()
	host.text = Localization.tr_key("lobby.start_host")
	host.custom_minimum_size = Vector2(0, 48)
	host.pressed.connect(_host_game)
	column.add_child(host)

	var join_hdr := Label.new()
	join_hdr.text = Localization.tr_key("lobby.join_header")
	join_hdr.add_theme_color_override("font_color", Color(0.55, 0.85, 1.0))
	column.add_child(join_hdr)

	var scan := Button.new()
	scan.text = Localization.tr_key("lobby.scan")
	scan.pressed.connect(_scan)
	column.add_child(scan)

	hosts_list = VBoxContainer.new()
	column.add_child(hosts_list)

	ip_input = LineEdit.new()
	ip_input.placeholder_text = Localization.tr_key("lobby.host_ip")
	column.add_child(ip_input)

	join_code_input = LineEdit.new()
	join_code_input.placeholder_text = Localization.tr_key("lobby.paste_code")
	column.add_child(join_code_input)
	var join_code := Button.new()
	join_code.text = Localization.tr_key("lobby.join_code")
	join_code.custom_minimum_size = Vector2(0, 48)
	join_code.pressed.connect(_join_by_code)
	column.add_child(join_code)

	var join := Button.new()
	join.text = Localization.tr_key("lobby.join_host")
	join.custom_minimum_size = Vector2(0, 48)
	join.pressed.connect(_join_manual)
	column.add_child(join)

	status_label = Label.new()
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(status_label)

	var close := Button.new()
	close.text = Localization.tr_key("ui.back2")
	close.pressed.connect(queue_free)
	column.add_child(close)

	if Game.session_manager != null and Game.session_manager.discovery != null:
		if not Game.session_manager.discovery.hosts_changed.is_connected(_on_hosts_changed):
			Game.session_manager.discovery.hosts_changed.connect(_on_hosts_changed)
	_scan()

func _local_ips_text() -> String:
	var ips: PackedStringArray = IP.get_local_addresses()
	var lines: Array = []
	for ip in ips:
		var s := str(ip)
		if s.begins_with("127.") or ":" in s:
			continue
		lines.append("  • " + s)
	if lines.is_empty():
		return Localization.tr_key("lobby.no_ip")
	return "\n".join(lines)

func _host_game() -> void:
	var player_name := _player_name()
	var server_name := server_name_input.text.strip_edges()
	if server_name.is_empty():
		server_name = Localization.tr_key("ui.game_title")
	SettingsStore.set_value("lan", "server_name", server_name)
	SettingsStore.set_value("lan", "port", int(port_input.value))
	var load_save := continue_host_check.button_pressed and SaveSystem.has_slot("lan_world")
	if Game.session_manager.start_lan_host_ex(player_name, int(port_input.value), server_name, load_save):
		status_label.text = Localization.tr_key("lobby.host_running")
		session_started.emit()
	else:
		status_label.text = Localization.tr_key("lobby.host_failed") % Game.session_manager.last_error

func _join_by_code() -> void:
	var parsed := parse_join_code(join_code_input.text)
	if not bool(parsed.get("ok", false)):
		status_label.text = Localization.tr_key("lobby.bad_code")
		return
	ip_input.text = str(parsed["ip"])
	port_input.value = int(parsed["port"])
	_join_manual()

static func format_join_code(address: String, port: int) -> String:
	return LanSessionCodeUI.format_join_code(address, port)

static func parse_join_code(raw_code: String) -> Dictionary:
	return LanSessionCodeUI.parse_join_code(raw_code)

func _join_manual() -> void:
	var player_name := _player_name()
	if Game.join_lan(player_name, ip_input.text, int(port_input.value)):
		status_label.text = Localization.tr_key("lobby.connecting") % ip_input.text
		session_started.emit()
	else:
		status_label.text = Localization.tr_key("lobby.join_failed")

func _join_host(host: Dictionary) -> void:
	ip_input.text = str(host.get("ip", ""))
	port_input.value = int(host.get("port", 47778))
	_join_manual()

func _scan() -> void:
	if Game.session_manager == null:
		return
	if Game.session_manager.start_discovery() != OK:
		status_label.text = Localization.tr_key("lobby.discovery_failed")
	_refresh_hosts(Game.session_manager.discovered_hosts())
	ip_label.text = Localization.tr_key("lobby.your_ips") + _local_ips_text()

func _on_hosts_changed(hosts: Array) -> void:
	_refresh_hosts(hosts)

func _refresh_hosts(hosts: Array) -> void:
	if hosts_list == null:
		return
	for child in hosts_list.get_children():
		child.queue_free()
	if hosts.is_empty():
		var none := Label.new()
		none.text = Localization.tr_key("lobby.no_hosts")
		hosts_list.add_child(none)
		return
	for host in hosts:
		var button := Button.new()
		button.text = Localization.tr_key("lobby.host_row") % [
			str(host.get("name", Localization.tr_key("ui.game_title"))),
			str(host.get("ip", "")),
			int(host.get("port", 0)),
			int(host.get("players", 0)),
			int(host.get("max_players", 16))
		]
		button.pressed.connect(_join_host.bind(host))
		hosts_list.add_child(button)

func _player_name() -> String:
	var value := name_input.text.strip_edges()
	if value.is_empty():
		value = "Player"
	SettingsStore.set_value("player", "name", value)
	return value

func _exit_tree() -> void:
	if Game.session_manager != null and Game.session_manager.discovery != null:
		if Game.session_manager.discovery.hosts_changed.is_connected(_on_hosts_changed):
			Game.session_manager.discovery.hosts_changed.disconnect(_on_hosts_changed)
