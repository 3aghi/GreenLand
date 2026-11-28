# STATUS: DONE
# PHASE: 9
# DEPENDS: sim/simulation.gd, player counters (kills, tamed, gathered, discoveries, dungeons_cleared), data/world.json landmarks
# SPEC: Discovery journal / Codex (idea #3 of docs/team/IDEAS_ROADMAP.md). Five categories - creatures (first kill/tame),
#   materials (first time held/gathered), biomes (exploration discoveries), places (walk within 30 m of a world landmark) and
#   dungeons (cleared). Each first discovery pays XP and emits "codex_entry"; every 25 % of a category pays a milestone reward
#   (data/modules/world_codex.json). player["codex"] = {"seen": {"cat:id": true}, "milestones": {"cat:25": true}} is mirrored to
#   the client through EVT_PLAYER_STATE; catalog() lists what exists so UI can show "?" for undiscovered entries.
class_name CodexSystem
extends SimSystem

const CHECK_EVERY_TICKS := 40
const PLACE_REACH_M := 30.0
const CATEGORIES := ["creatures", "materials", "biomes", "places", "dungeons", "regions", "landforms"]
const LANDFORM_KINDS := ["peak", "mesa", "valley", "crater", "terrace", "river", "pond", "summit", "ridge", "cave", "cave_cleared"]
const MAX_EXPLORED := 400

## {category: [ids]} of everything that can be discovered.
static func catalog(data: GameData) -> Dictionary:
	var out := {"creatures": [], "materials": [], "biomes": [], "places": [], "dungeons": [], "regions": [], "landforms": LANDFORM_KINDS.duplicate()}
	for r in WorldDef.shared().regions(): out["regions"].append(str(r["id"]))
	for id in data.table("creatures"):
		var def: Dictionary = data.get_def("creatures", str(id))
		if not def.has("name_key") or bool(def.get("codex_hidden", false)) or str(id).begins_with("gl_hidden"): continue
		out["creatures"].append(str(id))
	for id in data.table("items"):
		if str(data.get_def("items", str(id)).get("category", "")) == "material": out["materials"].append(str(id))
	for id in data.table("biomes"): out["biomes"].append(str(id))
	for l in WorldDef.shared().landmarks():
		if str(l["kind"]) != "beacon" and str(l["kind"]) != "dungeon": out["places"].append(str(l["id"]))
	for id in DungeonSystem.DUNGEONS: out["dungeons"].append(str(id))
	return out

func tick(sim: Simulation, _dt: float) -> void:
	if sim.world.tick % CHECK_EVERY_TICKS != 11: return
	for pid in sim.world.players:
		var player: Dictionary = sim.world.players[pid]
		if not bool(player.get("online", true)): continue
		scan(sim, str(pid), player)

## Explorer rank 0..5 from the number of region + landform discoveries (thresholds 0, 6, 15, 28, 45, 60).
const RANK_STEPS := [0, 6, 15, 28, 45, 60]
static func explorer_count(player: Dictionary) -> int:
	var n := 0
	for key in (player.get("codex", {}) as Dictionary).get("seen", {}):
		if str(key).begins_with("regions:") or str(key).begins_with("landforms:"): n += 1
	return n

static func explorer_rank(count: int) -> int:
	var r := 0
	for i in RANK_STEPS.size(): if count >= int(RANK_STEPS[i]): r = i
	return r

## Detects new discoveries for one player. Public so tests and quests can call it directly.
func scan(sim: Simulation, pid: String, player: Dictionary) -> int:
	var codex: Dictionary = player.get("codex", {"seen": {}, "milestones": {}})
	var seen: Dictionary = codex["seen"]
	var fresh: Array = []
	var kills: Dictionary = player.get("kills", {})
	var tamed: Dictionary = player.get("tamed", {})
	for c in kills: if int(kills[c]) > 0: _mark(seen, "creatures:" + str(c), fresh)
	for c in tamed: if int(tamed[c]) > 0: _mark(seen, "creatures:" + str(c), fresh)
	var inv: Dictionary = player.get("inv", {})
	# Items the player already carried at the first scan (starting kit) are not discoveries;
	# they count once gathered/harvested, or when a different item arrives (loot, shop, craft).
	if not codex.has("baseline"):
		var base: Dictionary = {}
		for item in inv: if int(inv[item]) > 0 and not seen.has("materials:" + str(item)): base[str(item)] = true
		codex["baseline"] = base
		player["codex"] = codex
	var baseline: Dictionary = codex["baseline"]
	for item in inv:
		if int(inv[item]) <= 0 or baseline.has(str(item)): continue
		_mark(seen, "materials:" + str(item), fresh)
	for item in player.get("gathered", {}): _mark(seen, "materials:" + str(item), fresh)
	for item in player.get("harvested", {}): _mark(seen, "materials:" + str(item), fresh)
	for key in player.get("discoveries", {}):
		if str(key).begins_with("biome:"): _mark(seen, "biomes:" + str(key).trim_prefix("biome:"), fresh)
	for d in player.get("dungeons_cleared", {}): _mark(seen, "dungeons:" + str(d), fresh)
	var pos: Vector3 = player.get("pos", Vector3.ZERO)
	for l in WorldDef.shared().landmarks():
		var kind := str(l["kind"])
		if kind == "beacon" or kind == "dungeon": continue
		var lx := float(l["pos"][0])
		var lz := float(l["pos"][1])
		if absf(pos.x - lx) < PLACE_REACH_M and absf(pos.z - lz) < PLACE_REACH_M and Vector2(pos.x - lx, pos.z - lz).length() <= PLACE_REACH_M:
			_mark(seen, "places:" + str(l["id"]), fresh)
	_explore(sim, player, seen, fresh)
	if fresh.is_empty(): return 0
	var cfg: Dictionary = sim.data.get_def("codex_config", "main")
	var xp_each := int(cfg.get("xp_per_entry", 4))
	player["xp"] = int(player.get("xp", 0)) + xp_each * fresh.size()
	player["codex"] = codex
	for key in fresh: sim.emit_event({"type": "codex_entry", "player": pid, "entry": key, "to": pid})
	_milestones(sim, pid, player, codex, cfg)
	sim.emit_event({"type": Ids.EVT_PLAYER_STATE, "player": pid, "fields": {"codex": codex.duplicate(true)}, "to": pid})
	return fresh.size()

