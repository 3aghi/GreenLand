# STATUS: DONE
# PHASE: 2
# DEPENDS: sim/simulation.gd, sim/inventory_ops.gd
# SPEC: Feed tameable creatures, track progress, assign ownership and accept follow/stay commands.
class_name TamingSystem
extends SimSystem

func setup(sim: Simulation) -> void:
	sim.register_command(Ids.CMD_TAME_FEED, _cmd_feed)
	sim.register_command(Ids.CMD_PET_COMMAND, _cmd_pet_command)

func _cmd_feed(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var cid := str(cmd.get("creature_id", ""))
	if not sim.world.creatures.has(cid): return Simulation.fail("no_such_creature")
	var creature: Dictionary = sim.world.creatures[cid]
	var def := sim.data.get_def("creatures", str(creature.get("type", "")))
	if not bool(def.get("tameable", false)): return Simulation.fail("not_tameable")
	if bool(creature.get("tamed", false)): return Simulation.fail("already_tamed")
	if bool(creature.get("tame_ready", false)): return Simulation.fail("needs_capture_tool")
	var player: Dictionary = sim.world.players[pid]
	var ppos: Vector3 = player.get("pos", Vector3.ZERO)
	var cpos: Vector3 = creature.get("pos", Vector3.ZERO)
	if Vector2(ppos.x - cpos.x, ppos.z - cpos.z).length() > Rules.INTERACT_REACH: return Simulation.fail("too_far")
	var item_id := str(cmd.get("item_id", ""))
	var taming: Dictionary = def.get("taming", {})
	var allowed: Array = taming.get("foods", [])
	if bool(taming.get("requires_stun", false)) and not bool(creature.get("stunned", false)): return Simulation.fail("not_stunned")
	if not allowed.has(item_id): return Simulation.fail("wrong_food")
	if not InventoryOps.remove(player["inv"], item_id, 1): return Simulation.fail("missing_item")
	var required_feed := maxi(1, int(taming.get("required_feed_count", 1)))
	if required_feed > 1:
		var fed_count := int(creature.get("tame_feed_count", 0)) + 1
		creature["tame_feed_count"] = fed_count
		# Rare mounts require repeated, prepared feedings.
		creature["tame_progress"] = minf(1.0, float(fed_count) / float(required_feed))
	else:
		# Keep the original difficulty/favourite-food curve for existing species.
		var difficulty := maxf(1.0, float(taming.get("difficulty", 1)))
		var favourite := 1.0 if allowed.find(item_id) == 0 else 0.6
		creature["tame_progress"] = float(creature.get("tame_progress", 0.0)) + favourite / difficulty
	if bool(creature.get("stunned", false)): creature["stunned_until"] = int(creature.get("stunned_until", 0)) + 5 * Simulation.TICK_RATE
	if float(creature["tame_progress"]) >= 1.0:
		# Food makes the creature friendly and capture-ready; a role-specific tool completes ownership.
		creature["tame_ready"] = true
		creature["stunned"] = true
		creature["stunned_until"] = sim.world.tick + 300 * Simulation.TICK_RATE
	sim.emit_event({"type": Ids.EVT_CREATURE_STATE, "creature": cid, "stunned": bool(creature.get("stunned", false)), "tame_progress": minf(1.0, float(creature["tame_progress"]))})
	sim.emit_event({"type": Ids.EVT_INVENTORY, "player": pid, "inv": player["inv"].duplicate(true), "hotbar": player.get("hotbar", []).duplicate(true), "to": pid})
	return Simulation.ok()

func _cmd_pet_command(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var cid := str(cmd.get("creature_id", ""))
	if not sim.world.creatures.has(cid): return Simulation.fail("no_such_creature")
	var creature: Dictionary = sim.world.creatures[cid]
	if not bool(creature.get("tamed", false)) or str(creature.get("owner", "")) != pid: return Simulation.fail("not_owner")
	var command := str(cmd.get("command", "follow"))
	if command not in ["follow", "stay"]: return Simulation.fail("bad_pet_command")
	creature["pet_command"] = command
	sim.emit_event({"type": Ids.EVT_CREATURE_TAMED, "creature": cid, "owner": pid, "role": str(creature.get("role", "companion")), "pet_command": command})
	return Simulation.ok()
