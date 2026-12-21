// Terrain surface: vertex colour (biome / landform / slope) enriched with procedural detail so the ground reads as grass, soil and rock
// instead of one flat tint. Pure maths on world position (no textures), cheap enough for the Compatibility renderer on phones.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform float saturation : hint_range(0.0, 1.5) = 0.80;
uniform float detail_strength : hint_range(0.0, 1.0) = 0.7;
uniform vec3 warm_tint = vec3(0.96, 0.95, 0.87);

varying vec3 wpos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}
float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1, 0)), f.x), mix(hash21(i + vec2(0, 1)), hash21(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 base = COLOR.rgb;
	float luma = dot(base, vec3(0.299, 0.587, 0.114));
	base = mix(vec3(luma), base, saturation) * warm_tint;
	vec2 p = wpos.xz;
	float macro = vnoise(p * 0.045) * 0.6 + vnoise(p * 0.13 + 7.0) * 0.4;                 // large soft patches
	float meso = vnoise(p * 0.7);                                                         // tufts
	float micro = vnoise(p * 3.1 + 3.0);                                                  // blade speckle
	float d = (macro - 0.5) * 0.34 + (meso - 0.5) * 0.22 + (micro - 0.5) * 0.16;
	vec3 col = base * (1.0 + d * detail_strength * 2.0);
	// hue drift: yellower dry patches, bluer lush patches (only where it is green)
	float green = clamp((base.g - max(base.r, base.b)) * 4.0, 0.0, 1.0);
	col = mix(col, col * vec3(1.10, 1.03, 0.82), green * smoothstep(0.55, 0.85, macro) * 0.55);
	col = mix(col, col * vec3(0.86, 1.0, 0.94), green * smoothstep(0.45, 0.15, macro) * 0.5);
	ALBEDO = clamp(col, 0.0, 1.0);
	ROUGHNESS = 0.94;
	SPECULAR = 0.06;
}
