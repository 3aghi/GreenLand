# STATUS: DONE
# PHASE: 7
## Central mobile-friendly visual quality profiles.
## This only changes presentation cost; it never changes simulation or saved world state.
class_name GraphicsQuality
extends RefCounted

const LEVELS := ["low", "medium", "high"]

static func normalise(level: String) -> String:
	var value := level.strip_edges().to_lower()
	return value if LEVELS.has(value) else "medium"

static func profile_for(level: String) -> Dictionary:
	match normalise(level):
		"low":
			return {
				"view_radius": 2,
				"sun_shadows": false,
				"shadow_distance": 24.0,
				"shadow_blur": 0.0,
				"fog_density": 0.004,
				"stars": false,
				"rain_amount": 160,
				"vfx_particle_amount": 6,
				"grass_per_chunk": 120,
				"decor_per_chunk": 6,
				"flowers_per_chunk": 4,
				"lod_near": 20.0,
				"lod_far": 30.0,
				"lod_cull": 88.0,
			}
		"high":
			return {
				"view_radius": 4,
				"sun_shadows": true,
				"shadow_distance": 60.0,
				"shadow_blur": 1.5,
				"fog_density": 0.006,
				"stars": true,
				"rain_amount": 500,
				"vfx_particle_amount": 16,
				"grass_per_chunk": 360,
				"decor_per_chunk": 28,
				"flowers_per_chunk": 14,
				"lod_near": 36.0,
				"lod_far": 52.0,
				"lod_cull": 168.0,
			}
		_:
			return {
				"view_radius": 3,
				"sun_shadows": true,
				"shadow_distance": 28.0,
				"shadow_blur": 1.0,
				"fog_density": 0.005,
				"stars": true,
				"rain_amount": 320,
				"vfx_particle_amount": 10,
				"grass_per_chunk": 240,
				"decor_per_chunk": 14,
				"flowers_per_chunk": 8,
				"lod_near": 28.0,
				"lod_far": 40.0,
				"lod_cull": 128.0,
			}
