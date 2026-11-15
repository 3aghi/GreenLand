# STATUS: EXPERIMENTAL
# PHASE: 7
## Offline asset baker: renders existing ModelOverride GLBs into eight-direction 2D impostor atlases.
## Run with a real desktop renderer, e.g. xvfb-run -a godot --path . res://tools/bake_impostors.tscn -- --force
extends Node

const FRAME_SIZE := Vector2i(192, 256)
const FRAME_COUNT := 8
const MODEL_FOLDERS := {
	"creatures": "creature",
	"plants": "node",
	"structures": "structure",
}

var _viewport: SubViewport
var _stage: Node3D
var _camera: Camera3D
var _light: DirectionalLight3D
var _force := false

func _ready() -> void:
	_force = "--force" in OS.get_cmdline_user_args()
	_setup_viewport()
	call_deferred("_bake_all")

func _setup_viewport() -> void:
	_viewport = SubViewport.new()
	_viewport.name = "ImpostorBakeViewport"
	_viewport.size = FRAME_SIZE
	_viewport.transparent_bg = true
	_viewport.own_world_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_viewport)

	_stage = Node3D.new()
	_stage.name = "BakeStage"
	_viewport.add_child(_stage)

	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0, 0, 0, 0)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.82, 0.87, 0.94)
	environment.ambient_light_energy = 0.85
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	_stage.add_child(world_environment)

	_camera = Camera3D.new()
	_camera.name = "BakeCamera"
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.current = true
	_camera.near = 0.05
	_stage.add_child(_camera)

	_light = DirectionalLight3D.new()
	_light.name = "BakeKeyLight"
	_light.shadow_enabled = false
	_light.light_energy = 1.15
	_stage.add_child(_light)

func _bake_all() -> void:
	var baked := 0
	var skipped := 0
	var failed := 0
	for folder in MODEL_FOLDERS:
		var kind := str(MODEL_FOLDERS[folder])
		var source_dir := "res://assets/models/" + str(folder)
		var dir := DirAccess.open(source_dir)
		if dir == null:
			continue
		var files := dir.get_files()
		files.sort()
		for filename in files:
			var extension := filename.get_extension().to_lower()
			if extension not in ["glb", "gltf"]:
				continue
			var id := filename.get_basename()
			var source_path := ModelOverride.find(kind, id)
			if source_path.is_empty():
				skipped += 1
				continue
			var output_dir := "res://assets/impostors/models/" + str(folder)
			var output_path := output_dir.path_join(id + ".png")
			var absolute_output := ProjectSettings.globalize_path(output_path)
			if FileAccess.file_exists(output_path) and not _force:
				skipped += 1
				continue
			var model := PlaceholderFactory.make(kind, id)
			if model == null:
				push_error("IMPOSTOR_BAKE failed to instantiate %s" % source_path)
				failed += 1
				continue
			_stage.add_child(model)
			await get_tree().process_frame
			ModelOverride.play_for_state(model, "idle")
			await get_tree().process_frame
			var animation_player := model.get_meta("anim_player", null) as AnimationPlayer
			if animation_player != null:
				animation_player.pause()
			var bounds := ModelOverride._aabb(model)
			if bounds.size.length_squared() < 0.0001:
				push_error("IMPOSTOR_BAKE has empty bounds: %s" % source_path)
				_stage.remove_child(model)
				model.free()
				failed += 1
				continue
			var center := bounds.position + bounds.size * 0.5
			# The viewport is 1:2 portrait, so horizontal bounds need twice the vertical camera span.
			var span := maxf(bounds.size.y, maxf(bounds.size.x, bounds.size.z) * 2.15)
			_camera.size = maxf(span * 1.12, 0.8)
			var distance := maxf(span * 3.0, 3.0)
			_camera.position = center + Vector3(0, 0, -distance)
			_camera.far = distance * 4.0
			_camera.look_at(center, Vector3.UP)
			_light.position = center + Vector3(4.0, 7.0, -5.0)
			_light.look_at(center, Vector3.UP)

			var atlas := Image.create(FRAME_SIZE.x * FRAME_COUNT, FRAME_SIZE.y, false, Image.FORMAT_RGBA8)
			var model_failed := false
			for frame_index in range(FRAME_COUNT):
				# Frame 0 is the model front (-Z); increasing frames follow WorldLod.direction_frame().
				model.rotation.y = -float(frame_index) * TAU / float(FRAME_COUNT)
				await get_tree().process_frame
				await RenderingServer.frame_post_draw
				var frame_image := _viewport.get_texture().get_image()
				if frame_image == null or frame_image.is_empty():
					push_error("IMPOSTOR_BAKE got an empty render: %s frame %d" % [source_path, frame_index])
					model_failed = true
					break
				frame_image.convert(Image.FORMAT_RGBA8)
				var fitted_frame := _fit_frame(frame_image)
				if fitted_frame.is_empty():
					push_error("IMPOSTOR_BAKE could not fit model pixels: %s frame %d" % [source_path, frame_index])
					model_failed = true
					break
				atlas.blit_rect(fitted_frame, Rect2i(Vector2i.ZERO, FRAME_SIZE), Vector2i(frame_index * FRAME_SIZE.x, 0))
			if not model_failed:
				var make_dir_error := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_dir))
				if make_dir_error != OK and make_dir_error != ERR_ALREADY_EXISTS:
					push_error("IMPOSTOR_BAKE cannot create %s" % output_dir)
					model_failed = true
				else:
					var save_error := atlas.save_png(absolute_output)
					if save_error != OK:
						push_error("IMPOSTOR_BAKE cannot save %s (error %d)" % [output_path, save_error])
						model_failed = true
			_stage.remove_child(model)
			model.free()
			await get_tree().process_frame
			if model_failed:
				failed += 1
			else:
				baked += 1
				print("IMPOSTOR_BAKE saved ", output_path)
	print("IMPOSTOR_BAKE summary baked=%d skipped=%d failed=%d" % [baked, skipped, failed])
	get_tree().quit(1 if failed > 0 else 0)

func _fit_frame(source: Image) -> Image:
	var used := source.get_used_rect()
	if used.size.x <= 0 or used.size.y <= 0:
		return Image.new()
	var cropped := source.get_region(used)
	var fit_scale := minf((float(FRAME_SIZE.x) * 0.88) / float(cropped.get_width()), (float(FRAME_SIZE.y) * 0.88) / float(cropped.get_height()))
	var target_size := Vector2i(
		maxi(1, roundi(float(cropped.get_width()) * fit_scale)),
		maxi(1, roundi(float(cropped.get_height()) * fit_scale))
	)
	cropped.resize(target_size.x, target_size.y, Image.INTERPOLATE_LANCZOS)
	var fitted := Image.create(FRAME_SIZE.x, FRAME_SIZE.y, false, Image.FORMAT_RGBA8)
	var destination := Vector2i((FRAME_SIZE.x - target_size.x) / 2, FRAME_SIZE.y - target_size.y)
	fitted.blit_rect(cropped, Rect2i(Vector2i.ZERO, target_size), destination)
	return fitted
