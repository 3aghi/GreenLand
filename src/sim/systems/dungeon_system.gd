# STATUS: DONE
# PHASE: 3
# SPEC: Multiple ruin entrances with dungeon bosses and exit. Utopia-style instanced rooms.
class_name DungeonSystem
extends SimSystem

const DUNGEONS := {
	"starter_ruins": {"entrance": Vector2(-48, -8), "room": Vector2(-12, -12), "boss": "shadow_wolf", "boss_hp": 120, "loot": {"coin": 25, "iron_ingot": 2}},
	"crystal_cavern": {"entrance": Vector2(95, -55), "room": Vector2(-20, 5), "boss": "ancient_golem", "boss_hp": 220, "loot": {"crystal": 4, "golem_core": 1, "coin": 50}},
	"bone_crypt": {"entrance": Vector2(-80, 110), "room": Vector2(8, -20), "boss": "skeleton", "boss_hp": 150, "loot": {"bone": 8, "fang": 2, "coin": 35}},
	# Multi-room dungeon: antechamber -> ossuary -> boss hall. Each encounter room has a sealed door that opens
	# only when every guardian of that room is dead; clearing a room pays its reward once per player.
	"hollow_crypt": {
		"entrance": Vector2(62, 96), "room": Vector2(-60, 40), "boss": "black_alpha_wolf", "boss_hp": 180,
		"loot": {"coin": 60, "iron_ingot": 3, "bone": 6},
		"rooms": [
			{"id": "antechamber", "encounter": [{"type": "skeleton", "count": 2}], "reward": {"coin": 10}},
			{"id": "ossuary", "encounter": [{"type": "skeleton", "count": 2}, {"type": "shadow_wolf", "count": 1}], "reward": {"coin": 15, "bone": 4}},
		],
	},
	# Island dungeons (entrances match the landmarks of data/world.json; rooms sit on dry, flat ground 40 m east).
	"glacier_vault": {
		"entrance": Vector2(46000, -7220), "room": Vector2(46040, -7220), "boss": "frost_warden", "boss_hp": 520,
		"loot": {"coin": 120, "crystal": 6, "frost_lotus_tonic": 2},
		"rooms": [
			{"id": "ice_gate", "encounter": [{"type": "ice_revenant", "count": 2}, {"type": "shadow_wolf", "count": 1}], "reward": {"coin": 30}},
			{"id": "frozen_hall", "encounter": [{"type": "ice_revenant", "count": 3}], "reward": {"coin": 40, "crystal": 2}},
			{"id": "rime_chamber", "encounter": [{"type": "ice_revenant", "count": 2}, {"type": "shadow_wolf", "count": 2}], "reward": {"coin": 50, "frost_lotus_tonic": 1}},
		],
	},
	"crystal_vault": {
		"entrance": Vector2(32000, 37666), "room": Vector2(32040, 37666), "boss": "crystal_colossus", "boss_hp": 640,
		"loot": {"coin": 200, "crystal": 10, "mythril_ingot": 2},
		"rooms": [
			{"id": "glimmer_hall", "encounter": [{"type": "crystal_sentry", "count": 2}, {"type": "imp", "count": 2}], "reward": {"coin": 60}},
			{"id": "prism_gallery", "encounter": [{"type": "crystal_sentry", "count": 3}], "reward": {"coin": 80, "crystal": 3}},
			{"id": "geode_core", "encounter": [{"type": "rock_golem", "count": 2}, {"type": "crystal_sentry", "count": 2}], "reward": {"coin": 100, "golem_core": 1}},
		],
	},
	"observatory": {
		"entrance": Vector2(-12000, -26000), "room": Vector2(-11960, -26000), "boss": "star_keeper", "boss_hp": 420,
		"loot": {"coin": 90, "crystal_lens": 1, "steel_ingot": 3},
		"rooms": [
			{"id": "dome_stairs", "encounter": [{"type": "skeleton", "count": 3}], "reward": {"coin": 25}},
			{"id": "star_library", "encounter": [{"type": "skeleton", "count": 2}, {"type": "imp", "count": 2}], "reward": {"coin": 40, "crystal": 1}},
		],
	},
	"origin_peak_keep": {
		"entrance": Vector2(-6000, 62000), "room": Vector2(-5960, 62000), "boss": "origin_sentinel", "boss_hp": 900,
		"loot": {"coin": 400, "gold_ingot": 4, "mythril_ingot": 4, "golem_core": 3},
		"rooms": [
			{"id": "gatehouse", "encounter": [{"type": "skeleton", "count": 3}, {"type": "shadow_wolf", "count": 2}], "reward": {"coin": 80}},
			{"id": "armoury", "encounter": [{"type": "rock_golem", "count": 2}, {"type": "imp", "count": 3}], "reward": {"coin": 100, "steel_ingot": 2}},
			{"id": "throne_approach", "encounter": [{"type": "crystal_sentry", "count": 2}, {"type": "ice_revenant", "count": 2}, {"type": "skeleton", "count": 2}], "reward": {"coin": 140, "mythril_ingot": 1}},
			{"id": "last_stair", "encounter": [{"type": "rock_golem", "count": 2}, {"type": "crystal_sentry", "count": 2}], "reward": {"coin": 200, "gold_ingot": 1}},
		],
	},
}

