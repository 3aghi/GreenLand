# STATUS: DONE
# PHASE: 2
# DEPENDS: sim/simulation.gd, sim/systems/skill_system.gd
# SPEC: Tracks data-driven objectives and grants each quest reward exactly once.
class_name QuestSystem
extends SimSystem

const CHECK_INTERVAL := Simulation.TICK_RATE

func tick(sim: Simulation, _dt: float) -> void:
	if sim.world.tick % CHECK_INTERVAL != 0: return
	for pid in sim.world.players:
		var player: Dictionary = sim.world.players[pid]
		var quests: Dictionary = player.get("quests", {})
		for quest_id in sim.data.table("quests"):
			var state: Dictionary = quests.get(quest_id, {"progress": 0, "completed": false})
			if bool(state.get("completed", false)): continue
			var def := sim.data.get_def("quests", str(quest_id))
			var objectives: Array = def.get("objectives", [])
			var complete := true
			var total_progress := 0
			for objective in objectives:
				var progress := _objective_progress(sim, player, objective)
				var required := int(objective.get("count", 1))
				total_progress += mini(progress, required)
				if progress < required: complete = false
			var changed := not quests.has(quest_id) or int(state.get("progress", -1)) != total_progress or bool(state.get("completed", false)) != complete
			state["progress"] = total_progress
			state["completed"] = complete
			quests[quest_id] = state
			if complete: _grant_reward(sim, str(pid), player, def.get("rewards", {}))
			player["quests"] = quests
			if not changed: continue   # unchanged quests used to be re-broadcast every tick (~100 events/s per player)
			sim.emit_event({"type": Ids.EVT_QUEST_UPDATED, "player": str(pid), "quest_id": str(quest_id), "state": state.duplicate(true), "to": str(pid)})

func _objective_progress(sim: Simulation, player: Dictionary, objective: Dictionary) -> int:
	match str(objective.get("type", "")):
		"gather": return int(player.get("gathered", {}).get(str(objective.get("item", "")), 0))
		"craft": return int(player.get("crafted", {}).get(str(objective.get("recipe", "")), 0))
		"build":
			var built: Dictionary = player.get("built", {})
			if objective.has("ids"):
				# distinct pieces from the list that the player has placed at least once
				var distinct := 0
				for building_id in objective["ids"]:
					if int(built.get(str(building_id), 0)) > 0: distinct += 1
				return distinct
			return int(built.get(str(objective.get("building", "")), 0))
		"kill":
			var kills: Dictionary = player.get("kills", {})
			if objective.has("types"):
				var kill_total := 0
				for creature_type in objective["types"]: kill_total += int(kills.get(str(creature_type), 0))
				return kill_total
			return int(kills.get(str(objective.get("creature", "")), 0))
		"level": return int(player.get("level", 1))
		"map": return 1 if bool(player.get("visited_maps", {}).get(str(int(objective.get("map_id", 1))), false)) else 0
		"codex":
			# a Codex entry "category:id" has been discovered (place visited, material held, dungeon cleared ...)
			return 1 if bool(((player.get("codex", {}) as Dictionary).get("seen", {}) as Dictionary).get(str(objective.get("key", "")), false)) else 0
		"dungeon_clear": return (player.get("dungeons_cleared", {}) as Dictionary).size()
		"harvest": return int(player.get("harvested", {}).get(str(objective.get("item", "")), 0))
		"tame":
			var tamed: Dictionary = player.get("tamed", {})
			if not objective.has("creature"):
				var tame_total := 0
				for creature_type in tamed: tame_total += int(tamed[creature_type])
				return tame_total
			return int(tamed.get(str(objective.get("creature", "")), 0))
	return 0

func _grant_reward(sim: Simulation, pid: String, player: Dictionary, rewards: Dictionary) -> void:
	for item_id in rewards.get("items", {}):
		InventoryOps.add(player["inv"], str(item_id), int(rewards["items"][item_id]))
	var xp := int(rewards.get("xp", 0))
	player["xp"] = int(player.get("xp", 0)) + xp
	SkillSystem.add_xp(player, "survival", xp)
	if not rewards.get("items", {}).is_empty():
		sim.emit_event({"type": Ids.EVT_INVENTORY, "player": pid, "inv": player["inv"].duplicate(true), "hotbar": player.get("hotbar", []).duplicate(true), "to": pid})
