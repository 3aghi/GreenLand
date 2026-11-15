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
var host_code_label: Label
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
	title.text = "LOCAL Wi-Fi  ·  HOTSPOT MULTIPLAYER"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.7, 0.9, 1.0))
	column.add_child(title)

	var rules := Label.new()
	rules.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rules.text = "Host keeps the map on this phone. Friends join with the same Wi-Fi or your hotspot.\nYour username is your account on that host — leave and return (even another phone) with the same name to restore gear.\nIf the host deletes the save, that world and its accounts are gone."
	rules.add_theme_font_size_override("font_size", 13)
	column.add_child(rules)

	var name_lbl := Label.new()
	name_lbl.text = "Your username (account on this server)"
	column.add_child(name_lbl)
	name_input = LineEdit.new()
	name_input.placeholder_text = "Username"
	name_input.text = str(SettingsStore.get_value("player", "name", "Player"))
	column.add_child(name_input)

	var host_hdr := Label.new()
	host_hdr.text = "——  HOST (create server)  ——"
	host_hdr.add_theme_color_override("font_color", Color(0.55, 1.0, 0.7))
	column.add_child(host_hdr)

	server_name_input = LineEdit.new()
	server_name_input.placeholder_text = "Server name shown to others"
	server_name_input.text = str(SettingsStore.get_value("lan", "server_name", "Green Land"))
	column.add_child(server_name_input)

	port_input = SpinBox.new()
	port_input.min_value = 1024
	port_input.max_value = 65535
	port_input.value = int(SettingsStore.get_value("lan", "port", 47778))
	column.add_child(port_input)

	continue_host_check = CheckBox.new()
	continue_host_check.text = "Continue previous Wi-Fi world (if saved)"
	continue_host_check.button_pressed = SaveSystem.has_slot("lan_world")
	continue_host_check.disabled = not SaveSystem.has_slot("lan_world")
	column.add_child(continue_host_check)

	ip_label = Label.new()
	ip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ip_label.text = "Your IPs (tell joiners):\n" + _local_ips_text()
	column.add_child(ip_label)

	host_code_label = Label.new()
	host_code_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	host_code_label.text = "Map code will appear after hosting starts."
	column.add_child(host_code_label)
	var copy_code := Button.new()
	copy_code.text = "COPY MAP JOIN CODE"
	copy_code.pressed.connect(_copy_host_code)
	column.add_child(copy_code)

	var host := Button.new()
	host.text = "START HOST — open hotspot or stay on Wi-Fi"
	host.custom_minimum_size = Vector2(0, 48)
	host.pressed.connect(_host_game)
	column.add_child(host)

	var join_hdr := Label.new()
	join_hdr.text = "——  JOIN (connect to host)  ——"
	join_hdr.add_theme_color_override("font_color", Color(0.55, 0.85, 1.0))
	column.add_child(join_hdr)

	var scan := Button.new()
	scan.text = "SCAN for hosts on this network"
	scan.pressed.connect(_scan)
	column.add_child(scan)

	hosts_list = VBoxContainer.new()
	column.add_child(hosts_list)

	ip_input = LineEdit.new()
	ip_input.placeholder_text = "Host IP (manual) e.g. 192.168.43.1"
	column.add_child(ip_input)

	join_code_input = LineEdit.new()
	join_code_input.placeholder_text = "Paste map code: GL1|192.168.1.5|47778"
	column.add_child(join_code_input)
	var join_code := Button.new()
	join_code.text = "JOIN WITH MAP CODE"
	join_code.custom_minimum_size = Vector2(0, 48)
	join_code.pressed.connect(_join_by_code)
	column.add_child(join_code)

	var join := Button.new()
	join.text = "JOIN host"
	join.custom_minimum_size = Vector2(0, 48)
	join.pressed.connect(_join_manual)
	column.add_child(join)

	status_label = Label.new()
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(status_label)

	var close := Button.new()
	close.text = "Back"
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
		return "  (no LAN IP yet — turn on Wi-Fi or hotspot)"
	return "\n".join(lines)

func _host_game() -> void:
	var player_name := _player_name()
	var server_name := server_name_input.text.strip_edges()
	if server_name.is_empty():
		server_name = "Green Land"
	SettingsStore.set_value("lan", "server_name", server_name)
	SettingsStore.set_value("lan", "port", int(port_input.value))
	var load_save := continue_host_check.button_pressed and SaveSystem.has_slot("lan_world")
	if Game.session_manager.start_lan_host_ex(player_name, int(port_input.value), server_name, load_save):
		_refresh_host_code()
		status_label.text = "Host running. Share the map code with phones on the same Wi-Fi / hotspot."
		session_started.emit()
	else:
		status_label.text = "Host failed (error %d). Port in use? Try another." % Game.session_manager.last_error