## Definition of a dungeon: a fixed one from DUNGEONS, or a cave generated from a landform cell ("cave_<ix>_<iz>", see cave_def).
static func def_of(did: String) -> Dictionary:
	if DUNGEONS.has(did): return DUNGEONS[did]
	if did.begins_with("cave_"):
		var parts := did.split("_")
		if parts.size() == 3 and parts[1].is_valid_int() and parts[2].is_valid_int():
			return cave_def(int(parts[1]), int(parts[2]), _cave_seed)
	return {}

const CAVE_ADJ := 8
const CAVE_NOUN := 8
## Deterministic [adjective, noun] indices of a cave's name (localization keys cave.adj.N / cave.noun.N); [] for fixed dungeons.
static func cave_name_parts(did: String) -> Array:
	if not did.begins_with("cave_"): return []
	var parts := did.split("_")
	if parts.size() != 3 or not parts[1].is_valid_int() or not parts[2].is_valid_int(): return []
	var ix := int(parts[1])
	var iz := int(parts[2])
	return [int(TerrainSampler._lf_hash(_cave_seed, ix, iz, 31) * CAVE_ADJ) % CAVE_ADJ, int(TerrainSampler._lf_hash(_cave_seed, ix, iz, 32) * CAVE_NOUN) % CAVE_NOUN]

static var _cave_seed := 0          # world seed the caves were generated for (set by register_cave; one world per process)

## Landform cells (peaks, mesas, craters) that hide a cave: the mouth sits at the foot of the feature, the chambers 60 m east
## of it. Difficulty grows with the distance from the start: 2 guardians + a wolf boss near home, golems and wardens far away.
static func cave_def(ix: int, iz: int, world_seed: int) -> Dictionary:
	var f := TerrainSampler.landform_cell(world_seed, ix, iz)
	if f.is_empty(): return {}
	var c: Vector2 = f["center"]
	var ang := TAU * TerrainSampler._lf_hash(world_seed, ix, iz, 21)
	var mouth := c + Vector2(cos(ang), sin(ang)) * float(f["radius"]) * 0.8
	var far := c.length()
	var tier := 0 if far < 3000.0 else (1 if far < 9000.0 else 2)
	var guards: Array = [["skeleton", "shadow_wolf"], ["rock_golem", "skeleton"], ["crystal_sentry", "rock_golem"]][tier]
	var boss: String = ["black_alpha_wolf", "ancient_golem", "frost_warden"][tier]
	var loots := [{"coin": 60, "iron_ingot": 3, "bone": 6}, {"coin": 140, "gold_ingot": 1, "crystal": 4}, {"coin": 260, "gold_ingot": 2, "crystal": 8}]
	var rewards := [{"coin": 10}, {"coin": 25, "crystal": 1}, {"coin": 50, "crystal": 2}]
	return {
		"entrance": mouth, "room": mouth + Vector2(60.0, 0.0), "boss": boss, "boss_hp": 160.0 + 140.0 * float(tier),
		"loot": loots[tier], "cave": true,
		"rooms": [
			{"id": "mouth_hall", "encounter": [{"type": guards[0], "count": 2}], "reward": rewards[tier]},
			{"id": "deep_hall", "encounter": [{"type": guards[0], "count": 1}, {"type": guards[1], "count": 2}], "reward": rewards[tier]},
		],
	}

