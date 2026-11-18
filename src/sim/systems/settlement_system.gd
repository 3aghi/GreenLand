# STATUS: DONE
# PHASE: 9
# DEPENDS: sim/world_def.gd, sim/terrain_sampler.gd, data/shops.json
# SPEC: Every settlement and mine of the canonical world (data/world.json landmarks) gets a merchant stall (structure
#   `portal_shop`, safe zone) with a regional shop, seeded once into the world. The stall stands MERCHANT_OFFSET metres
#   from the landmark centre, clear of the buildings that LandmarkView draws there. TradeSystem's reach check uses the
#   matching entry in world.flags["npcs"].
class_name SettlementSystem
extends SimSystem

const MERCHANT_OFFSET := {"settlement": Vector2(0.0, 9.5), "mine": Vector2(-1.0, 8.5)}

## Shop of a landmark by the biome of its region (mines always get the miner's supplier).
static func shop_for(lm: Dictionary, biome: String) -> String:
	if str(lm.get("kind", "")) == "mine": return "miner_vendor"
	match biome:
		"frost_highlands", "glacier", "snow_forest", "tundra": return "frost_trader"
		"ember_isle", "volcanic", "crystal_wild": return "forge_merchant"
		"coral_reef", "shore": return "reef_trader"
	return "village_merchant"

static func merchant_pos(lm: Dictionary) -> Vector2:
	var p := lm["pos"] as Array
	var off: Vector2 = MERCHANT_OFFSET.get(str(lm.get("kind", "")), Vector2.ZERO)
	return Vector2(float(p[0]), float(p[1])) + off

func setup(sim: Simulation) -> void:
	if bool(sim.world.flags.get("settlement_shops_seeded", false)): return
	sim.world.flags["settlement_shops_seeded"] = true
	var wd := WorldDef.shared()
	var npcs: Dictionary = sim.world.flags.get("npcs", {})
	for lm in wd.landmarks():
		if not MERCHANT_OFFSET.has(str(lm.get("kind", ""))): continue
		var region := wd.find(wd.regions(), str(lm.get("region", "")))
		var shop_id := shop_for(lm, str(region.get("biome", "")))
		var mp := merchant_pos(lm)
		var sid := sim.world.new_id("s")
		var pos := Vector3(mp.x, TerrainSampler.height_at(sim.world.world_seed, mp.x, mp.y), mp.y)
		sim.world.structures[sid] = {"id": sid, "building_id": "portal_shop", "type": "portal_shop", "owner": "", "pos": pos, "yaw": 0.0,
			"hp": 999, "born_tick": sim.world.tick, "shop_id": shop_id, "last_produce_tick": sim.world.tick, "harvest": 0}
		npcs["shop_" + str(lm["id"])] = {"id": "shop_" + str(lm["id"]), "shop_id": shop_id, "pos": pos, "safe_zone": true}
	sim.world.flags["npcs"] = npcs
