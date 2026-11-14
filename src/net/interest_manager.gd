# STATUS: DONE
# PHASE: 4
# DEPENDS: net/game_host.gd
# SPEC: Cell/radius relevance filtering for public world events; global events bypass spatial checks.
class_name InterestManager
extends RefCounted

const CELL_SIZE := 32.0
const DEFAULT_RADIUS := 90.0
const GLOBAL_EVENTS := [Ids.EVT_TIME, Ids.EVT_NIGHT_CHANGED, Ids.EVT_WEATHER, Ids.EVT_CHAT]

func filter_events(sim: Simulation, player_id: String, events: Array, radius: float = DEFAULT_RADIUS) -> Array:
	if not sim.world.players.has(player_id): return []
	var player: Dictionary = sim.world.players[player_id]
	var origin: Vector3 = player.get("pos", Vector3.ZERO)
	var origin_cell := Vector2i(floori(origin.x / CELL_SIZE), floori(origin.z / CELL_SIZE))
	var result: Array = []
	for ev in events:
		if str(ev.get("type", "")) in GLOBAL_EVENTS:
			result.append(ev)
			continue
		var position: Variant = _event_position(sim, ev)
		if position == null:
			result.append(ev)
			continue
		var point: Vector3 = position
		var cell := Vector2i(floori(point.x / CELL_SIZE), floori(point.z / CELL_SIZE))
		var cell_radius := ceili(radius / CELL_SIZE)
		if absi(cell.x - origin_cell.x) > cell_radius or absi(cell.y - origin_cell.y) > cell_radius: continue
		if Vector2(origin.x - point.x, origin.z - point.z).length() <= radius: result.append(ev)
	return result

func _event_position(sim: Simulation, ev: Dictionary) -> Variant:
	if ev.get("pos") is Vector3: return ev.pos
	var kind := str(ev.get("type", ""))
	if kind == Ids.EVT_PLAYER_JOINED: return ev.get("player", {}).get("pos", null)
	if kind == Ids.EVT_NODE_SPAWNED: return ev.get("node", {}).get("pos", null)
	if kind == Ids.EVT_CREATURE_SPAWNED: return ev.get("creature", {}).get("pos", null)
	if kind == Ids.EVT_STRUCTURE_PLACED: return ev.get("structure", {}).get("pos", null)
	if ev.has("player") and sim.world.players.has(str(ev.player)): return sim.world.players[str(ev.player)].get("pos", null)
	if ev.has("node") and sim.world.nodes.has(str(ev.node)): return sim.world.nodes[str(ev.node)].get("pos", null)
	if ev.has("creature") and sim.world.creatures.has(str(ev.creature)): return sim.world.creatures[str(ev.creature)].get("pos", null)
	if ev.has("target") and sim.world.creatures.has(str(ev.target)): return sim.world.creatures[str(ev.target)].get("pos", null)
	if ev.has("structure") and sim.world.structures.has(str(ev.structure)): return sim.world.structures[str(ev.structure)].get("pos", null)
	return null
