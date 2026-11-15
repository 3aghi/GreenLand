# STATUS: DONE
# PHASE: 7
## Distance-based 3D / 2D presentation adapter for existing world views.
## Near models remain authoritative; far sprites are presentation-only impostors.
class_name WorldLod
extends RefCounted

const NEAR_ROOT_NAME := "Near3D"
const IMPOSTOR_NAME := "DistantImpostor"
const TEXTURES := {
	"tree": "res://assets/impostors/tree_broadleaf.svg",
	"pine": "res://assets/impostors/tree_pine.svg",
	"rock": "res://assets/impostors/rock.svg",
	"crystal": "res://assets/impostors/crystal.svg",
	"bush": "res://assets/impostors/bush.svg",
	"humanoid": "res://assets/impostors/humanoid.svg",
	"creature": "res://assets/impostors/creature.svg",
	"building": "res://assets/impostors/building.svg",
}
static var _texture_cache: Dictionary = {}
static var _model_atlas_cache: Dictionary = {}
static var _model_bounds_cache: Dictionary = {}

static func attach(root: Node3D, kind: String, type_id: String, height: float = 2.0) -> Sprite3D:
	if root == null:
		return null
	if root.has_meta("world_lod_near"):
		return root.get_meta("world_lod_sprite") as Sprite3D
	var near_root := Node3D.new()
	near_root.name = NEAR_ROOT_NAME
	for child in root.get_children():
		root.remove_child(child)
		near_root.add_child(child)
	root.add_child(near_root)
	var texture := _texture_for(kind, type_id)
	if texture == null:
		root.remove_child(near_root)
		for child in near_root.get_children():
			near_root.remove_child(child)
			root.add_child(child)
		near_root.free()
		return null
	var sprite := Sprite3D.new()
	sprite.name = IMPOSTOR_NAME
	sprite.texture = texture
	var is_model_atlas := bool(_model_atlas_cache.get(kind + "|" + type_id, false))
	sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	if is_model_atlas:
		sprite.hframes = 8
		var bounds := _model_bounds_for(root, kind, type_id)
		if bounds.size.length_squared() > 0.0001:
			sprite.pixel_size = model_atlas_span(bounds) / maxf(float(texture.get_height()), 1.0)
			sprite.position.y = bounds.position.y + bounds.size.y * 0.5
		else:
			sprite.pixel_size = maxf(height, 0.1) / maxf(float(texture.get_height()), 1.0)
			sprite.position.y = maxf(height, 0.1) * 0.5
	else:
		sprite.pixel_size = maxf(height, 0.1) / maxf(float(texture.get_height()), 1.0)
		sprite.position.y = maxf(height, 0.1) * 0.5
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.shaded = false
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sprite.visible = false
	root.add_child(sprite)
	root.set_meta("world_lod_near", near_root)
	root.set_meta("world_lod_sprite", sprite)
	root.set_meta("world_lod_far", false)
	root.set_meta("world_lod_impostor_active", true)
	return sprite

static func add_near_child(root: Node3D, child: Node) -> void:
	if root == null or child == null:
		return
	var near_root: Node3D = null
	if root.has_meta("world_lod_near"):
		near_root = root.get_meta("world_lod_near") as Node3D
	if near_root != null and is_instance_valid(near_root):
		near_root.add_child(child)
	else:
		root.add_child(child)

static func update(root: Node3D, distance: float, quality: String, force_3d: bool = false, camera_position: Vector3 = Vector3.ZERO) -> void:
	if root == null or not root.has_meta("world_lod_near"):
		return
	var near_root := root.get_meta("world_lod_near") as Node3D
	var sprite := root.get_meta("world_lod_sprite") as Sprite3D
	if not is_instance_valid(near_root) or not is_instance_valid(sprite):
		return
	var profile := GraphicsQuality.profile_for(quality)
	var near_distance := float(profile.get("lod_near", 28.0))
	var far_distance := float(profile.get("lod_far", 40.0))
	var cull_distance := float(profile.get("lod_cull", 128.0))
	var far_state := bool(root.get_meta("world_lod_far", false))
	if force_3d:
		far_state = false
	elif far_state:
		if distance <= near_distance:
			far_state = false
	elif distance >= far_distance:
		far_state = true
	var culled := not force_3d and distance > cull_distance
	var root_active := root.visible
	var impostor_active := bool(root.get_meta("world_lod_impostor_active", true))
	near_root.visible = root_active and not far_state and not culled
	sprite.visible = root_active and far_state and not culled and impostor_active
	if sprite.hframes > 1:
		sprite.frame = direction_frame(root, camera_position, sprite.hframes)
	root.set_meta("world_lod_far", far_state)

