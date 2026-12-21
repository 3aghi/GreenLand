# STATUS: DONE
# PHASE: 0
# DEPENDS: src/sim/world_state.gd, src/sim/sim_system.gd, src/core/game_data.gd, src/core/ids.gd
# SPEC: The authoritative game logic container. Runs on the host in all three modes (offline
#   single player, LAN host, dedicated online server). Input is submit(player_id, command);
#   output is a stream of events (drain_events) plus snapshot(). It never touches Nodes, UI,
#   sockets or the filesystem. Fixed timestep: advance(dt) runs 0..N ticks of Simulation.TICK_DT.
# API:
#   func advance(dt: float) -> void
#   func submit(player_id: String, cmd: Dictionary) -> Dictionary    # {"ok": bool, "error": String}
#   func drain_events() -> Array
#   func snapshot() -> Dictionary
#   func add_player(player_id: String, player_name: String) -> Dictionary
#   func spawn_node(type_id: String, pos: Vector3) -> String
#   func emit_event(ev: Dictionary) -> void
#   func register_command(type: String, handler: Callable) -> void
class_name Simulation
extends RefCounted

const TICK_RATE := 20
const TICK_DT := 1.0 / 20.0
const MAX_STEPS_PER_ADVANCE := 5

var data: GameData
var world: WorldState
var rng := RandomNumberGenerator.new()

var _systems: Array = []
var _handlers: Dictionary = {}
var _events: Array = []
var _accum: float = 0.0

func _init(p_data: GameData, p_world: WorldState = null) -> void:
	data = p_data
	world = p_world if p_world != null else WorldState.new()
	rng.seed = world.world_seed
    # Registration order = tick order. New systems are appended here by the AI that writes them.
	add_system(TimeSystem.new())
	add_system(MovementSystem.new())
	add_system(ProgressionSystem.new())
	add_system(SurvivalSystem.new())
	add_system(GatherSystem.new())
	add_system(InventorySystem.new())
	add_system(BuildingSystem.new())
	add_system(CraftingSystem.new())
	add_system(CookingSystem.new())
	add_system(StorageSystem.new())
	add_system(EquipmentSystem.new())
	add_system(StatusEffectSystem.new())
	add_system(WorldGrowthSystem.new())
	add_system(SpawnSystem.new())
	add_system(CreatureAISystem.new())
	add_system(SeaRaidSystem.new())
	add_system(TamingSystem.new())
	add_system(CombatSystem.new())
	add_system(LootPileSystem.new())
	add_system(FarmingSystem.new())
	add_system(AbilitySystem.new())
	add_system(PetSystem.new())
	add_system(PetEvolutionSystem.new())
	add_system(PvpSystem.new())
	add_system(BeaconSystem.new())
	add_system(WeatherSystem.new())
	add_system(QuestSystem.new())
	add_system(NPCSystem.new())
	add_system(SettlementSystem.new())
	add_system(TradeSystem.new())
	add_system(FishingSystem.new())
	add_system(VehicleSystem.new())
	add_system(SeaTravelSystem.new())
	add_system(VesselSystem.new())
	add_system(HabitatSystem.new())
	add_system(EnchantSystem.new())
	add_system(UpgradeSystem.new())
	add_system(ExplorationSystem.new())
	add_system(DungeonSystem.new())
	add_system(ChatSystem.new())
	add_system(MagicSystem.new())
	add_system(ClanSystem.new())
	add_system(MapSystem.new())
	add_system(BossSystem.new())
	add_system(TutorialSystem.new())
	_load_module_systems()

## Auto-registers every script in src/sim/modules/ that extends SimSystem (file names sorted). Parallel authors
## drop a new file there instead of editing this list. In exported builds files are listed as *.gd.remap.
func _load_module_systems() -> void:
	var dir := DirAccess.open("res://src/sim/modules")
	if dir == null: return
	var files := Array(dir.get_files())
	files.sort()
	for file_name in files:
		var name_str := str(file_name).trim_suffix(".remap")
		if not (name_str.ends_with(".gd") or name_str.ends_with(".gdc")): continue
		var script = load("res://src/sim/modules/" + (name_str.trim_suffix(".gdc") + ".gd" if name_str.ends_with(".gdc") else name_str))
		if script == null or not script.can_instantiate(): continue
		var instance = script.new()
		if instance is SimSystem: add_system(instance)

static func ok(extra: Dictionary = {}) -> Dictionary:
	var result := {"ok": true}
	result.merge(extra)
	return result

static func fail(reason: String) -> Dictionary:
	return {"ok": false, "error": reason}

func add_system(system: SimSystem) -> void:
	_systems.append(system)
	system.setup(self)

