# STATUS: DONE
# PHASE: 5
# DEPENDS:
# SPEC: HTTP client for an external account/auth endpoint; emits token or structured auth error.
class_name AuthClient
extends Node

signal authenticated(token: String, account_id: String, username: String)
signal registered(account_id: String, username: String)
signal failed(error: String)

var endpoint := ""
var request_node: HTTPRequest
var _operation := "login"

func _ready() -> void:
	request_node = HTTPRequest.new()
	request_node.timeout = 12.0
	add_child(request_node)
	request_node.request_completed.connect(_on_completed)

func login(username: String, password: String) -> Error:
	return _request("login", {"username": username, "password": password})

func register(username: String, password: String) -> Error:
	return _request("register", {"username": username, "password": password})

func _request(operation: String, payload: Dictionary) -> Error:
	var clean_endpoint := endpoint.strip_edges()
	if clean_endpoint.is_empty():
		failed.emit("auth_endpoint_not_configured")
		return ERR_UNCONFIGURED
	if not clean_endpoint.begins_with("https://"):
		failed.emit("https_required")
		return ERR_UNAUTHORIZED
	_operation = operation
	var headers := PackedStringArray(["Content-Type: application/json"])
	return request_node.request(endpoint.trim_suffix("/") + "/" + operation, headers, HTTPClient.METHOD_POST, JSON.stringify(payload))

func _on_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS:
		failed.emit("network_error")
		return
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if response_code < 200 or response_code >= 300 or not parsed is Dictionary or not bool(parsed.get("ok", false)):
		failed.emit(str(parsed.get("error", "auth_failed")) if parsed is Dictionary else "auth_failed")
		return
	if _operation == "register":
		registered.emit(str(parsed.get("account_id", "")), str(parsed.get("username", "")))
		return
	authenticated.emit(str(parsed.get("token", "")), str(parsed.get("account_id", "")), str(parsed.get("username", "Player")))
