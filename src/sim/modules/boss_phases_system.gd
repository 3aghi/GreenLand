# STATUS: DONE
# PHASE: 8
# DEPENDS: sim/systems/boss_system.gd, sim/systems/creature_ai_system.gd
# SPEC: World bosses (creature.boss == true) fight in three phases (>66 %, >33 %, <=33 % hp). Besides their melee they use a SLAM:
#   the boss picks the nearest player's position, emits EVT_BOSS_TELEGRAPH (a red ring on the ground, `delay` seconds), and when the delay
#   is over everybody still inside the ring takes damage (EVT_BOSS_SLAM). Moving out in time dodges it. Later phases slam faster, with a
#   shorter warning and a bigger ring. Auto-registered module (src/sim/modules).
class_name BossPhasesSystem
extends SimSystem

const THINK_TICKS := 4
const SLAM_RANGE := 14.0                       # a player this close (horizontal) triggers a slam
const PHASE_EDGES := [0.66, 0.33]
const COOLDOWN_S := [7.0, 5.5, 4.0]
const DELAY_S := [1.7, 1.4, 1.0]
const RADIUS_M := [3.5, 4.2, 5.0]
const DAMAGE_MULT := [1.4, 1.6, 1.9]

static func phase_of(hp: float, max_hp: float) -> int:
	var f := hp / maxf(1.0, max_hp)
	if f > PHASE_EDGES[0]: return 1
	if f > PHASE_EDGES[1]: return 2
	return 3

func tick(sim: Simulation, _dt: float) -> void:
	if sim.world.tick % THINK_TICKS != 0: return
	for cid in sim.world.creatures.keys():
		var boss: Dictionary = sim.world.creatures[cid]
		if not bool(boss.get("boss", false)) or not bool(boss.get("alive", true)) or bool(boss.get("tamed", false)): continue
		_think(sim, str(cid), boss)

func _think(sim: Simulation, cid: String, boss: Dictionary) -> void:
	var phase := phase_of(float(boss.get("hp", 1.0)), float(boss.get("max_hp", 1.0)))
	if int(boss.get("boss_phase", 0)) != phase:
		var first := int(boss.get("boss_phase", 0)) == 0
		boss["boss_phase"] = phase
		if not first:
			sim.emit_event({"type": Ids.EVT_BOSS_PHASE, "creature": cid, "phase": phase, "hp_frac": float(boss["hp"]) / maxf(1.0, float(boss["max_hp"]))})
	var pending: Dictionary = boss.get("slam", {})
	if not pending.is_empty():
		if sim.world.tick >= int(pending["land_tick"]): _land(sim, cid, boss, pending)
		return
	if sim.world.tick < int(boss.get("next_slam_tick", 0)): return
	var target := _nearest_player(sim, boss)
	if target.is_empty(): return
	var tpos: Vector3 = sim.world.players[target]["pos"]
	var i := phase - 1
	var delay: float = DELAY_S[i]
	boss["slam"] = {"pos": tpos, "radius": RADIUS_M[i], "land_tick": sim.world.tick + int(delay * Simulation.TICK_RATE), "phase": phase}
	sim.emit_event({"type": Ids.EVT_BOSS_TELEGRAPH, "creature": cid, "pos": tpos, "radius": RADIUS_M[i], "delay": delay, "phase": phase})

func _nearest_player(sim: Simulation, boss: Dictionary) -> String:
	var best := ""
	var best_d := SLAM_RANGE
	var from: Vector3 = boss.get("pos", Vector3.ZERO)
	for pid in sim.world.players:
		var p: Dictionary = sim.world.players[pid]
		if not bool(p.get("online", true)) or float(p.get("hp", 0.0)) <= 0.0 or bool(p.get("in_safe_zone", false)): continue
		if int(p.get("map_id", 1)) != int(boss.get("map_id", 1)): continue
		var pos: Vector3 = p["pos"]
		var d := Vector2(pos.x - from.x, pos.z - from.z).length()
		if d < best_d:
			best_d = d
			best = str(pid)
	return best

func _land(sim: Simulation, cid: String, boss: Dictionary, slam: Dictionary) -> void:
	var phase := int(slam["phase"])
	var centre: Vector3 = slam["pos"]
	var radius := float(slam["radius"])
	var def := sim.data.get_def("creatures", str(boss.get("type", "")))
	var base := float(def.get("damage", 10)) * float(DAMAGE_MULT[phase - 1])
	var hit: Array = []
	for pid in sim.world.players:
		var p: Dictionary = sim.world.players[pid]
		if not bool(p.get("online", true)) or float(p.get("hp", 0.0)) <= 0.0 or bool(p.get("in_safe_zone", false)): continue
		var pos: Vector3 = p["pos"]
		if Vector2(pos.x - centre.x, pos.z - centre.z).length() > radius: continue
		var stats := EquipmentSystem.stats_of(sim, str(pid))
		var damage := maxf(1.0, base - StatusEffectSystem.armor_after_curse(p, float(stats.armor)))
		p["hp"] = maxf(0.0, float(p["hp"]) - damage)
		hit.append(str(pid))
		if float(def.get("curse_s", 0.0)) > 0.0: StatusEffectSystem.apply(sim, str(pid), "cursed", float(def["curse_s"]))
		sim.emit_event({"type": Ids.EVT_PLAYER_HURT, "player": str(pid), "damage": damage, "cause": cid})
		sim.emit_event({"type": Ids.EVT_VITALS, "player": str(pid), "hp": p["hp"], "food": p.get("food", 100), "water": p.get("water", 100), "to": str(pid)})
		if float(p["hp"]) <= 0.0:
			sim.emit_event({"type": Ids.EVT_PLAYER_DIED, "player": str(pid), "cause": cid})
	boss["slam"] = {}
	boss["next_slam_tick"] = sim.world.tick + int(float(COOLDOWN_S[phase - 1]) * Simulation.TICK_RATE)
	sim.emit_event({"type": Ids.EVT_BOSS_SLAM, "creature": cid, "pos": centre, "radius": radius, "hit": hit})
