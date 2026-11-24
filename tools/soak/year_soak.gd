# STATUS: DONE
# PHASE: 9
# DEPENDS: sim/simulation.gd, core/ids.gd
# SPEC: Soak test. An AI "player" (utility bot) lives N in-game days headless: gathers, crafts, eats, fights, builds, farms, shops,
#   wanders, dies and respawns. Every second it checks invariants (finite numbers, no negative stacks, bounded entity counts,
#   stuck detection, vitals) and writes findings to docs/team/SOAK_REPORT.md. Run:
#   godot --headless --path . -s tools/soak/year_soak.gd -- days=365 seed=1 persona=balanced out=docs/team/SOAK_REPORT.md
extends SceneTree

var sim: Simulation
var pid := "soak"
var rng := RandomNumberGenerator.new()
var findings: Dictionary = {}      # key -> {"count", "first_day", "note"}
var stats := {"deaths": 0, "gathers": 0, "crafts": 0, "kills": 0, "builds": 0, "eats": 0, "drinks": 0, "plants": 0, "sells": 0, "cmd_fail": {}, "stuck": 0}
var days := 365
var budget_min := 100
var persona := "balanced"
var companions: Array = []   # ai=friend,enemy -> extra AI players spawned next to the tester
var out_path := "docs/team/SOAK_REPORT.md"
var _target := Vector3.ZERO
var _last_pos := Vector3.ZERO
var _still := 0
var _wall_start := 0
var _max_nodes := 0
var _max_creatures := 0
var _max_structs := 0
var _day_log: Array = []
var _bad_nodes: Dictionary = {}
var _events_seen: Dictionary = {}
var _mem_first := 0
const PROGRESS := ["stick", "plank", "rope", "stone_axe", "stone_pickaxe", "bandage", "iron_ingot", "iron_pickaxe", "iron_axe", "copper_ingot", "iron_sword", "stone_sword"]

func _note(key: String, note: String) -> void:
	var day := int(sim.world.tick / 24000.0) if sim != null else 0
	if not findings.has(key): findings[key] = {"count": 0, "first_day": day, "note": note}
	findings[key]["count"] += 1

func _p() -> Dictionary: return sim.world.players[pid]
func _cmd(c: Dictionary) -> Dictionary:
	var r := sim.submit(pid, c)
	if not bool(r.get("ok", false)):
		var k := "%s:%s" % [c.get("type", "?"), r.get("error", "?")]
		stats["cmd_fail"][k] = int(stats["cmd_fail"].get(k, 0)) + 1
	return r

func _init() -> void:
	var seed_v := 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("days="): days = int(a.substr(5))
		elif a.begins_with("seed="): seed_v = int(a.substr(5))
		elif a.begins_with("persona="): persona = a.substr(8)
		elif a.begins_with("out="): out_path = a.substr(4)
		elif a.begins_with("budget="): budget_min = int(a.substr(7))
		elif a.begins_with("ai="): companions = a.substr(3).split(",", false)
	rng.seed = seed_v
	var data := GameData.new()
	if not data.load_all(): push_error("data failed"); quit(1); return
	sim = Simulation.new(data)
	sim.add_player(pid, "Soak", "female" if seed_v % 2 == 0 else "male")
	sim.step()
	AiBrain.table(sim)[pid] = AiBrain.new_state("neutral", "", 1)
	for spec in companions:                       # "friend", "enemy" ... AI players that share the world with the tester
		AiPlayerSystem.spawn(sim, pid, str(spec))
	_wall_start = Time.get_ticks_msec()
	_run()
	_write_report()
	quit(0)

func _run() -> void:
	var total_ticks := int(days * 1200.0 * Simulation.TICK_RATE)
	var tick_budget_ms := budget_min * 60 * 1000
	var per_second := Simulation.TICK_RATE
	var seconds := 0
	while sim.world.tick < total_ticks:
		for i in per_second: sim.step()
		seconds += 1
		for ev in sim.drain_events():
			var et := str((ev as Dictionary).get("type", "?"))
			_events_seen[et] = int(_events_seen.get(et, 0)) + 1
		# the bot is an AI player now: AiPlayerSystem + AiBrain play it every tick (same code that drives in-game friends/enemies)
		stats["deaths"] = int(_events_seen.get(Ids.EVT_PLAYER_DIED, 0))
		if seconds % 60 == 0: _invariants(seconds)
		if seconds % 1200 == 0:
			var d := seconds / 1200
			_day_log.append("day %d hp=%.0f food=%.0f water=%.0f lvl=%d inv=%d nodes=%d creatures=%d structs=%d mem=%dMB wall=%ds" % [d, float(_p().get("hp", 0)), float(_p().get("food", 0)), float(_p().get("water", 0)), int(_p().get("level", 1)), _p()["inv"].size(), sim.world.nodes.size(), sim.world.creatures.size(), sim.world.structures.size(), OS.get_static_memory_usage() / 1048576, (Time.get_ticks_msec() - _wall_start) / 1000])
		if seconds % 12000 == 0: _write_report()   # partial report every 10 in-game days
		if Time.get_ticks_msec() - _wall_start > tick_budget_ms:
			_note("soak_time_budget", "Stopped at day %d of %d: wall-clock budget exhausted (sim speed %.0f ticks/s)" % [seconds / 1200, days, float(sim.world.tick) / maxf(1.0, (Time.get_ticks_msec() - _wall_start) / 1000.0)])
			break

