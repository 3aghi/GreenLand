# STATUS: DONE
# PHASE: 1
# DEPENDS: sim/rules.gd
# SPEC: Pure deterministic starter-island height and biome sampler; no Nodes or stateful RNG.
# API: height_at, biome_at, is_water, slope_at, island_at
class_name TerrainSampler
extends RefCounted

const ISLAND_RADIUS := 280.0     # handoff 009: was 60 (tiny). The island is now ~22x larger in area.
const SHORE_WIDTH := 16.0
const MOUNTAIN_CENTER := Vector2(130.0, -130.0)
const MOUNTAIN_RADIUS := 55.0
const LAKE_CENTER := Vector2(40.0, -85.0)
const LAKE_RADIUS := 28.0
const VOLCANO_CENTER := Vector2(170.0, 150.0)
const VOLCANO_RADIUS := 70.0

static func island_at(_world_seed: int, x: float, z: float) -> String:
	return "starter_island" if Vector2(x, z).length() <= ISLAND_RADIUS else ""

static func height_at(world_seed: int, x: float, z: float) -> float:
	var distance := Vector2(x, z).length()
	if distance >= ISLAND_RADIUS: return Rules.WATER_LEVEL - 1.4
	var edge := clampf((ISLAND_RADIUS - distance) / SHORE_WIDTH, 0.0, 1.0)
	var shore := smoothstep(0.0, 1.0, edge)
	var meadow := -0.6 + shore * 4.5          # beach slopes into the sea; spawn area stays ~3.9 m
	var hills := (_noise(world_seed, x, z, 0.02) * 0.5 + 0.5) * 9.0 + _noise(world_seed + 91, x, z, 0.07) * 1.4
	var hill_mask := smoothstep(55.0, 140.0, distance) * shore
	var h := meadow + hills * hill_mask
	# Mountain (rocky), volcano bump (ember isle) and a lake.
	var md := Vector2(x, z).distance_to(MOUNTAIN_CENTER)
	h += 22.0 * exp(-(md * md) / (2.0 * 38.0 * 38.0)) * shore
	var vd := Vector2(x, z).distance_to(VOLCANO_CENTER)
	h += 12.0 * exp(-(vd * vd) / (2.0 * 30.0 * 30.0)) * shore
	var ld := Vector2(x, z).distance_to(LAKE_CENTER)
	if ld < LAKE_RADIUS:
		h = lerpf(h, -2.0, 1.0 - smoothstep(8.0, LAKE_RADIUS, ld))
	return h

static func biome_at(world_seed: int, x: float, z: float) -> String:
	if is_water(world_seed, x, z): return "coral_reef"
	var distance := Vector2(x, z).length()
	if distance > ISLAND_RADIUS - SHORE_WIDTH * 0.6: return "shore"
	if Vector2(x, z).distance_to(VOLCANO_CENTER) < VOLCANO_RADIUS: return "ember_isle"
	var mountain_distance := Vector2(x, z).distance_to(MOUNTAIN_CENTER)
	if mountain_distance < 18.0: return "frost_highlands"
	if mountain_distance < MOUNTAIN_RADIUS: return "rocky_hills"
	if distance > 90.0 and _noise(world_seed + 7, x, z, 0.02) > 0.2: return "rocky_hills"
	if distance > 20.0 and x < -25.0 and _noise(world_seed + 13, x, z, 0.035) > -0.2: return "pine_forest"
	if distance > 45.0 and _noise(world_seed + 21, x, z, 0.05) > 0.35: return "pine_forest"
	return "meadow"

static func is_water(world_seed: int, x: float, z: float) -> bool:
	return height_at(world_seed, x, z) <= Rules.WATER_LEVEL

static func slope_at(world_seed: int, x: float, z: float) -> float:
	var h := height_at(world_seed, x, z)
	var hx := height_at(world_seed, x + 1.0, z)
	var hz := height_at(world_seed, x, z + 1.0)
	return Vector2(hx - h, hz - h).length()

## Smooth deterministic value noise in [-1, 1]. (The old version was white noise, which made the
## hills spiky.) Pure math: no RNG state, identical on every device.
static func _noise(seed: int, x: float, z: float, scale: float) -> float:
	var sx := x * scale + float(seed % 997) * 0.173
	var sz := z * scale - float(seed % 991) * 0.137
	var ix := floori(sx)
	var iz := floori(sz)
	var fx := sx - float(ix)
	var fz := sz - float(iz)
	var ux := fx * fx * (3.0 - 2.0 * fx)
	var uz := fz * fz * (3.0 - 2.0 * fz)
	var v00 := _lattice(ix, iz)
	var v10 := _lattice(ix + 1, iz)
	var v01 := _lattice(ix, iz + 1)
	var v11 := _lattice(ix + 1, iz + 1)
	return lerpf(lerpf(v00, v10, ux), lerpf(v01, v11, ux), uz)

static func _lattice(ix: int, iz: int) -> float:
	var value := sin(float(ix) * 127.1 + float(iz) * 311.7) * 43758.5453
	return (value - floor(value)) * 2.0 - 1.0
