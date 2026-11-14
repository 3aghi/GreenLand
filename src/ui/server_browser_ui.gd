# STATUS: DONE
# PHASE: 5
# DEPENDS: net/session_manager.gd, server/auth_client.gd
# SPEC: Online login and direct server address form; account auth endpoint is configurable.
class_name ServerBrowserUI
extends Control

signal session_started
var auth: AuthClient
var endpoint_input: LineEdit
var username_input: LineEdit
var password_input: LineEdit
var address_input: LineEdit
var token_input: LineEdit
var port_input: SpinBox
var status_label: Label
var _token := ""
var _username := "Player"

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	auth = AuthClient.new()
	add_child(auth)
	auth.authenticated.connect(_on_authenticated)
	auth.registered.connect(_on_registered)
	auth.failed.connect(_on_auth_failed)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.position = Vector2(-240, -300)
	panel.custom_minimum_size = Vector2(480, 600)
	add_child(panel)
	var column := VBoxContainer.new()
	panel.add_child(column)
	var title := Label.new()
	title.text = Localization.tr_key("online.title")
	column.add_child(title)
	endpoint_input = _add_input(column, "online.auth_endpoint", "")
	username_input = _add_input(column, "online.username", "")
	password_input = _add_input(column, "online.password", "")
	password_input.secret = true
	address_input = _add_input(column, "online.server_address", "")
	token_input = _add_input(column, "online.token", "")
	port_input = SpinBox.new()
	port_input.min_value = 1024
	port_input.max_value = 65535
	port_input.value = 7777
	column.add_child(port_input)
	var login := Button.new()
	login.text = Localization.tr_key("online.login")
	login.pressed.connect(_login)
	column.add_child(login)
	var register := Button.new()
	register.text = Localization.tr_key("online.register")
	register.pressed.connect(_register)
	column.add_child(register)
	var token_connect := Button.new()
	token_connect.text = Localization.tr_key("online.connect_token")
	token_connect.pressed.connect(_connect_token)
	column.add_child(token_connect)
	status_label = Label.new()
	column.add_child(status_label)
	var close := Button.new()
	close.text = Localization.tr_key("ui.close")
	close.pressed.connect(queue_free)
	column.add_child(close)

func _add_input(parent: VBoxContainer, placeholder_key: String, default_value: String) -> LineEdit:
	var field := LineEdit.new()
	field.placeholder_text = Localization.tr_key(placeholder_key)
	field.text = default_value
	parent.add_child(field)
	return field

func _login() -> void:
	auth.endpoint = endpoint_input.text.strip_edges()
	_username = username_input.text.strip_edges()
	status_label.text = Localization.tr_key("online.authenticating")
	var err := auth.login(_username, password_input.text)
	if err != OK: status_label.text = Localization.tr_key("online.auth_failed")

func _register() -> void:
	auth.endpoint = endpoint_input.text.strip_edges()
	_username = username_input.text.strip_edges()
	status_label.text = Localization.tr_key("online.registering")
	var err := auth.register(_username, password_input.text)
	if err != OK: status_label.text = Localization.tr_key("online.auth_failed")

func _connect_token() -> void:
	_token = token_input.text.strip_edges()
	_username = username_input.text.strip_edges()
	if _token.is_empty():
		status_label.text = Localization.tr_key("online.auth_failed")
		return
	_connect_to_server()

func _on_authenticated(token: String, _account_id: String, username: String) -> void:
	_token = token
	_username = username
	_connect_to_server()

func _connect_to_server() -> void:
	if Game.join_online(_username, address_input.text, int(port_input.value), _token):
		status_label.text = Localization.tr_key("online.connecting")
		session_started.emit()
	else:
		status_label.text = Localization.tr_key("online.auth_failed")

func _on_registered(_account_id: String, _username: String) -> void:
	status_label.text = Localization.tr_key("online.registered_login")

func _on_auth_failed(error: String) -> void:
	status_label.text = "%s: %s" % [Localization.tr_key("online.auth_failed"), error]
