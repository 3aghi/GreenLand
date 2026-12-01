# STATUS: DONE
# DEPENDS: sim/systems/ability_system.gd, sim/systems/creature_ai_system.gd, data/modules/gl_explorer.json
# SPEC: New moves (grappling hook, leap slam, shadow step) and the crag ram's telegraphed charge.
extends RefCounted

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "data loads")
	for id in ["grapple_hook", "leap_slam", "shadow_step"]: t.check(not data.get_def("abilities", id).is_empty(), "%s exists" % id)
	t.check(not data.get_def("creatures", "crag_ram").is_empty() and CreatureModels.has_model("crag_ram"), "crag ram has data and a model")
	var sim := Simulation.new(data)
	sim.add_player("m", "Mover")
	sim.step()
	var me: Dictionary = sim.world.players["m"]
	me["level"] = 60
	me["hp"] = 9999.0
	var ws := sim.world.world_seed
	# grapple: find a mesa wall and hook up
	var found := false
	for iz in range(-12, 13):
		for ix in range(-12, 13):
			var f := TerrainSampler.landform_cell(ws, ix, iz)
			if f.is_empty() or int(f["kind"]) != TerrainSampler.LF_MESA: continue
			var c: Vector2 = f["center"]
			if TerrainSampler.landform_tint(ws, c.x, c.y).y < 0.9 or TerrainSampler.is_water(ws, c.x, c.y): continue
			var start := c + Vector2(-float(f["radius"]) * 0.95, 0.0)
			if TerrainSampler.is_water(ws, start.x, start.y): continue
			me["pos"] = Vector3(start.x, TerrainSampler.height_at(ws, start.x, start.y), start.y)
			me["yaw"] = -PI / 2.0          # facing +x, towards the mesa
			me["cooldowns"] = {}
			var y0 := float((me["pos"] as Vector3).y)
			var res := sim.submit("m", {"type": Ids.CMD_USE_ABILITY, "ability_id": "grapple_hook"})
			if bool(res.get("ok", false)):
				found = true
				t.check(float((me["pos"] as Vector3).y) > y0 + 1.0, "grapple lifts the player onto the ledge (%.1f -> %.1f)" % [y0, float((me["pos"] as Vector3).y)])
				break
		if found: break
	t.check(found, "a grapple succeeded at a mesa")
	# no anchor on flat ground near the start
	me["pos"] = Vector3(0, TerrainSampler.height_at(ws, 0.0, 0.0), 0)
	me["cooldowns"] = {}
	var flat := sim.submit("m", {"type": Ids.CMD_USE_ABILITY, "ability_id": "grapple_hook"})
	t.check(not bool(flat.get("ok", true)) and str(flat.get("error", "")) == "no_anchor", "no anchor on flat ground")
	t.check(int((me["cooldowns"] as Dictionary).get("grapple_hook", 0)) == 0, "a failed hook costs no cooldown")
	# leap slam damages what is near the landing spot; shadow step lands behind the target
	var cid: String = _spawn(sim, "tusk_boar", Vector3(0, TerrainSampler.height_at(ws, 0.0, -8.0), -8.0))
	me["yaw"] = 0.0
	var hp0 := float(sim.world.creatures[cid]["hp"])
	var leap := sim.submit("m", {"type": Ids.CMD_USE_ABILITY, "ability_id": "leap_slam"})
	t.check(bool(leap.get("ok", false)), "leap slam works")
	t.check(float(sim.world.creatures[cid]["hp"]) < hp0 or not bool(sim.world.creatures[cid].get("alive", true)), "leap slam hits the creature at the landing spot")
	me["pos"] = Vector3(0, TerrainSampler.height_at(ws, 0.0, 6.0), 6.0)
	var blink := sim.submit("m", {"type": Ids.CMD_USE_ABILITY, "ability_id": "shadow_step", "target_id": cid})
	if bool(sim.world.creatures[cid].get("alive", true)):
		t.check(bool(blink.get("ok", false)), "shadow step works")
		var mp: Vector3 = me["pos"]
		var cp: Vector3 = sim.world.creatures[cid]["pos"]
		t.check(mp.z < cp.z and mp.distance_to(cp) < 2.5, "shadow step lands behind the target")
		t.check(StatusEffectSystem.has(me, "strength"), "shadow step empowers")
	_charge(t, data)
	run_titan(t)