func register_command(type: String, handler: Callable) -> void:
	_handlers[type] = handler

func emit_event(ev: Dictionary) -> void:
	ev["tick"] = world.tick
	_events.append(ev)

func drain_events() -> Array:
	var out := _events
	_events = []
	return out

func advance(dt: float) -> void:
	_accum += dt
	var steps := 0
	while _accum >= TICK_DT and steps < MAX_STEPS_PER_ADVANCE:
		_accum -= TICK_DT
		step()
		steps += 1
	if steps == MAX_STEPS_PER_ADVANCE:
		_accum = 0.0

func step() -> void:
	world.tick += 1
	for s in _systems:
		s.tick(self, TICK_DT)

func submit(player_id: String, cmd: Dictionary) -> Dictionary:
	if not world.players.has(player_id):
		return fail("unknown_player")
	var type := str(cmd.get("type", ""))
	if not _handlers.has(type):
		return fail("unknown_command")
	var bad := _bad_args(cmd)
	if bad != "":
		return fail("bad_args")
	var handler: Callable = _handlers[type]
	var result = handler.call(self, player_id, cmd)
	if typeof(result) != TYPE_DICTIONARY:
		return fail("handler_error")
	return result

## Argument type guard: handlers use int()/bool()/str() on these keys and crash on null/arrays/dicts.
const _NUMBER_KEYS := ["count", "amount", "level", "yaw", "seq", "x", "z", "map_id"]
const _STRING_KEYS := ["item_id", "recipe_id", "building_id", "node_id", "structure_id", "creature_id", "shop_id", "beacon_id", "dungeon_id", "ability_id", "text", "id", "bag_id", "target_id"]
func _bad_args(cmd: Dictionary) -> String:
	for k in cmd:
		var key := str(k)
		var v: Variant = cmd[k]
		if key in _NUMBER_KEYS and not (v is int or v is float or v is String and str(v).is_valid_float()): return key
		if key in _NUMBER_KEYS and v is float and not is_finite(v): return key
		if key in _STRING_KEYS and not (v is String or v is StringName): return key
		if key == "pos" and not (v is Vector3 and is_finite(v.x) and is_finite(v.y) and is_finite(v.z)): return key
		if key == "enabled" and not (v is bool or v is int): return key
	return ""

func spawn_point() -> Vector3:
	return Vector3(0.0, TerrainSampler.height_at(world.world_seed, 0.0, 0.0), 0.0)

func add_player(player_id: String, player_name: String, gender: String = "male", outfit_id: String = "starter") -> Dictionary:
	var p: Dictionary
	if world.players.has(player_id):
		p = world.players[player_id]
		p["online"] = true
		p["gender"] = "female" if gender == "female" else "male"
		p["outfit"] = outfit_id
	else:
		p = {
			"id": player_id,
			"name": player_name,
			"gender": "female" if gender == "female" else "male",
			"outfit": outfit_id,
			"online": true,
			"pos": spawn_point(),
			"yaw": 0.0,
			"hp": Rules.PLAYER_MAX_HP,
			"food": 90.0,
			"water": 90.0,
			"inv": {},
			"equip": {},
			"show_armor": true,
			"hotbar": [],
			"level": 1,
			"xp": 0,
			"skills": {},
			"last_move_tick": world.tick,
			"map_id": 1,
			"stamina": 100.0,
			"born_tick": world.tick,
		}
		world.players[player_id] = p
		ProgressionSystem.init_new_player(self, p)
	emit_event({"type": Ids.EVT_PLAYER_JOINED, "player": p.duplicate(true)})
	return p

func set_player_online(player_id: String, online: bool) -> void:
	if not world.players.has(player_id):
		return
	world.players[player_id]["online"] = online
	if not online:
		emit_event({"type": Ids.EVT_PLAYER_LEFT, "player": player_id})

func spawn_node(type_id: String, pos: Vector3, map_id: int = 1) -> String:
	var def := data.get_def("resource_nodes", type_id)
	if def.is_empty():
		return ""
	var id := world.new_id("n")
	var hits := int(def.get("hits", 3))
	var node := {
		"id": id,
		"type": type_id,
		"pos": pos,
		"hp": hits,
		"max_hp": hits,
		"alive": true,
		"respawn_tick": 0,
		"map_id": map_id,
	}
	world.nodes[id] = node
	emit_event({"type": Ids.EVT_NODE_SPAWNED, "node": node.duplicate(true)})
	return id

func snapshot() -> Dictionary:
	return world.to_dict().duplicate(true)

func load_snapshot(snap: Dictionary) -> void:
	world = WorldState.from_dict(snap.duplicate(true))
	rng.seed = world.world_seed