func _invariants(seconds: int) -> void:
	var p := _p()
	var pos: Vector3 = p["pos"]
	if not (is_finite(pos.x) and is_finite(pos.y) and is_finite(pos.z)): _note("player_pos_nonfinite", "player position NaN/inf")
	if absf(pos.x) > 6000 or absf(pos.z) > 6000: _note("player_out_of_world", "player at %s" % pos)
	for k in ["hp", "food", "water", "stamina"]:
		var v := float(p.get(k, 0.0))
		if not is_finite(v): _note("vital_nonfinite_" + k, k + " not finite")
		elif v < -0.01 or v > 1000.0: _note("vital_range_" + k, "%s out of range: %s" % [k, v])
	for item in p["inv"]:
		var n := int(p["inv"][item])
		if n < 0: _note("negative_stack", "%s=%d" % [item, n])
		if not sim.data.has_def("items", str(item)): _note("unknown_item_in_inventory", str(item))
	_max_nodes = maxi(_max_nodes, sim.world.nodes.size())
	_max_creatures = maxi(_max_creatures, sim.world.creatures.size())
	_max_structs = maxi(_max_structs, sim.world.structures.size())
	if sim.world.nodes.size() > 6000: _note("node_count_runaway", "nodes=%d" % sim.world.nodes.size())
	if sim.world.creatures.size() > 3000: _note("creature_count_runaway", "creatures=%d" % sim.world.creatures.size())
	if p["inv"].size() > 400: _note("inventory_slots_runaway", "kinds=%d" % p["inv"].size())
	for cid in sim.world.creatures:
		var c: Dictionary = sim.world.creatures[cid]
		var cp: Vector3 = c.get("pos", Vector3.ZERO)
		if not (is_finite(cp.x) and is_finite(cp.z)): _note("creature_pos_nonfinite", str(c.get("type_id", cid))); break
		if is_finite(float(c.get("hp", 1.0))) == false: _note("creature_hp_nonfinite", str(cid)); break
	var dest: Array = AiBrain.table(sim).get(pid, {}).get("dest", [])
	_target = Vector3(float(dest[0]), 0.0, float(dest[1])) if dest.size() == 2 else pos
	if (pos - _last_pos).length() < 0.05 and _target.distance_to(pos) > 3.0: _still += 1
	else: _still = 0
	_last_pos = pos
	if _still >= 3: _note("bot_stuck_while_walking", "stood still >3 min with a target %.0f m away at %s" % [_target.distance_to(pos), pos]); stats["stuck"] += 1; _still = 0

func _random_target() -> Vector3:
	var p: Vector3 = _p()["pos"]
	var an := rng.randf() * TAU
	return p + Vector3(cos(an) * 60.0, 0, sin(an) * 60.0)

func _ai_stats() -> Dictionary:
	return AiBrain.table(sim).get(pid, {}).get("stats", {})

func _write_report() -> void:
	var secs := maxf(1.0, (Time.get_ticks_msec() - _wall_start) / 1000.0)
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	var sim_days := float(sim.world.tick) / (1200.0 * Simulation.TICK_RATE)
	f.store_line("# Soak report (bot lives %d requested in-game days)\n" % days)
	f.store_line("Generated by `tools/soak/year_soak.gd` (headless, no phone, no rendering). Persona: `%s`.\n" % persona)
	f.store_line("- Simulated: **%.1f in-game days** in %.0f s wall time (%.0f ticks/s)" % [sim_days, secs, float(sim.world.tick) / secs])
	f.store_line("- Player: level %d, hp %.0f, alive=%s" % [int(_p().get("level", 1)), float(_p().get("hp", 0)), str(float(_p().get("hp", 0)) > 0)])
	var ai := _ai_stats()
	f.store_line("- Bot (AiBrain, neutral): gathers %d, crafts %d, kills %d, builds %d, eats %d, drinks %d, stuck-resets %d, deaths %d" % [int(ai.get("gathers", 0)), int(ai.get("crafts", 0)), int(ai.get("kills", 0)), int(ai.get("builds", 0)), int(ai.get("eats", 0)), int(ai.get("drinks", 0)), int(ai.get("stuck", 0)), stats["deaths"]])
	f.store_line("- Goal ladder progress: %d / %d  (%s)" % [int(AiBrain.table(sim).get(pid, {}).get("goal", 0)), AiBrain.GOALS.size(), ", ".join(AiBrain.GOALS.slice(0, int(AiBrain.table(sim).get(pid, {}).get("goal", 0))))])
	for ai_id in AiBrain.table(sim):
		if ai_id == pid: continue
		var st: Dictionary = AiBrain.table(sim)[ai_id]
		f.store_line("- AI %s (%s): %s" % [sim.world.players.get(ai_id, {}).get("name", ai_id), st["stance"], str(st["stats"]).left(240)])
	f.store_line("- Peak entities: nodes %d, creatures %d, structures %d\n" % [_max_nodes, _max_creatures, _max_structs])
	f.store_line("## Findings (invariant violations)\n")
	if findings.is_empty(): f.store_line("None detected.\n")
	for k in findings:
		f.store_line("- **%s** x%d (first day %d): %s" % [k, findings[k]["count"], findings[k]["first_day"], findings[k]["note"]])
	f.store_line("\n## Event counts\n")
	var evs: Array = _events_seen.keys()
	evs.sort_custom(func(a, b): return _events_seen[a] > _events_seen[b])
	for k in evs.slice(0, 20): f.store_line("- `%s` x%d" % [k, _events_seen[k]])
	f.store_line("\n## Most frequent rejected commands (not necessarily bugs)\n")
	var fail_map: Dictionary = ai.get("fails", {})
	var fails: Array = fail_map.keys()
	fails.sort_custom(func(a, b): return fail_map[a] > fail_map[b])
	for k in fails.slice(0, 25): f.store_line("- `%s` x%d" % [k, fail_map[k]])
	f.store_line("\n## Daily log (every in-game day)\n")
	for l in _day_log: f.store_line("- " + l)
	f.close()
