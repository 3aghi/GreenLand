# STATUS: DONE
# PHASE: 3
# DEPENDS: sim/seabed.gd, sim/terrain_sampler.gd
# SPEC: Where a creature can be: its locomotion MEDIUM (creature def `medium`):
#   land       walks on dry ground only (default);
#   surface    floats on the water surface only;
#   aquatic    lives in water, anywhere between the surface and the seabed (def.depth_pref 0 = near surface .. 1 = near the floor);
#   amphibious walks on land AND swims (surface / under water);
#   air        flies at def.fly_height above whatever is below (land or sea);
#   all        land + water (swims) + air: walks/flies over land, swims under water.
#   Derived when `medium` is missing: can_fly -> air, underwater:true -> aquatic, else land.
#   can_enter() says whether a ground cell is allowed, y_for() gives the height it holds there.
class_name CreatureMedium
extends RefCounted

const LAND := "land"
const SURFACE := "surface"
const AQUATIC := "aquatic"
const AMPHIBIOUS := "amphibious"
const AIR := "air"
const ALL := "all"
const ALL_MEDIA := [LAND, SURFACE, AQUATIC, AMPHIBIOUS, AIR, ALL]
const SURFACE_Y := -0.25           # floating height on the water line
const SWIM_TOP_MARGIN := 0.7       # swimmers stay this far under the surface
const SEABED_MARGIN := 0.6
const DEFAULT_FLY_HEIGHT := 5.0

static func medium_of(def: Dictionary) -> String:
	var m := str(def.get("medium", ""))
	if ALL_MEDIA.has(m): return m
	if bool(def.get("can_fly", false)): return AIR
	if bool(def.get("underwater", false)): return AQUATIC
	return LAND

static func swims(medium: String) -> bool:
	return medium in [SURFACE, AQUATIC, AMPHIBIOUS, ALL]

static func flies(medium: String) -> bool:
	return medium in [AIR, ALL]

static func lives_in_water_only(medium: String) -> bool:
	return medium in [SURFACE, AQUATIC]

static func can_enter(medium: String, world_seed: int, x: float, z: float) -> bool:
	if medium in [AIR, ALL, AMPHIBIOUS]: return true
	var water := TerrainSampler.is_water(world_seed, x, z)
	return water if lives_in_water_only(medium) else not water

## Height a creature holds at (x, z). `creature.swim_y` (set by the AI when it chases) overrides the preferred depth.
static func y_for(medium: String, def: Dictionary, creature: Dictionary, world_seed: int, x: float, z: float) -> float:
	var ground := TerrainSampler.height_at(world_seed, x, z)
	var water := TerrainSampler.is_water(world_seed, x, z)
	var fly := float(def.get("fly_height", DEFAULT_FLY_HEIGHT))
	if water:
		if medium == SURFACE: return SURFACE_Y
		if medium == AIR: return Rules.WATER_LEVEL + fly
		if medium == LAND: return ground
		var floor_y := Seabed.height_at(world_seed, x, z) + SEABED_MARGIN
		var top := Rules.WATER_LEVEL - SWIM_TOP_MARGIN
		if floor_y >= top: return top if medium != AMPHIBIOUS else SURFACE_Y         # too shallow to dive: paddle on the surface
		var want := float(creature["swim_y"]) if creature.has("swim_y") else lerpf(top, floor_y, clampf(float(def.get("depth_pref", 0.35)), 0.0, 1.0))
		if medium == AMPHIBIOUS and not creature.has("swim_y"): return SURFACE_Y
		return clampf(want, floor_y, maxf(floor_y, top))
	if flies(medium): return ground + fly
	return ground

## A creature's new position after a step to (x, z): column, medium and depth rules applied.
static func place(creature: Dictionary, def: Dictionary, world_seed: int, x: float, z: float) -> Vector3:
	return Vector3(x, y_for(medium_of(def), def, creature, world_seed, x, z), z)
