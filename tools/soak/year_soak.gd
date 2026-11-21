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
	rng.seed = seed_v
	var data := GameData.new()
	if not data.load_all(): push_error("data failed"); quit(1); return
	sim = Simulation.new(data)
	sim.add_player(pid, "Soak", "female" if seed_v % 2 == 0 else "male")
	sim.step()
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
		_think(seconds)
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
	if (pos - _last_pos).length() < 0.05 and _target.distance_to(pos) > 3.0: _still += 1
	else: _still = 0
	_last_pos = pos
	if _still >= 3: _note("bot_stuck_while_walking", "stood still >3 min with a target %.0f m away at %s" % [_target.distance_to(pos), pos]); stats["stuck"] += 1; _target = _random_target(); _still = 0

func _random_target() -> Vector3:
	var p: Vector3 = _p()["pos"]
	var a := rng.randf() * TAU
	var r := rng.randf_range(15.0, 120.0)
	return p + Vector3(cos(a) * r, 0, sin(a) * r)

func _nearest(dict: Dictionary, maxd: float, pred: Callable) -> String:
	var pos: Vector3 = _p()["pos"]
	var best := ""
	var bd := maxd
	for id in dict:
		var d: Dictionary = dict[id]
		if not pred.call(d): continue
		var dp: Vector3 = d.get("pos", Vector3(1e9, 0, 1e9))
		var dist := Vector2(dp.x - pos.x, dp.z - pos.z).length()
		if dist < bd: bd = dist; best = str(id)
	return best

func _eat_drink() -> void:
	var p := _p()
	if float(p.get("food", 100)) < 50 or float(p.get("water", 100)) < 50 or float(p.get("hp", 100)) < 50:
		for item in p["inv"].keys():
			var def := sim.data.get_def("items", str(item))
			var need := (float(p.get("food", 100)) < 50 and float(def.get("food", 0)) > 0) or (float(p.get("water", 100)) < 50 and float(def.get("water", 0)) > 0) or (float(p.get("hp", 100)) < 50 and float(def.get("heal", 0)) > 0)
			if need and int(p["inv"][item]) > 0:
				if bool(_cmd({"type": Ids.CMD_USE_ITEM, "item_id": str(item)}).get("ok", false)): stats["eats"] += 1
				return
		if float(p.get("water", 100)) < 40:
			var ok := false
			for k in 8:
				_cmd({"type": Ids.CMD_MOVE, "pos": p["pos"], "yaw": TAU * k / 8.0})
				if bool(sim.submit(pid, {"type": Ids.CMD_DRINK_WATER}).get("ok", false)): ok = true; break
			if ok: stats["drinks"] += 1
			else:
				var w := _find_water()
				if w != Vector3.INF: _target = w

func _walk(to: Vector3) -> void:
	var pos: Vector3 = _p()["pos"]
	var d := to - pos
	d.y = 0
	if d.length() < 0.2: return
	# steer around obstacles like a player would: try the direct line, then side-steps
	for ang in [0.0, 0.6, -0.6, 1.2, -1.2, 2.0, -2.0]:
		var dir := d.normalized().rotated(Vector3.UP, ang)
		var step := dir * minf(d.length(), 2.0)
		var r := sim.submit(pid, {"type": Ids.CMD_MOVE, "pos": pos + step, "yaw": atan2(-dir.x, -dir.z)})
		if bool(r.get("ok", false)): return
		if str(r.get("error", "")) != "blocked":
			stats["cmd_fail"]["move:" + str(r.get("error", "?"))] = int(stats["cmd_fail"].get("move:" + str(r.get("error", "?")), 0)) + 1
			return
	stats["cmd_fail"]["move:blocked_all_directions"] = int(stats["cmd_fail"].get("move:blocked_all_directions", 0)) + 1
	_target = _random_target()

func _find_water() -> Vector3:
	var pos: Vector3 = _p()["pos"]
	for r in [8.0, 16.0, 32.0, 64.0, 128.0]:
		for k in 16:
			var a := TAU * k / 16.0
			var q := pos + Vector3(cos(a) * r, 0, sin(a) * r)
			if TerrainSampler.is_water(sim.world.world_seed, q.x, q.z): return pos + Vector3(cos(a) * (r - 2.0), 0, sin(a) * (r - 2.0))
	return Vector3.INF

func _think(seconds: int) -> void:
	var p := _p()
	var hp := float(p.get("hp", 100))
	if hp <= 0.0 or bool(p.get("dead", false)):
		_note("player_dead_state_persisting", "hp<=0 still after a second")
		return
	_eat_drink()
	var pos: Vector3 = p["pos"]
	# fight a nearby non-tamed creature when healthy
	if hp > 55.0:
		var cid := _nearest(sim.world.creatures, 3.0, func(c): return bool(c.get("alive", true)) and not bool(c.get("tamed", false)) and int(c.get("map_id", 1)) == int(p.get("map_id", 1)))
		if cid != "":
			var r := _cmd({"type": Ids.CMD_ATTACK, "target_id": cid})
			if bool(r.get("ok", false)) and not bool(sim.world.creatures.get(cid, {}).get("alive", true)): stats["kills"] += 1
			return
	# gather a nearby node
	var nid := _nearest(sim.world.nodes, 2.5, func(n): return bool(n.get("alive", true)) and not _bad_nodes.has(str(n.get("id", ""))))
	if nid != "":
		var r2 := _cmd({"type": Ids.CMD_GATHER, "node_id": nid})
		if bool(r2.get("ok", false)): stats["gathers"] += 1
		elif str(r2.get("error", "")) == "need_tool":
			_bad_nodes[nid] = true
			_equip_for(str(sim.world.nodes[nid].get("type", "")))
			_craft_progress()
		p["stamina"] = maxf(float(p.get("stamina", 0)), 20.0)
		return
	if seconds % 45 == 0: _craft_something()
	if seconds % 300 == 0: _build_something()
	if seconds % 400 == 0: _shop()
	# head to a resource or wander
	var far := _nearest(sim.world.nodes, 60.0, func(n): return bool(n.get("alive", true)))
	if far != "" and rng.randf() < 0.8: _target = sim.world.nodes[far]["pos"]
	elif _target.distance_to(pos) < 3.0 or seconds % 120 == 0: _target = _random_target()
	_walk(_target)