## Registers the cave of a landform cell (entrance marker, doors, exit). Idempotent; called when the landform's chunk is generated.
static func register_cave(sim: Simulation, ix: int, iz: int) -> String:
	_cave_seed = sim.world.world_seed
	var did := "cave_%d_%d" % [ix, iz]
	var d := cave_def(ix, iz, sim.world.world_seed)
	if d.is_empty(): return ""
	var bag: Dictionary = sim.world.flags.get("dungeons", {})
	if bag.has(did): return did
	var e: Vector2 = d["entrance"]
	if TerrainSampler.is_water(sim.world.world_seed, e.x, e.y): return ""
	for i in rooms_of(did).size() + 1:          # every chamber must stand on dry land
		var rc := room_center(did, i)
		if TerrainSampler.is_water(sim.world.world_seed, rc.x, rc.y): return ""
	bag[did] = {"entrance": _ground(sim, e), "cleared": false, "props": true}
	sim.world.flags["dungeons"] = bag
	_place(sim, "dungeon_entrance", bag[did]["entrance"], did)
	var rooms := rooms_of(did)
	for i in rooms.size():
		_place(sim, "dungeon_door", _ground(sim, room_center(did, i) + DOOR_OFFSET), did, i)
	_place(sim, "dungeon_exit", _ground(sim, room_center(did, boss_room_index(did)) + EXIT_OFFSET), did, boss_room_index(did))
	return did

const ROOM_SPACING := 26.0      # metres between consecutive room centres (along +x)
const DOOR_OFFSET := Vector2(9.0, 0.0)
const EXIT_OFFSET := Vector2(-7.0, 0.0)

## Rooms of an encounter dungeon (empty for the classic boss-only dungeons).
static func rooms_of(did: String) -> Array:
	return def_of(did).get("rooms", [])

## Index of the boss hall: right after the last encounter room (0 for boss-only dungeons).
static func boss_room_index(did: String) -> int:
	return rooms_of(did).size()

static func room_center(did: String, index: int) -> Vector2:
	var base: Vector2 = def_of(did)["room"]
	return base + Vector2(ROOM_SPACING * float(index), 0.0)

static func creature_id(did: String, room: int, n: int) -> String:
	return "dg_%s_%d_%d" % [did, room, n]

## Keeps the client informed (HUD "room 2 / 4" banner): emits player state whenever dungeon/room/cleared changes.
func tick(sim: Simulation, _dt: float) -> void:
	if sim.world.tick % 10 != 3: return
	for pid in sim.world.players:
		var player: Dictionary = sim.world.players[pid]
		var did := str(player.get("dungeon", ""))
		var room := int(player.get("dungeon_room", 0))
		var total := rooms_of(did).size() + 1 if not did.is_empty() else 0
		var cleared := false
		if not did.is_empty():
			cleared = room_cleared(sim, did, room) if room < rooms_of(did).size() else bool((sim.world.flags.get("dungeons", {}).get(did, {}) as Dictionary).get("cleared", false))
		var sig := "%s|%d|%d|%s" % [did, room, total, str(cleared)]
		if str(player.get("_dungeon_sig", "")) == sig: continue
		player["_dungeon_sig"] = sig
		sim.emit_event({"type": Ids.EVT_PLAYER_STATE, "player": str(pid), "to": str(pid),
			"fields": {"dungeon": did, "dungeon_room": room, "dungeon_room_total": total, "dungeon_room_cleared": cleared}})

func setup(sim: Simulation) -> void:
	sim.register_command(Ids.CMD_DUNGEON_ENTER, _cmd_enter)
	sim.register_command(Ids.CMD_DUNGEON_EXIT, _cmd_exit)
	sim.register_command(Ids.CMD_DUNGEON_ADVANCE, _cmd_advance)
	ensure_world(sim)

