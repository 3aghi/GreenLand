extends Node
## Frame-time probe (wall-clock delta between frames). Run with the dummy renderer so GPU/software-render cost is excluded:
##   godot --headless --path . res://tools/bench/frame_bench.tscn -- 20   (starts an offline game and walks forward)
var _flow: AppFlow
var _t := 0.0
var _secs := 20.0
var _samples: Array[float] = []

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: _secs = float(args[0])
	SettingsStore.set_value("character", "gender", "female")
	_flow = AppFlow.new()
	add_child(_flow)
	await get_tree().process_frame
	_flow._start_new_game("Bench")

func _process(delta: float) -> void:
	_t += delta
	if _flow == null: return
	if _flow.joystick != null and _t > 1.0:
		_flow.joystick.value = Vector2(0.0, -1.0)
		_flow.joystick.sprint_latched = true
	if _t > 4.0:   # skip start-up/loading
		_samples.append(delta * 1000.0)
	if _t >= _secs:
		_samples.sort()
		var n := _samples.size()
		var sum := 0.0
		for v in _samples: sum += v
		var over := 0
		for v in _samples: if v > 33.0: over += 1
		print("FRAMEBENCH frames=%d avg_frame_ms=%.2f p95=%.2f p99=%.2f max=%.2f frames_over_33ms=%d" % [
			n, sum / maxf(1.0, n), _samples[int(n * 0.95)], _samples[int(n * 0.99)], _samples[n - 1], over])
		get_tree().quit()