func _mark(seen: Dictionary, key: String, fresh: Array) -> void:
	if not seen.has(key):
		seen[key] = true
		fresh.append(key)

func _milestones(sim: Simulation, pid: String, player: Dictionary, codex: Dictionary, cfg: Dictionary) -> void:
	var catalog_now := catalog(sim.data)
	var seen: Dictionary = codex["seen"]
	var done: Dictionary = codex["milestones"]
	for cat in catalog_now:
		var total := (catalog_now[cat] as Array).size()
		if total == 0: continue
		var have := 0
		for id in catalog_now[cat]: if seen.has("%s:%s" % [cat, id]): have += 1
		for step in cfg.get("milestones", []):
			var pct := int(step["pct"])
			var key := "%s:%d" % [cat, pct]
			if done.has(key) or have * 100 < pct * total: continue
			done[key] = true
			var reward: Dictionary = step.get("reward", {})
			for item in reward: InventoryOps.add(player["inv"], str(item), int(reward[item]))
			player["xp"] = int(player.get("xp", 0)) + int(step.get("xp", 0))
			sim.emit_event({"type": "codex_milestone", "player": pid, "category": cat, "pct": pct, "to": pid})
			sim.emit_event({"type": Ids.EVT_INVENTORY, "player": pid, "inv": player["inv"].duplicate(true), "hotbar": player.get("hotbar", []).duplicate(true), "to": pid})


## Explorer's journal: the region under the player, the designed landform / river / pond / summit / ridge they stand in and any
## cave mouth they reach. Landform cells also go into player["explored"] ("cell:ix:iz" -> kind) so the world map can mark them.
func _explore(sim: Simulation, player: Dictionary, seen: Dictionary, fresh: Array) -> void:
	var pos: Vector3 = player.get("pos", Vector3.ZERO)
	if not str(player.get("dungeon", "")).is_empty():
		if str(player["dungeon"]).begins_with("cave_"): _mark(seen, "landforms:cave", fresh)
		return
	var ws := sim.world.world_seed
	var region := TerrainSampler.region_at(ws, pos.x, pos.z)
	if region != "": _mark(seen, "regions:" + region, fresh)
	var explored: Dictionary = player.get("explored", {})
	var size_before := explored.size()
	var lt := TerrainSampler.landform_tint(ws, pos.x, pos.z)
	if lt.y >= 0.5:
		var names := {TerrainSampler.LF_PEAK: "peak", TerrainSampler.LF_MESA: "mesa", TerrainSampler.LF_VALLEY: "valley", TerrainSampler.LF_CRATER: "crater", TerrainSampler.LF_TERRACE: "terrace"}
		var kind: String = names.get(int(lt.x), "")
		if kind != "":
			_mark(seen, "landforms:" + kind, fresh)
			var key := "cell:%d:%d" % [floori(pos.x / TerrainSampler.LF_CELL), floori(pos.z / TerrainSampler.LF_CELL)]
			if not explored.has(key) and explored.size() < MAX_EXPLORED: explored[key] = kind
	if TerrainSampler.river_at(ws, pos.x, pos.z) > 0.4:
		_mark(seen, "landforms:river", fresh)
		var rkey := "cell:%d:%d" % [floori(pos.x / TerrainSampler.LF_CELL), floori(pos.z / TerrainSampler.LF_CELL)]
		if explored.get(rkey, "") == "valley" or not explored.has(rkey): if explored.size() < MAX_EXPLORED: explored[rkey] = "river"
	elif TerrainSampler.is_water(ws, pos.x, pos.z) and TerrainSampler.island_index_at(ws, pos.x, pos.z) >= 0 and TerrainSampler.coast_distance_at(ws, pos.x, pos.z) > 150.0:
		_mark(seen, "landforms:pond", fresh)
	if pos.y > 26.0: _mark(seen, "landforms:summit", fresh)
	if TerrainSampler.ridge_at(ws, pos.x, pos.z) > 0.5 and pos.y > 3.0: _mark(seen, "landforms:ridge", fresh)
	for did in sim.world.flags.get("dungeons", {}):
		if not str(did).begins_with("cave_"): continue
		var e: Vector3 = sim.world.flags["dungeons"][did].get("entrance", Vector3.INF)
		if Vector2(pos.x - e.x, pos.z - e.z).length() <= PLACE_REACH_M:
			_mark(seen, "landforms:cave", fresh)
			var ck := "cave:%s" % did
			if not explored.has(ck) and explored.size() < MAX_EXPLORED: explored[ck] = "cave"
	for d in player.get("dungeons_cleared", {}):
		if str(d).begins_with("cave_"): _mark(seen, "landforms:cave_cleared", fresh)
	if explored.size() != size_before:
		player["explored"] = explored
		sim.emit_event({"type": Ids.EVT_PLAYER_STATE, "player": str(player.get("id", "")), "fields": {"explored": explored.duplicate(true)}, "to": str(player.get("id", ""))})