## Creates every dungeon's entrance marker, door and exit structures that do not exist yet. Idempotent, so worlds
## saved before a dungeon (or its doors/exits) existed get them on load.
static func ensure_world(sim: Simulation) -> void:
	_cave_seed = sim.world.world_seed
	var bag: Dictionary = sim.world.flags.get("dungeons", {})
	for did in DUNGEONS:
		var d: Dictionary = DUNGEONS[did]
		var e: Vector2 = d["entrance"]
		if not bag.has(did):
			bag[did] = {"entrance": Vector3(e.x, TerrainSampler.height_at(sim.world.world_seed, e.x, e.y), e.y), "cleared": false}
			_place(sim, "dungeon_entrance", bag[did]["entrance"], str(did))
		var state: Dictionary = bag[did]
		if not bool(state.get("props", false)):
			state["props"] = true
			var rooms := rooms_of(str(did))
			for i in rooms.size():
				_place(sim, "dungeon_door", _ground(sim, room_center(str(did), i) + DOOR_OFFSET), str(did), i)
			_place(sim, "dungeon_exit", _ground(sim, room_center(str(did), boss_room_index(str(did))) + EXIT_OFFSET), str(did), boss_room_index(str(did)))
	sim.world.flags["dungeons"] = bag
	if not sim.world.flags.has("starter_ruins"):
		sim.world.flags["starter_ruins"] = bag.get("starter_ruins", {})

static func _ground(sim: Simulation, p: Vector2) -> Vector3:
	return Vector3(p.x, TerrainSampler.height_at(sim.world.world_seed, p.x, p.y), p.y)

static func _place(sim: Simulation, building_id: String, pos: Vector3, did: String, room: int = 0) -> void:
	var sid := sim.world.new_id("s")
	sim.world.structures[sid] = {
		"id": sid, "building_id": building_id, "type": building_id,
		"owner": "", "pos": pos, "yaw": 0.0, "hp": 999,
		"dungeon_id": did, "dungeon_room": room, "born_tick": sim.world.tick, "map_id": 1, "harvest": 0, "last_produce_tick": sim.world.tick
	}
	sim.emit_event({"type": Ids.EVT_STRUCTURE_PLACED, "structure": sim.world.structures[sid].duplicate(true)})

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
	if chosen.is_empty() or def_of(chosen).is_empty():
		return Simulation.fail("too_far")
	var def: Dictionary = def_of(chosen)
	var room: Vector2 = def["room"]
	player["dungeon"] = chosen
	player["dungeon_room"] = 0
	player["pos"] = Vector3(room.x, TerrainSampler.height_at(sim.world.world_seed, room.x, room.y) + 0.5, room.y)
	if not rooms_of(chosen).is_empty():
		_spawn_room(sim, chosen, 0)
		sim.emit_event({"type": Ids.EVT_PLAYER_TELEPORT, "player": pid, "pos": player["pos"], "yaw": player.get("yaw", 0.0), "to": pid})
		sim.emit_event({"type": "toast", "player": pid, "text": "Entered " + chosen.replace("_", " "), "to": pid})
		return Simulation.ok()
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

## Spawns the guardians of encounter room `index` (or the boss when `index` is the boss hall). Idempotent.
static func _spawn_room(sim: Simulation, did: String, index: int) -> void:
	var rooms := rooms_of(did)
	var center := room_center(did, index)
	var ground := _ground(sim, center)
	if index >= rooms.size():
		var boss_id := "boss_" + did
		var state: Dictionary = sim.world.flags.get("dungeons", {}).get(did, {})
		if bool(state.get("cleared", false)) or sim.world.creatures.has(boss_id): return
		var def: Dictionary = def_of(did)
		var bhp := float(def.get("boss_hp", 100))
		sim.world.creatures[boss_id] = {
			"id": boss_id, "type": str(def.get("boss", "shadow_wolf")), "pos": ground + Vector3(4, 0.5, 0), "hp": bhp, "max_hp": bhp,
			"alive": true, "owner": "", "dungeon_boss": true, "dungeon": did, "dungeon_room": index, "boss": true
		}
		sim.emit_event({"type": Ids.EVT_CREATURE_SPAWNED, "creature": sim.world.creatures[boss_id].duplicate(true)})
		return
	var n := 0
	for group in (rooms[index] as Dictionary).get("encounter", []):
		for k in int((group as Dictionary).get("count", 1)):
			var cid := creature_id(did, index, n)
			n += 1
			if sim.world.creatures.has(cid): continue
			var ctype := str((group as Dictionary).get("type", "skeleton"))
			var hp := float(sim.data.get_def("creatures", ctype).get("hp", 30))
			var angle := TAU * float(n) / float(maxi(1, _encounter_size(rooms[index] as Dictionary)))
			sim.world.creatures[cid] = {
				"id": cid, "type": ctype, "pos": ground + Vector3(cos(angle) * 4.5, 0.5, sin(angle) * 4.5), "hp": hp, "max_hp": hp,
				"alive": true, "owner": "", "dungeon": did, "dungeon_room": index
			}
			sim.emit_event({"type": Ids.EVT_CREATURE_SPAWNED, "creature": sim.world.creatures[cid].duplicate(true)})

