# STATUS: DONE
# PHASE: 1
# DEPENDS: sim/systems/inventory_system.gd, sim/inventory_ops.gd
# SPEC: Validates recipes, station reach, skill and materials; applies outputs and crafting XP.
# API: func setup(sim: Simulation) -> void
class_name CraftingSystem
extends SimSystem

func setup(sim: Simulation) -> void:
	sim.register_command(Ids.CMD_CRAFT, _cmd_craft)

func _cmd_craft(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var recipe_id := str(cmd.get("recipe_id", ""))
	var recipe := sim.data.get_def("recipes", recipe_id)
	if recipe.is_empty(): return Simulation.fail("unknown_recipe")
	if str(recipe.get("skill", "")) == "cooking": return Simulation.fail("use_cook_command")
	var count := clampi(int(cmd.get("count", 1)), 1, 99)
	var player: Dictionary = sim.world.players[pid]
	var station := str(recipe.get("station", "none"))
	if station != "none" and not _near_station(sim, player, station): return Simulation.fail("station_required")
	var skill := str(recipe.get("skill", "crafting"))
	var skills: Dictionary = player.get("skills", {})
	if int(skills.get(skill, 1)) < int(recipe.get("min_level", 1)): return Simulation.fail("skill_too_low")
	var need_pl := int(recipe.get("player_level", recipe.get("min_level", 1)))
	if int(player.get("level", 1)) < need_pl: return Simulation.fail("level_too_low")
	var inputs: Dictionary = {}
	for item_id in recipe.get("inputs", {}): inputs[str(item_id)] = int(recipe["inputs"][item_id]) * count
	if not InventoryOps.has_all(player["inv"], inputs): return Simulation.fail("missing_materials")
	InventoryOps.take_all(player["inv"], inputs)
	var outputs: Dictionary = {}
	for item_id in recipe.get("outputs", {}):
		var amount := int(recipe["outputs"][item_id]) * count
		InventoryOps.add(player["inv"], str(item_id), amount)
		outputs[item_id] = amount
	var crafted: Dictionary = player.get("crafted", {})
	crafted[recipe_id] = int(crafted.get(recipe_id, 0)) + count
	player["crafted"] = crafted
	var xp := int(recipe.get("xp", 0)) * count
	player["xp"] = int(player.get("xp", 0)) + xp
	SkillSystem.add_xp(player, skill, xp)
	sim.emit_event({"type": Ids.EVT_CRAFTED, "player": pid, "recipe_id": recipe_id, "outputs": outputs, "xp": xp})
	sim.emit_event({"type": Ids.EVT_INVENTORY, "player": pid, "inv": player["inv"].duplicate(true), "hotbar": player.get("hotbar", []).duplicate(true), "to": pid})
	return Simulation.ok()

func _near_station(sim: Simulation, player: Dictionary, station: String) -> bool:
	var pos: Vector3 = player.get("pos", Vector3.ZERO)
	for sid in sim.world.structures:
		var structure: Dictionary = sim.world.structures[sid]
		var def := sim.data.get_def("buildings", str(structure.get("building_id", "")))
		if str(def.get("station", "")) != station: continue
		var target: Vector3 = structure.get("pos", Vector3.ZERO)
		if Vector2(pos.x - target.x, pos.z - target.z).length() <= Rules.STATION_REACH: return true
	return false
