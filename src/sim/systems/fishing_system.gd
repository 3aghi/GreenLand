# STATUS: DONE
# PHASE: 3
# DEPENDS: sim/systems/inventory_system.gd, sim/loot_roller.gd
# SPEC: Server-validated cast/bite/reel timing with biome/time-based fish rewards.
class_name FishingSystem
extends SimSystem

const BITE_DELAY_TICKS := 40
const EXPIRE_TICKS := 140

func setup(sim: Simulation) -> void:
	sim.register_command(Ids.CMD_FISH_CAST, _cmd_cast)
	sim.register_command(Ids.CMD_FISH_REEL, _cmd_reel)

func _cmd_cast(sim: Simulation, pid: String, _cmd: Dictionary) -> Dictionary:
	var player: Dictionary = sim.world.players[pid]
	var has_rod := InventoryOps.count(player["inv"], "fishing_rod") > 0 or str(player.get("equip", {}).get("tool", "")) == "fishing_rod"
	if not has_rod: return Simulation.fail("need_fishing_rod")
	if player.get("fishing", {}) is Dictionary and not player.get("fishing", {}).is_empty(): return Simulation.fail("already_fishing")
	var pos: Vector3 = player.get("pos", Vector3.ZERO)
	var forward := Basis(Vector3.UP, float(player.get("yaw", 0.0))) * Vector3(0, 0, -1)
	var probe := pos + forward * 2.0
	if not TerrainSampler.is_water(sim.world.world_seed, probe.x, probe.z): return Simulation.fail("need_water")
	var map_id := int(player.get("map_id", 1))
	var map_biome := str(sim.data.get_def("maps", str(map_id)).get("biome", ""))
	var biome := map_biome if sim.data.has_def("biomes", map_biome) else TerrainSampler.biome_at(sim.world.world_seed, probe.x, probe.z)
	player["fishing"] = {"cast_tick": sim.world.tick, "biome": biome, "map_id": map_id}
	return Simulation.ok()

func _cmd_reel(sim: Simulation, pid: String, _cmd: Dictionary) -> Dictionary:
	var player: Dictionary = sim.world.players[pid]
	var fishing: Dictionary = player.get("fishing", {})
	if fishing.is_empty(): return Simulation.fail("not_fishing")
	var elapsed := sim.world.tick - int(fishing.get("cast_tick", 0))
	if elapsed < BITE_DELAY_TICKS: return Simulation.fail("too_early")
	player["fishing"] = {}
	if elapsed > EXPIRE_TICKS: return Simulation.fail("missed_bite")
	var biome := str(fishing.get("biome", ""))
	var fish_id := "reef_fish"
	# Ornamental species are rare catches and require their dedicated bait.
	var ornamental_catch := InventoryOps.count(player["inv"], "ornamental_bait") > 0 and sim.rng.randf() < 0.32
	if ornamental_catch:
		InventoryOps.remove(player["inv"], "ornamental_bait", 1)
		fish_id = ["glassfin", "moon_koi", "coral_betta"][sim.rng.randi_range(0, 2)]
	else:
		if biome == "shore": fish_id = "gl_raw_fish" if sim.rng.randf() < 0.25 else "shore_fish"
		if biome == "coral_reef" and sim.rng.randf() < 0.18: fish_id = "thunderfin"
		if biome == "sunken_reach" and sim.rng.randf() < 0.26: fish_id = "thunderfin"
		if biome == "sunken_reach" and fish_id == "reef_fish": fish_id = "deep_fish"
		if TimeSystem.is_night(sim.world.hour): fish_id = "deep_fish"
		# Rare volcanic-water catch used in the Ember Drake's prepared feed.
		if biome == "ember_isle" and sim.rng.randf() < 0.22:
			fish_id = "ember_fish"
	InventoryOps.add(player["inv"], fish_id, 1)
	SkillSystem.add_xp(player, "fishing", 5)
	sim.emit_event({"type": Ids.EVT_INVENTORY, "player": pid, "inv": player["inv"].duplicate(true), "hotbar": player.get("hotbar", []).duplicate(true), "gained": {fish_id: 1}, "to": pid})
	return Simulation.ok()