static func _encounter_size(room: Dictionary) -> int:
	var total := 0
	for group in room.get("encounter", []): total += int((group as Dictionary).get("count", 1))
	return total

## True when room `index` was entered (its guardians exist) and every one of them is dead.
static func room_cleared(sim: Simulation, did: String, index: int) -> bool:
	var rooms := rooms_of(did)
	if index >= rooms.size(): return false
	var total := _encounter_size(rooms[index] as Dictionary)
	if total <= 0: return true
	for n in total:
		var c: Dictionary = sim.world.creatures.get(creature_id(did, index, n), {})
		if c.is_empty() or bool(c.get("alive", true)) and float(c.get("hp", 1.0)) > 0.0: return false
	return true

func _cmd_advance(sim: Simulation, pid: String, _cmd: Dictionary) -> Dictionary:
	return advance(sim, pid)

## Opens the sealed door of the player's current room and moves them to the next one.
static func advance(sim: Simulation, pid: String) -> Dictionary:
	var player: Dictionary = sim.world.players[pid]
	var did := str(player.get("dungeon", ""))
	if did.is_empty(): return Simulation.fail("not_inside")
	var rooms := rooms_of(did)
	var index := int(player.get("dungeon_room", 0))
	if index >= rooms.size(): return Simulation.fail("last_room")
	if not room_cleared(sim, did, index):
		sim.emit_event({"type": "toast", "player": pid, "text": "The door is sealed. Defeat the guardians first.", "to": pid})
		return Simulation.fail("room_not_cleared")
	# Room reward: once per player per room (re-entering must not mint it again).
	var claimed: Dictionary = player.get("dungeon_rooms_cleared", {})
	var key := "%s:%d" % [did, index]
	if not bool(claimed.get(key, false)):
		claimed[key] = true
		player["dungeon_rooms_cleared"] = claimed
		var reward: Dictionary = (rooms[index] as Dictionary).get("reward", {})
		for item_id in reward: InventoryOps.add(player["inv"], str(item_id), int(reward[item_id]))
		if not reward.is_empty():
			sim.emit_event({"type": Ids.EVT_INVENTORY, "player": pid, "inv": player["inv"].duplicate(true), "hotbar": player.get("hotbar", []).duplicate(true), "to": pid})
	index += 1
	player["dungeon_room"] = index
	_spawn_room(sim, did, index)
	var c := room_center(did, index)
	player["pos"] = Vector3(c.x, TerrainSampler.height_at(sim.world.world_seed, c.x, c.y) + 0.5, c.y)
	sim.emit_event({"type": Ids.EVT_PLAYER_TELEPORT, "player": pid, "pos": player["pos"], "yaw": player.get("yaw", 0.0), "to": pid})
	sim.emit_event({"type": "toast", "player": pid, "text": "The door opens..." if index < rooms.size() else "The boss hall.", "to": pid})
	return Simulation.ok()

## Used by the exit structure: same as the exit command.
static func leave(sim: Simulation, pid: String) -> Dictionary:
	return DungeonSystem.new()._cmd_exit(sim, pid, {})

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
				var loot: Dictionary = def_of(did).get("loot", {})
				for item_id in loot:
					InventoryOps.add(player["inv"], str(item_id), int(loot[item_id]))
			sim.emit_event({"type": Ids.EVT_INVENTORY, "player": pid, "inv": player["inv"].duplicate(true), "hotbar": player.get("hotbar", []).duplicate(true), "to": pid})
	var entrance: Vector3 = sim.world.flags.get("dungeons", {}).get(did, {}).get("entrance", sim.spawn_point())
	player["dungeon"] = ""
	player["dungeon_room"] = 0
	player["pos"] = entrance + Vector3(2, 0, 0)
	player["pos"].y = TerrainSampler.height_at(sim.world.world_seed, player["pos"].x, player["pos"].z)
	sim.emit_event({"type": Ids.EVT_PLAYER_TELEPORT, "player": pid, "pos": player["pos"], "yaw": player.get("yaw", 0.0), "to": pid})
	return Simulation.ok()
