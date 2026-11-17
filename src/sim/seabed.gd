# STATUS: DONE
# PHASE: 3
# DEPENDS: sim/terrain_sampler.gd, sim/rules.gd
# SPEC: The sea floor divers swim over. TerrainSampler gives open sea a flat -1.4 m floor; the seabed keeps land and the shoreline as
#   they are and shelves away to MAX_DEPTH metres below it with distance from the coast (with gentle undulation), so there is
#   real depth to dive into. Pure function of (seed, x, z): the host (DiveSystem) and the client (seabed mesh) agree.
class_name Seabed
extends RefCounted

const MAX_DEPTH := 16.0          # extra metres below the flat sea floor, reached RAMP_M offshore
const RAMP_M := 140.0

static func height_at(world_seed: int, x: float, z: float) -> float:
	var h := TerrainSampler.height_at(world_seed, x, z)
	if h > Rules.WATER_LEVEL: return h
	var off := TerrainSampler.offshore_distance_at(world_seed, x, z)
	var k := smoothstep(0.0, 1.0, clampf(off / RAMP_M, 0.0, 1.0))
	var wave := 0.75 + 0.25 * (sin(x * 0.011 + float(world_seed % 97)) * sin(z * 0.013 - float(world_seed % 53)) * 0.5 + 0.5)
	return h - MAX_DEPTH * k * wave

## Water depth (m) above the seabed at a point; 0 on land.
static func depth_at(world_seed: int, x: float, z: float) -> float:
	return maxf(0.0, Rules.WATER_LEVEL - height_at(world_seed, x, z))
