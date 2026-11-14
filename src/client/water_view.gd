# STATUS: DONE
# PHASE: 1
# DEPENDS: 
# SPEC: Sea plane following the camera with a cheap animated shader (colour gradient by depth,
#   scrolling highlights, no refraction). Works in the GL Compatibility renderer.
# API:
#   var follow_node: Node3D        # the plane keeps its X/Z under this node (usually the camera)
#   func bind(p_follow: Node3D) -> void
# NOTES: The Compatibility renderer has no depth texture, so the "depth" gradient is by distance from
#   the camera (shallow colour near, deep colour far). Wave highlights use world position, so the plane
#   can follow the camera without the pattern swimming. The plane sits at Rules.WATER_LEVEL.
class_name WaterView
extends Node3D

const SIZE := 900.0
const SHADER_CODE := """
shader_type spatial;
render_mode blend_mix, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec4 shallow_color : source_color = vec4(0.25, 0.70, 0.75, 0.75);
uniform vec4 deep_color : source_color = vec4(0.04, 0.22, 0.48, 0.92);
uniform float fade_dist = 140.0;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float d = clamp(length(world_pos.xz - CAMERA_POSITION_WORLD.xz) / fade_dist, 0.0, 1.0);
	vec2 uv = world_pos.xz * 0.15;
	float w = sin(uv.x * 6.0 + TIME * 0.8) * sin(uv.y * 5.0 - TIME * 0.6) + 0.5 * sin((uv.x + uv.y) * 9.0 + TIME * 1.3);
	float highlight = smoothstep(0.85, 1.3, w);
	vec4 c = mix(shallow_color, deep_color, d);
	ALBEDO = c.rgb + vec3(highlight * 0.25);
	ALPHA = c.a;
	ROUGHNESS = 0.25;
	SPECULAR = 0.6;
}
"""

var follow_node: Node3D = null
var _plane: MeshInstance3D = null

func _ready() -> void:
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(SIZE, SIZE)
	var shader := Shader.new()
	shader.code = SHADER_CODE
	var mat := ShaderMaterial.new()
	mat.shader = shader
	_plane = MeshInstance3D.new()
	_plane.name = "Sea"
	_plane.mesh = mesh
	_plane.material_override = mat
	_plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_plane)
	_plane.global_position = Vector3(0, Rules.WATER_LEVEL, 0)

func bind(p_follow: Node3D) -> void:
	follow_node = p_follow

func _process(_delta: float) -> void:
	if follow_node == null or _plane == null:
		return
	var p := follow_node.global_position
	_plane.global_position = Vector3(p.x, Rules.WATER_LEVEL, p.z)
