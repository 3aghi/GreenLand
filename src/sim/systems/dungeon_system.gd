# STATUS: DONE
# PHASE: 3
# SPEC: Multiple ruin entrances with dungeon bosses and exit. Utopia-style instanced rooms.
class_name DungeonSystem
extends SimSystem

const DUNGEONS := {
	"starter_ruins": {"entrance": Vector2(-48, -8), "room": Vector2(-12, -12), "boss": "shadow_wolf", "boss_hp": 120, "loot": {"coin": 25, "iron_ingot": 2}},
	"crystal_cavern": {"entrance": Vector2(95, -55), "room": Vector2(-20, 5), "boss": "ancient_golem", "boss_hp": 220, "loot": {"crystal": 4, "golem_core": 1, "coin": 50}},
	"bone_crypt": {"entrance": Vector2(-80, 110), "room": Vector2(8, -20), "boss": "skeleton", "boss_hp": 150, "loot": {"bone": 8, "fang": 2, "coin": 35}},
}

func setup(sim: Simulation) -> void:
	sim.register_command(Ids.CMD_DUNGEON_ENTER, _cmd_enter)
	sim.register_command(Ids.CMD_DUNGEON_EXIT, _cmd_exit)
	if not sim.world.flags.has("dungeons"):
		var bag := {}
		for did in DUNGEONS:
			var d: Dictionary = DUNGEONS[did]
			var e: Vector2 = d["entrance"]
			bag[did] = {
				"entrance": Vector3(e.x, TerrainSampler.height_at(sim.world.world_seed, e.x, e.y), e.y),
				"cleared": false
			}
			# marker structure
			var sid := sim.world.new_id("s")
			sim.world.structures[sid] = {
				"id": sid, "building_id": "dungeon_entrance", "type": "dungeon_entrance",
				"owner": "", "pos": bag[did]["entrance"], "yaw": 0.0, "hp": 999,
				"dungeon_id": did, "born_tick": sim.world.tick, "map_id": 1, "harvest": 0, "last_produce_tick": sim.world.tick
			}
			sim.emit_event({"type": Ids.EVT_STRUCTURE_PLACED, "structure": sim.world.structures[sid].duplicate(true)})
		sim.world.flags["dungeons"] = bag
		sim.world.flags["starter_ruins"] = bag.get("starter_ruins", {})

func _cmd_enter(sim: Simulation, pid: String, cmd: Dictionary) -> Dictionary:
	var player: Dictionary = sim.world.players[pid]
	if not str(player.get("dungeon", "")).is_empty():
		return Simulation.fail("already_inside")
	var pos: Vector3 = player.get("pos", Vector3.ZERO)
	var chosen := ""
	var dungeons: Dictionary = sim.world.flags.get("dungeons", {})
	for did in dungeons:
		var entrance: Vector3 = dungeons[did].get("entrance", Vector3.ZERO)
		if Vector2(pos.x - entrance.x, pos.z - entrance.z).length() <= Rules.INTERACT_REACH + 2.0:
			chosen = str(did)
			break
	if chosen.is_empty():
		# legacy: near starter
		var sr: Dictionary = sim.world.flags.get("starter_ruins", {})
		if sr.has("entrance"):
			var e: Vector3 = sr["entrance"]
			if Vector2(pos.x - e.x, pos.z - e.z).length() <= Rules.INTERACT_REACH + 2.0:
				chosen = "starter_ruins"
	if chosen.is_empty() or not DUNGEONS.has(chosen):
		return Simulation.fail("too_far")
	var def: Dictionary = DUNGEONS[chosen]
	var room: Vector2 = def["room"]
	player["dungeon"] = chosen
	player["pos"] = Vector3(room.x, TerrainSampler.height_at(sim.world.world_seed, room.x, room.y) + 0.5, room.y)
	var state: Dictionary = sim.world.flags.get("dungeons", {}).get(chosen, {})
	var boss_id := "boss_" + chosen
	if not bool(state.get("cleared", false)) and not sim.world.creatures.has(boss_id):
		var bhp := float(def.get("boss_hp", 100))
		sim.world.creatures[boss_id] = {
			"id": boss_id, "type": str(def.get("boss", "shadow_wolf")),
			"pos": player["pos"] + Vector3(3, 0, 2), "hp": bhp, "max_hp": bhp,
			"alive": true, "owner": "", "dungeon_boss": true, "dungeon": chosen, "boss": true
		}
		sim.emit_event({"type": Ids.EVT_CREATURE_SPAWNED, "creature": sim.world.creatures[boss_id].duplicate(true)})
	sim.emit_event({"type": Ids.EVT_PLAYER_TELEPORT, "player": pid, "pos": player["pos"], "yaw": player.get("yaw", 0.0), "to": pid})
	sim.emit_event({"type": "toast", "player": pid, "text": "Entered " + chosen.replace("_", " "), "to": pid})
	return Simulation.ok()

func _cmd_exit(sim: Simulation, pid: String, _cmd: Dictionary) -> Dictionary:
	var player: Dictionary = sim.world.players[pid]
	var did := str(player.get("dungeon", ""))
	if did.is_empty():
		return Simulation.fail("not_inside")
	# Clear if boss dead
	var boss_id := "boss_" + did
	if sim.world.creatures.has(boss_id):
		var b: Dictionary = sim.world.creatures[boss_id]
		if not bool(b.get("alive", true)) or float(b.get("hp", 0)) <= 0.0:
			var bag: Dictionary = sim.world.flags.get("dungeons", {})
			if bag.has(did):
				bag[did]["cleared"] = true
			# loot: once per player per dungeon (re-entering a cleared dungeon must not mint loot again)
			var claimed: Dictionary = player.get("dungeons_cleared", {})
			if not bool(claimed.get(did, false)):
				claimed[did] = true
				player["dungeons_cleared"] = claimed
				var loot: Dictionary = DUNGEONS.get(did, {}).get("loot", {})
				for item_id in loot:
					InventoryOps.add(player["inv"], str(item_id), int(loot[item_id]))
			sim.emit_event({"type": Ids.EVT_INVENTORY, "player": pid, "inv": player["inv"].duplicate(true), "hotbar": player.get("hotbar", []).duplicate(true), "to": pid})
	var entrance: Vector3 = sim.world.flags.get("dungeons", {}).get(did, {}).get("entrance", sim.spawn_point())
	player["dungeon"] = ""
	player["pos"] = entrance + Vector3(2, 0, 0)
	player["pos"].y = TerrainSampler.height_at(sim.world.world_seed, player["pos"].x, player["pos"].z)
	sim.emit_event({"type": Ids.EVT_PLAYER_TELEPORT, "player": pid, "pos": player["pos"], "yaw": player.get("yaw", 0.0), "to": pid})
	return Simulation.ok()
