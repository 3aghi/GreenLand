# STATUS: DONE
# PHASE: 9
# DEPENDS: sim/modules/boss_phases_system.gd (sets creature.boss_phase), sim/systems/creature_ai_system.gd (speed_mult)
# SPEC: Per-boss identity on top of the generic phase/slam module: each boss TYPE has a kit that fires when it enters a
#   new phase: faster movement (speed_mult) and summoned minions (capped, tagged minion_of so the AI and loot treat them
#   as normal hostile creatures). Data lives in KITS so new dungeon bosses only need an entry here.
class_name BossKitsSystem
extends SimSystem

const MAX_MINIONS := 4
const KITS := {
	"black_alpha_wolf": {"speed": [1.0, 1.15, 1.3], "summon": {2: {"type": "shadow_wolf", "count": 2}, 3: {"type": "shadow_wolf", "count": 2}}, "toast": {2: "The Crypt Warden howls — shadows answer!", 3: "The Crypt Warden is enraged!"}},
	"skeleton": {"speed": [1.0, 1.1, 1.25], "summon": {2: {"type": "skeleton", "count": 2}, 3: {"type": "skeleton", "count": 2}}, "toast": {2: "The Bone Lord calls his legion!", 3: "Bones rattle with fury!"}},
	"ancient_golem": {"speed": [1.0, 1.0, 1.2], "toast": {3: "Cracks of light split the golem's body!"}},
	"rock_golem": {"speed": [1.0, 1.1, 1.2]},
	"brown_bear": {"speed": [1.0, 1.15, 1.35], "toast": {3: "The great bear goes berserk!"}},
	"shadow_wolf": {"speed": [1.0, 1.1, 1.2]},
	"frost_warden": {"speed": [1.0, 1.1, 1.25], "summon": {2: {"type": "ice_revenant", "count": 2}, 3: {"type": "ice_revenant", "count": 2}}, "toast": {2: "The Frost Warden calls the drowned cold!", 3: "The vault shudders — the Warden is enraged!"}},
	"crystal_colossus": {"speed": [1.0, 1.0, 1.2], "summon": {2: {"type": "crystal_sentry", "count": 2}}, "toast": {2: "Crystals split from the Colossus and take shape!", 3: "The Colossus blazes with light!"}},
	"star_keeper": {"speed": [1.0, 1.1, 1.3], "summon": {2: {"type": "skeleton", "count": 2}, 3: {"type": "imp", "count": 2}}, "toast": {2: "The Star Keeper summons the old astronomers!", 3: "The stars turn against you!"}},
	"origin_sentinel": {"speed": [1.0, 1.1, 1.3], "summon": {2: {"type": "crystal_sentry", "count": 2}, 3: {"type": "rock_golem", "count": 2}}, "toast": {2: "The Sentinel raises its guard!", 3: "The Origin Sentinel awakens fully!"}},
}

func tick(sim: Simulation, _dt: float) -> void:
	if sim.world.tick % 4 != 2: return
	for cid in sim.world.creatures.keys():
		var boss: Dictionary = sim.world.creatures[cid]
		if not bool(boss.get("boss", false)) or not bool(boss.get("alive", true)): continue
		var kit: Dictionary = KITS.get(str(boss.get("type", "")), {})
		if kit.is_empty(): continue
		var phase := int(boss.get("boss_phase", 0))
		if phase <= int(boss.get("kit_phase", 0)): continue
		boss["kit_phase"] = phase
		var speeds: Array = kit.get("speed", [])
		if phase - 1 < speeds.size(): boss["speed_mult"] = float(speeds[phase - 1])
		var toasts: Dictionary = kit.get("toast", {})
		if toasts.has(phase):
			sim.emit_event({"type": "toast", "text": "toast.boss_%s_%d" % [str(boss.get("type", "")), phase], "args": [], "pos": boss.get("pos", Vector3.ZERO)})
		var summons: Dictionary = kit.get("summon", {})
		if summons.has(phase): summon(sim, str(cid), boss, summons[phase])

static func minion_count(sim: Simulation, boss_id: String) -> int:
	var n := 0
	for cid in sim.world.creatures:
		var c: Dictionary = sim.world.creatures[cid]
		if str(c.get("minion_of", "")) == boss_id and bool(c.get("alive", true)): n += 1
	return n

static func summon(sim: Simulation, boss_id: String, boss: Dictionary, spec: Dictionary) -> int:
	var def := sim.data.get_def("creatures", str(spec.get("type", "")))
	if def.is_empty(): return 0
	var bpos: Vector3 = boss.get("pos", Vector3.ZERO)
	var made := 0
	var count := int(spec.get("count", 2))
	for k in count:
		if minion_count(sim, boss_id) >= MAX_MINIONS: break
		var a := TAU * float(k) / float(maxi(1, count)) + 0.7
		var x := bpos.x + cos(a) * 5.0
		var z := bpos.z + sin(a) * 5.0
		if TerrainSampler.is_water(sim.world.world_seed, x, z): continue
		var id := sim.world.new_id("c")
		var hp := float(def.get("hp", 20))
		var minion := {"id": id, "type": str(spec["type"]), "pos": Vector3(x, TerrainSampler.height_at(sim.world.world_seed, x, z), z), "hp": hp, "max_hp": hp,
			"alive": true, "owner": "", "tamed": false, "map_id": int(boss.get("map_id", 1)), "minion_of": boss_id}
		sim.world.creatures[id] = minion
		sim.emit_event({"type": Ids.EVT_CREATURE_SPAWNED, "creature": minion.duplicate(true)})
		made += 1
	return made