static func set_impostor_active(root: Node3D, active: bool) -> void:
	if root == null or not root.has_meta("world_lod_near"):
		return
	root.set_meta("world_lod_impostor_active", active)
	if not active:
		var sprite := root.get_meta("world_lod_sprite") as Sprite3D
		if is_instance_valid(sprite):
			sprite.visible = false

static func _texture_for(kind: String, type_id: String) -> Texture2D:
	var instance_key := kind + "|" + type_id
	if _texture_cache.has(instance_key):
		return _texture_cache[instance_key] as Texture2D
	var specific_path := _specific_texture_path(kind, type_id)
	if not specific_path.is_empty() and ResourceLoader.exists(specific_path):
		var specific := load(specific_path) as Texture2D
		if specific != null:
			_texture_cache[instance_key] = specific
			_model_atlas_cache[instance_key] = true
			return specific
	var key := _texture_key(kind, type_id)
	if _texture_cache.has(key):
		var shared := _texture_cache[key] as Texture2D
		_texture_cache[instance_key] = shared
		_model_atlas_cache[instance_key] = false
		return shared
	var path := str(TEXTURES.get(key, TEXTURES["bush"]))
	var texture := load(path) as Texture2D
	if texture == null and key != "bush":
		texture = load(TEXTURES["bush"]) as Texture2D
	if texture != null:
		_texture_cache[key] = texture
		_texture_cache[instance_key] = texture
		_model_atlas_cache[instance_key] = false
	return texture

## Optional baked atlas convention: 8 horizontal frames, frame 0 faces model front (-Z).
## Add one PNG per imported model without changing the view or gameplay code.
static func _specific_texture_path(kind: String, type_id: String) -> String:
	var folder := ""
	match kind:
		"creature": folder = "creatures"
		"node": folder = "plants"
		"structure": folder = "structures"
		_: return ""
	return "res://assets/impostors/models/%s/%s.png" % [folder, type_id]

## Returns the nearest 8-way baked view relative to the model's front (-Z).
static func direction_frame(root: Node3D, camera_position: Vector3, frame_count: int) -> int:
	if root == null or frame_count <= 1:
		return 0
	var to_camera := camera_position - root.global_position
	to_camera.y = 0.0
	if to_camera.length_squared() < 0.0001:
		return 0
	var world_angle := atan2(to_camera.x, to_camera.z)
	var relative_angle := wrapf(world_angle - PI - root.global_rotation.y, -PI, PI)
	return int(round(fposmod(relative_angle, TAU) / TAU * float(frame_count))) % frame_count

## Mesh bounds are identical for instances of the same imported model; cache once per model type.
static func _model_bounds_for(root: Node3D, kind: String, type_id: String) -> AABB:
	var key := kind + "|" + type_id
	if _model_bounds_cache.has(key):
		var cached_bounds: AABB = _model_bounds_cache[key]
		return cached_bounds
	var bounds := ModelOverride._aabb(root)
	if bounds.size.length_squared() > 0.0001:
		_model_bounds_cache[key] = bounds
	return bounds

## Must match the baker's orthographic camera span and 8-frame atlas aspect ratio.
static func model_atlas_span(bounds: AABB, frame_size: Vector2i = Vector2i(192, 256)) -> float:
	var aspect := float(frame_size.x) / maxf(float(frame_size.y), 1.0)
	var horizontal_span := maxf(bounds.size.x, bounds.size.z) / maxf(aspect, 0.001)
	return maxf(maxf(bounds.size.y, horizontal_span) * 1.12, 0.8)

static func _texture_key(kind: String, type_id: String) -> String:
	var id := type_id.to_lower()
	match kind:
		"player", "npc":
			return "humanoid"
		"creature":
			return "creature"
		"structure":
			return "building"
		"node":
			if "pine" in id:
				return "pine"
			if "tree" in id or "oak" in id:
				return "tree"
			if "crystal" in id or "gem" in id:
				return "crystal"
			if "rock" in id or "ore" in id or "stone" in id or "boulder" in id:
				return "rock"
			return "bush"
		_:
			return "bush"