func _join_by_code() -> void:
	var parsed := parse_join_code(join_code_input.text)
	if not bool(parsed.get("ok", false)):
		status_label.text = "Invalid map code. Paste GL1|IP|PORT or enter a valid IP:port."
		return
	ip_input.text = str(parsed["ip"])
	port_input.value = int(parsed["port"])
	_join_manual()

func _copy_host_code() -> void:
	var code := _first_host_code()
	if code.is_empty():
		status_label.text = "Start hosting while connected to Wi-Fi / hotspot first."
		return
	DisplayServer.clipboard_set(code)
	status_label.text = "Map code copied: " + code

func _first_host_code() -> String:
	var addresses := _local_ipv4_addresses()
	if addresses.is_empty():
		return ""
	return format_join_code(addresses[0], int(port_input.value))

func _refresh_host_code() -> void:
	var codes: Array[String] = []
	for address in _local_ipv4_addresses():
		codes.append(format_join_code(address, int(port_input.value)))
	if codes.is_empty():
		host_code_label.text = "No Wi-Fi IPv4 address found. Enable Wi-Fi / hotspot and restart host."
	else:
		host_code_label.text = "MAP JOIN CODE (same Wi-Fi / hotspot only):\\n" + "\\n".join(codes)

func _local_ipv4_addresses() -> Array[String]:
	var result: Array[String] = []
	for raw_ip in IP.get_local_addresses():
		var address := str(raw_ip)
		if ":" in address or address.begins_with("127.") or address.begins_with("169.254."):
			continue
		if IP.is_valid_ip_address(address) and not result.has(address):
			result.append(address)
	return result

static func format_join_code(address: String, port: int) -> String:
	return "GL1|%s|%d" % [address.strip_edges(), clampi(port, 1024, 65535)]

static func parse_join_code(raw_code: String) -> Dictionary:
	var value := raw_code.strip_edges()
	if value.is_empty():
		return {"ok": false}
	var address := ""
	var port := 47778
	if value.begins_with("GL1|"):
		var code_parts := value.split("|", false)
		if code_parts.size() != 3 or not code_parts[2].is_valid_int():
			return {"ok": false}
		address = code_parts[1].strip_edges()
		port = int(code_parts[2])
	elif value.count(":") == 1:
		var address_parts := value.split(":", false)
		if address_parts.size() != 2 or not address_parts[1].is_valid_int():
			return {"ok": false}
		address = address_parts[0].strip_edges()
		port = int(address_parts[1])
	else:
		address = value
	if not IP.is_valid_ip_address(address) or port < 1024 or port > 65535:
		return {"ok": false}
	return {"ok": true, "ip": address, "port": port}

func _join_manual() -> void:
	var player_name := _player_name()
	if Game.join_lan(player_name, ip_input.text, int(port_input.value)):
		status_label.text = "Connecting to %s…" % ip_input.text
		session_started.emit()
	else:
		status_label.text = "Join failed. Check IP, port, same Wi-Fi/hotspot."

func _join_host(host: Dictionary) -> void:
	ip_input.text = str(host.get("ip", ""))
	port_input.value = int(host.get("port", 47778))
	_join_manual()

func _scan() -> void:
	if Game.session_manager == null:
		return
	if Game.session_manager.start_discovery() != OK:
		status_label.text = "Discovery failed (UDP bind). You can still join by IP."
	_refresh_hosts(Game.session_manager.discovered_hosts())
	ip_label.text = "Your IPs (tell joiners):\n" + _local_ips_text()

func _on_hosts_changed(hosts: Array) -> void:
	_refresh_hosts(hosts)

func _refresh_hosts(hosts: Array) -> void:
	if hosts_list == null:
		return
	for child in hosts_list.get_children():
		child.queue_free()
	if hosts.is_empty():
		var none := Label.new()
		none.text = "No hosts found yet — wait or type IP manually."
		hosts_list.add_child(none)
		return
	for host in hosts:
		var button := Button.new()
		button.text = "%s   %s:%d   players %d/%d" % [
			str(host.get("name", "Green Land")),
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