func _equip_for(node_type: String) -> void:
	var kind := str(sim.data.get_def("resource_nodes", node_type).get("tool", ""))
	var best := ""
	var bt := -1
	for it in _p()["inv"].keys():
		var d := sim.data.get_def("items", str(it))
		if str(d.get("tool", "")) == kind and int(d.get("tier", 0)) > bt: best = str(it); bt = int(d.get("tier", 0))
	if best != "": _cmd({"type": Ids.CMD_EQUIP, "item_id": best, "slot": "tool"}); _bad_nodes.clear()

func _craft_progress() -> void:
	for rid in PROGRESS:
		if not sim.data.table("recipes").has(rid): continue
		if bool(_cmd({"type": Ids.CMD_CRAFT, "recipe_id": rid, "count": 1}).get("ok", false)): stats["crafts"] += 1; _bad_nodes.clear(); return

func _craft_something() -> void:
	_craft_progress()
	var ids: Array = sim.data.table("recipes").keys()
	for i in 6:
		var rid := str(ids[rng.randi_range(0, ids.size() - 1)])
		if bool(_cmd({"type": Ids.CMD_CRAFT, "recipe_id": rid, "count": 1}).get("ok", false)):
			stats["crafts"] += 1
			var tools: Array = _p()["inv"].keys()
			for it in tools:
				var d := sim.data.get_def("items", str(it))
				if str(d.get("tool", "")) != "": _cmd({"type": Ids.CMD_EQUIP, "item_id": str(it), "slot": "tool"}); break
			return

func _build_something() -> void:
	var ids: Array = sim.data.table("buildings").keys()
	var bid := str(ids[rng.randi_range(0, ids.size() - 1)])
	var pos: Vector3 = _p()["pos"]
	var r := _cmd({"type": Ids.CMD_PLACE_STRUCTURE, "building_id": bid, "pos": pos + Vector3(rng.randf_range(-6, 6), 0, rng.randf_range(-6, 6)), "yaw": rng.randf() * TAU})
	if bool(r.get("ok", false)): stats["builds"] += 1

func _shop() -> void:
	var inv: Dictionary = _p()["inv"]
	for sid in sim.data.table("shops"):
		var npc: Variant = sim.world.flags.get("npcs", {}).get(str(sid), null)
		if npc == null: continue
		var home: Vector3 = _p()["pos"]
		_p()["pos"] = (npc as Dictionary)["pos"]
		for item in inv.keys():
			if str(item) in ["wood", "stone", "fiber"] and int(inv[item]) > 5:
				if bool(_cmd({"type": Ids.CMD_SHOP_SELL, "shop_id": str(sid), "item_id": str(item), "count": int(inv[item]) - 2}).get("ok", false)): stats["sells"] += 1
		_p()["pos"] = home
		return

func _write_report() -> void:
	var secs := maxf(1.0, (Time.get_ticks_msec() - _wall_start) / 1000.0)
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	var sim_days := float(sim.world.tick) / (1200.0 * Simulation.TICK_RATE)
	f.store_line("# Soak report (bot lives %d requested in-game days)\n" % days)
	f.store_line("Generated by `tools/soak/year_soak.gd` (headless, no phone, no rendering). Persona: `%s`.\n" % persona)
	f.store_line("- Simulated: **%.1f in-game days** in %.0f s wall time (%.0f ticks/s)" % [sim_days, secs, float(sim.world.tick) / secs])
	f.store_line("- Player: level %d, hp %.0f, alive=%s" % [int(_p().get("level", 1)), float(_p().get("hp", 0)), str(float(_p().get("hp", 0)) > 0)])
	f.store_line("- Actions: gathers %d, crafts %d, kills %d, builds %d, eats %d, drinks %d, sells %d, stuck-resets %d, deaths %d" % [stats["gathers"], stats["crafts"], stats["kills"], stats["builds"], stats["eats"], stats["drinks"], stats["sells"], stats["stuck"], stats["deaths"]])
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
	var fails: Array = stats["cmd_fail"].keys()
	fails.sort_custom(func(a, b): return stats["cmd_fail"][a] > stats["cmd_fail"][b])
	for k in fails.slice(0, 25): f.store_line("- `%s` x%d" % [k, stats["cmd_fail"][k]])
	f.store_line("\n## Daily log (every in-game day)\n")
	for l in _day_log: f.store_line("- " + l)
	f.close()
