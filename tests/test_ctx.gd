class_name TestCtx
extends RefCounted
## Minimal assertion collector used by tests/run_tests.gd.

var passed: int = 0
var failed: int = 0
var _current: String = ""
var _log: Array = []

func begin(case_name: String) -> void:
	_current = case_name

func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		_log.append("FAIL [%s] %s" % [_current, msg])

func eq(a: Variant, b: Variant, msg: String) -> void:
	check(a == b, "%s (got %s, expected %s)" % [msg, str(a), str(b)])

func summary() -> String:
	var lines: Array = _log.duplicate()
	lines.append("tests: %d passed, %d failed" % [passed, failed])
	return "\n".join(lines)