# The ram winds up (stands still), then rushes along the locked line: standing in it hurts, sidestepping misses.
func _charge(t: TestCtx, data: GameData) -> void:
	for dodge in [false, true]:
		var sim := Simulation.new(data)
		sim.add_player("p", "Pat")
		sim.step()
		var pl: Dictionary = sim.world.players["p"]
		pl["hp"] = 500.0
		sim.world.flags["npcs"] = {}      # no sanctuary near the origin: creatures ignore players inside one
		sim.world.structures.clear()
		pl["in_safe_zone"] = false
		pl["pos"] = Vector3(0, TerrainSampler.height_at(sim.world.world_seed, 0.0, 0.0), 0)
		var ram: String = _spawn(sim, "crag_ram", Vector3(0, TerrainSampler.height_at(sim.world.world_seed, 0.0, 10.0), 10.0))
		var cr: Dictionary = sim.world.creatures[ram]
		cr["provoked"] = true
		var saw_windup := false
		var released := false
		var hp_before := float(pl["hp"])
		var start: Vector3 = cr["pos"]
		for i in 120:
			sim.step()
			var st: Dictionary = cr.get("charge_state", {})
			if not st.is_empty():
				if not saw_windup: hp_before = float(pl["hp"])
				saw_windup = true
				t.check((cr["pos"] as Vector3).distance_to(start) < 0.01, "the ram stands still while winding up")
				if dodge: pl["pos"] = Vector3(-6.0, (pl["pos"] as Vector3).y, 0.0)          # sidestep out of the locked line
			elif saw_windup:
				released = true
				break
		t.check(saw_windup and released, "the ram winds up, then rushes")
		var lost := hp_before - float(pl["hp"])
		if dodge: t.check(lost <= 0.01, "sidestepping the charge avoids the hit (lost %.0f)" % lost)
		else: t.check(lost >= 20.0, "standing in the charge hurts (lost %.0f)" % lost)

func _spawn(sim: Simulation, type_id: String, at: Vector3) -> String:
	var def := sim.data.get_def("creatures", type_id)
	var id := "t_%s_%d" % [type_id, sim.world.creatures.size()]
	sim.world.creatures[id] = {"id": id, "type": type_id, "pos": at, "hp": float(def.get("hp", 10)), "max_hp": float(def.get("hp", 10)), "alive": true, "owner": "", "tamed": false, "map_id": 1}
	return id

# Summit Titan: dynamic habitat on the tallest peaks, three phases as its health drops.
func run_titan(t: TestCtx) -> void:
	var data := GameData.new()
	data.load_all()
	var sim := Simulation.new(data)
	sim.add_player("p", "Pat")
	var ws := sim.world.world_seed
	var nest := ""
	for iz in range(-12, 13):
		for ix in range(-12, 13):
			var f := TerrainSampler.landform_cell(ws, ix, iz)
			if f.is_empty() or int(f["kind"]) != TerrainSampler.LF_PEAK or float(f["amp"]) < 0.55: continue
			var c: Vector2 = f["center"]
			if TerrainSampler.island_index_at(ws, c.x, c.y) < 0 or TerrainSampler.is_water(ws, c.x, c.y): continue
			WorldGenerator.generate_chunk(sim, Vector2i(floori(c.x / 32.0), floori(c.y / 32.0)), 32.0)
			nest = "titan_%d_%d" % [ix, iz]
			break
		if nest != "": break
	t.check(nest != "" and (sim.world.flags.get("dyn_habitats", {}) as Dictionary).has(nest), "a tall peak registers a titan nest")
	t.check(HabitatSystem.all_habitats(sim).size() > WorldDef.shared().habitats().size(), "dynamic habitats join the authored ones")
	# phases
	var id := "t_titan"
	var def := sim.data.get_def("creatures", "summit_titan")
	sim.world.creatures[id] = {"id": id, "type": "summit_titan", "pos": Vector3(0, 4, 20), "hp": 900.0, "max_hp": 900.0, "alive": true, "owner": "", "tamed": false, "map_id": 1}
	var cr: Dictionary = sim.world.creatures[id]
	var before := sim.world.creatures.size()
	cr["hp"] = 550.0
	for i in 8: sim.step()
	t.eq(int(cr.get("phase", 0)), 1, "phase 2 starts below 66 % health")
	t.check(cr.has("charge_override") and float(cr.get("speed_mult", 1.0)) > 1.2, "phase 2 adds a charge and speed")
	cr["hp"] = 200.0
	for i in 8: sim.step()
	t.eq(int(cr.get("phase", 0)), 2, "phase 3 starts below 33 % health")
	t.check(sim.world.creatures.size() >= before + 2, "phase 3 summons a stone brood")
	t.check(float(cr.get("dmg_mult", 1.0)) > 1.3, "phase 3 hits harder")
	t.check(not def.is_empty() and (def["loot"] as Dictionary).has("titan_heart"), "the titan drops its heart")
