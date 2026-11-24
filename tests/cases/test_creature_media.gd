# STATUS: DONE
extends RefCounted
## Locomotion media (land / surface / aquatic / amphibious / air / all), sea creatures, aquatic spawns, water mounts and pets.

var _sim: Simulation
var _data: GameData

func _shore(seed: int) -> Dictionary:
	for dir in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		var c := TerrainSampler.coast_along(seed, 0, dir)
		if c.is_empty(): continue
		var land: Vector2 = c["land"]
		var step := ((c["sea"] as Vector2) - land).normalized()
		var q := land
		var last := land
		for i in 2000:
			if TerrainSampler.is_water(seed, q.x, q.y): return {"land": last, "sea": q, "dir": step}
			last = q
			q += step
	return {}

func _at(s: Dictionary, d: float, y: float) -> Vector3:
	var q: Vector2 = (s["sea"] as Vector2) + (s["dir"] as Vector2) * d
	return Vector3(q.x, y, q.y)

func _start(t: TestCtx) -> Dictionary:
	_data = GameData.new()
	t.check(_data.load_all(), "game data loads")
	_sim = Simulation.new(_data)
	_sim.add_player("a", "Tamer")
	var s := _shore(_sim.world.world_seed)
	s["p"] = _sim.world.players["a"]
	_sim.drain_events()
	return s

func _creature(type: String, pos: Vector3, extra: Dictionary = {}) -> String:
	var def := _data.get_def("creatures", type)
	var id := _sim.world.new_id("c")
	var c := {"id": id, "type": type, "hp": int(def.get("hp", 10)), "max_hp": int(def.get("hp", 10)), "alive": true, "owner": "", "tamed": false, "map_id": 1}
	c["pos"] = pos
	c.merge(extra, true)
	_sim.world.creatures[id] = c
	return id

func run(t: TestCtx) -> void:
	_test_media_rules(t)
	_test_data(t)
	_test_ai(t)
	_test_spawns(t)
	_test_mounts(t)
	_test_models(t)

func _test_media_rules(t: TestCtx) -> void:
	var s := _start(t)
	var seed := _sim.world.world_seed
	t.eq(CreatureMedium.medium_of({"can_fly": true}), "air", "can_fly derives air")
	t.eq(CreatureMedium.medium_of({"underwater": true}), "aquatic", "underwater derives aquatic")
	t.eq(CreatureMedium.medium_of({}), "land", "default is land")
	t.eq(CreatureMedium.medium_of({"medium": "all"}), "all", "explicit medium wins")
	var land: Vector2 = s["shore"]["land"] if s.has("shore") else s["land"]
	var wet := _at(s, 30.0, 0.0)
	t.check(CreatureMedium.can_enter("land", seed, land.x, land.y) and not CreatureMedium.can_enter("land", seed, wet.x, wet.z), "land animals stay on land")
	t.check(not CreatureMedium.can_enter("aquatic", seed, land.x, land.y) and CreatureMedium.can_enter("aquatic", seed, wet.x, wet.z), "sea animals stay in the water")
	t.check(not CreatureMedium.can_enter("surface", seed, land.x, land.y) and CreatureMedium.can_enter("surface", seed, wet.x, wet.z), "surface floaters stay in the water")
	for m in ["amphibious", "air", "all"]:
		t.check(CreatureMedium.can_enter(m, seed, land.x, land.y) and CreatureMedium.can_enter(m, seed, wet.x, wet.z), "%s goes anywhere" % m)
	var deep := _at(s, 300.0, 0.0)
	var floor_y := Seabed.height_at(seed, deep.x, deep.z)
	var deep_def := {"depth_pref": 0.9}
	var y_deep := CreatureMedium.y_for("aquatic", deep_def, {}, seed, deep.x, deep.z)
	t.check(y_deep < -3.0 and y_deep >= floor_y, "a deep-preferring swimmer holds a depth (%s, floor %s)" % [str(y_deep), str(floor_y)])
	t.check(CreatureMedium.y_for("aquatic", {"depth_pref": 0.0}, {}, seed, deep.x, deep.z) > y_deep, "a surface-preferring swimmer is higher")
	t.check(CreatureMedium.y_for("aquatic", {}, {"swim_y": -500.0}, seed, deep.x, deep.z) >= floor_y, "never below the seabed")
	t.eq(CreatureMedium.y_for("surface", {}, {}, seed, deep.x, deep.z), CreatureMedium.SURFACE_Y, "a surface floater sits on the water line")
	t.eq(CreatureMedium.y_for("amphibious", {}, {}, seed, deep.x, deep.z), CreatureMedium.SURFACE_Y, "an amphibian paddles on the surface")
	t.check(CreatureMedium.y_for("air", {"fly_height": 6.0}, {}, seed, land.x, land.y) > TerrainSampler.height_at(seed, land.x, land.y) + 5.0, "a flier hovers above the ground")
	t.check(CreatureMedium.y_for("all", {}, {}, seed, deep.x, deep.z) < 0.0, "an all-medium creature swims under water")
	t.check(CreatureMedium.y_for("all", {}, {}, seed, land.x, land.y) > TerrainSampler.height_at(seed, land.x, land.y) + 1.0, "and flies over land")

func _test_data(t: TestCtx) -> void:
	_start(t)
	var creatures: Dictionary = _data.tables["creatures"]
	var items: Dictionary = _data.tables["items"]
	var media := {}
	for id in ["river_otter", "tide_turtle", "silver_dolphin", "ink_octopus", "tempest_serpent", "kraken"]:
		t.check(creatures.has(id), "%s exists" % id)
		var def: Dictionary = creatures[id]
		media[id] = CreatureMedium.medium_of(def)
		for item in (def.get("loot", {}) as Dictionary): t.check(items.has(item), "%s drops a real item (%s)" % [id, item])
		for f in (def.get("taming", {}) as Dictionary).get("foods", []): t.check(items.has(f), "%s food exists: %s" % [id, f])
		t.check(Localization.tr_key(str(def["name_key"])) != str(def["name_key"]), "%s has a translated name" % id)
	t.eq(media["silver_dolphin"], "aquatic", "dolphin is aquatic")
	t.eq(media["tide_turtle"], "amphibious", "tide turtle is amphibious")
	t.eq(media["tempest_serpent"], "all", "tempest serpent goes everywhere")
	t.check(bool(creatures["kraken"].get("boss", false)), "the kraken is a boss")
	t.check(bool(creatures["silver_dolphin"].get("rideable", false)) and bool(creatures["tide_turtle"].get("rideable", false)) and bool(creatures["tempest_serpent"].get("rideable", false)), "three water mounts")
	t.check(str(creatures["river_otter"]["taming"]["role"]) == "companion" and str(creatures["ink_octopus"]["taming"]["role"]) == "companion", "two water pets")
	t.eq(CreatureMedium.medium_of(creatures["ember_drake"]), "air", "existing dragons fly")
	t.eq(CreatureMedium.medium_of(creatures["reef_ray"]), "aquatic", "the reef ray is aquatic")

func _test_ai(t: TestCtx) -> void:
	var s := _start(t)
	var seed := _sim.world.world_seed
	var p: Dictionary = s["p"]
	var deep := _at(s, 200.0, -3.0)
	p["pos"] = Vector3(deep.x, CreatureMedium.SURFACE_Y, deep.z)
	var fid := _creature("silver_dolphin", CreatureMedium.place({}, _data.get_def("creatures", "silver_dolphin"), seed, deep.x + 15.0, deep.z))
	var fish: Dictionary = _sim.world.creatures[fid]
	var start: Vector3 = fish["pos"]
	var moved := 0
	var ok_water := true
	var ok_col := true
	for i in 20 * 40:
		_sim.step()
		var cp: Vector3 = fish["pos"]
		if cp.distance_to(start) > 1.0: moved += 1
		if not TerrainSampler.is_water(seed, cp.x, cp.z): ok_water = false
		if cp.y > 0.0 or cp.y < Seabed.height_at(seed, cp.x, cp.z) - 0.01: ok_col = false
		p["pos"] = Vector3(deep.x, CreatureMedium.SURFACE_Y, deep.z)       # the watcher stays put
	t.check(moved > 0, "an idle dolphin roams on its own")
	t.check(ok_water and ok_col, "and always stays inside the water column")
	# land animals never enter the water, even when chasing
	var land: Vector2 = s["shore"]["land"] if s.has("shore") else s["land"]
	var w := _creature("grey_wolf", Vector3(land.x, TerrainSampler.height_at(seed, land.x, land.y), land.y), {"behavior": "hostile"})
	p["pos"] = Vector3(deep.x, CreatureMedium.SURFACE_Y, deep.z)
	var wolf: Dictionary = _sim.world.creatures[w]
	for i in 200: _sim.step()
	var wp: Vector3 = wolf["pos"]
	t.check(not TerrainSampler.is_water(seed, wp.x, wp.z), "a wolf never enters the sea")
	# an aquatic pet follows its owner into the water, a land pet cannot
	var own := _creature("ink_octopus", Vector3(deep.x + 6.0, -2.0, deep.z), {"tamed": true, "owner": "a", "role": "companion"})
	p["pos"] = Vector3(deep.x, -2.5, deep.z)
	p["diving"] = true
	for i in 20 * 12:
		p["hp"] = float(p.get("max_hp", 100.0))      # the diver may run out of breath; this test is about the pet, not about drowning
		p["pos"] = Vector3(deep.x, -2.5, deep.z)
		_sim.step()
	var op: Vector3 = _sim.world.creatures[own]["pos"]
	t.check(Vector2(op.x - deep.x, op.z - deep.z).length() < 4.5, "an octopus pet swims to its diver (%s m)" % str(Vector2(op.x - deep.x, op.z - deep.z).length()))
	t.check(absf(op.y - (-2.5 + 0.6)) < 3.0 or op.y < 0.0, "at his depth (y=%s)" % str(op.y))

func _test_spawns(t: TestCtx) -> void:
	var s := _start(t)
	var seed := _sim.world.world_seed
	var p: Dictionary = s["p"]
	var shallow := AquaticSpawnSystem.weights_at(_data, 2.0)
	var deep := AquaticSpawnSystem.weights_at(_data, 14.0)
	t.check(shallow.has("river_otter") and not shallow.has("silver_dolphin"), "dolphins do not spawn in the shallows")
	t.check(deep.has("silver_dolphin") and deep.has("ink_octopus") and not deep.has("river_otter"), "deep water has dolphins and octopuses, not otters")
	t.check(not shallow.has("kraken") and not deep.has("kraken"), "the kraken is not an ambient spawn")
	var far := _at(s, 300.0, -4.0)
	p["pos"] = far
	p["diving"] = true
	for i in 20 * 40: _sim.step()
	var n := 0
	var in_water := true
	var kraken := 0
	for cid in _sim.world.creatures:
		var c: Dictionary = _sim.world.creatures[cid]
		if str(c.get("habitat", "")) != "open_sea": continue
		n += 1
		var cp: Vector3 = c["pos"]
		if not TerrainSampler.is_water(seed, cp.x, cp.z): in_water = false
		if str(c["type"]) == "kraken": kraken += 1
	t.check(n >= 3 and n <= AquaticSpawnSystem.WORLD_CAP + 2, "sea life appears around a diver (%d)" % n)
	t.check(in_water, "all of it in the water")
	t.eq(kraken, 1, "exactly one kraken lurks in the deep")
	# nothing spawns for a player far from any water
	var d2 := _start(t)
	var q: Dictionary = d2["p"]
	q["pos"] = Vector3(0, TerrainSampler.height_at(_sim.world.world_seed, 0, 0), 0)
	if not DiveSystem.water_nearby(_sim.world.world_seed, 0.0, 0.0):
		for i in 20 * 20: _sim.step()
		var any := false
		for cid in _sim.world.creatures:
			if str((_sim.world.creatures[cid] as Dictionary).get("habitat", "")) == "open_sea": any = true
		t.check(not any, "no sea creatures inland")

func _test_mounts(t: TestCtx) -> void:
	var s := _start(t)
	var seed := _sim.world.world_seed
	var p: Dictionary = s["p"]
	var land: Vector2 = s["shore"]["land"] if s.has("shore") else s["land"]
	p["pos"] = Vector3(land.x, TerrainSampler.height_at(seed, land.x, land.y), land.y)
	p["inv"] = {"saddle": 1}
	var tid := _creature("tide_turtle", p["pos"], {"tamed": true, "owner": "a", "role": "mount", "pet_stamina": 100.0})
	var r := _sim.submit("a", {"type": Ids.CMD_MOUNT, "creature_id": tid})
	t.check(bool(r.get("ok", false)), "the turtle can be mounted on the beach: %s" % str(r))
	# ride into the sea: the rider swims with the turtle
	var d := 0.0
	var entered := false
	for i in 40:
		d += 1.0
		var q: Vector2 = (s["sea"] as Vector2) + (s["dir"] as Vector2) * (d - 5.0)
		var wet := TerrainSampler.is_water(seed, q.x, q.y)
		p["last_move_tick"] = _sim.world.tick - 6
		var res := _sim.submit("a", {"type": Ids.CMD_MOVE, "pos": Vector3(q.x, CreatureMedium.SURFACE_Y if wet else TerrainSampler.height_at(seed, q.x, q.y), q.y), "yaw": 0.0})
		if wet and bool(res.get("ok", false)): entered = true
	t.check(entered and DiveSystem.is_diving(p), "a mounted rider swims into the sea on an amphibious mount")
	# a mount gives air
	p["pos"] = _at(s, 80.0, -6.0)
	(_sim.world.creatures[tid] as Dictionary)["pos"] = p["pos"]
	p["oxygen"] = 100.0
	for i in 20 * 10: _sim.step()
	t.eq(float(p["oxygen"]), 100.0, "a water mount carries its rider's breath")
	# dolphin: refuses the beach
	var s2 := _start(t)
	var p2: Dictionary = s2["p"]
	p2["pos"] = Vector3(_at(s2, 30.0, 0.0).x, CreatureMedium.SURFACE_Y, _at(s2, 30.0, 0.0).z)
	p2["inv"] = {"saddle": 1}
	p2["diving"] = true
	var did := _creature("silver_dolphin", p2["pos"], {"tamed": true, "owner": "a", "role": "mount", "pet_stamina": 100.0})
	var m2 := _sim.submit("a", {"type": Ids.CMD_MOUNT, "creature_id": did})
	t.check(bool(m2.get("ok", false)), "a swimmer can mount a dolphin: %s" % str(m2))
	var shore_pt: Vector2 = s2["shore"]["land"] if s2.has("shore") else s2["land"]
	p2["last_move_tick"] = _sim.world.tick - 6
	var beach := _sim.submit("a", {"type": Ids.CMD_MOVE, "pos": Vector3(shore_pt.x, 0.0, shore_pt.y), "yaw": 0.0})
	t.eq(str(beach.get("error", "")), "mount_water_only", "a dolphin will not carry its rider onto the beach")
	# a land mount still cannot be mounted while diving
	var hid := _creature("brown_horse", p2["pos"], {"tamed": true, "owner": "a", "role": "mount"})
	p2["mount_id"] = ""
	t.eq(str(_sim.submit("a", {"type": Ids.CMD_DISMOUNT}).get("error", "")) , "not_mounted" if str(p2.get("mount_id", "")) == "" else "", "dismount bookkeeping")
	(_sim.world.creatures[did] as Dictionary).erase("mounted_by")
	p2["mount_id"] = ""
	t.eq(str(_sim.submit("a", {"type": Ids.CMD_MOUNT, "creature_id": hid}).get("error", "")), "diving", "a horse cannot be mounted in the water")

func _test_models(t: TestCtx) -> void:
	for id in AquaticModels.IDS:
		var m := AquaticModels.make(id)
		t.check(m != null and m.has_meta("parts"), "%s model builds with a rig" % id)
		var parts: Dictionary = m.get_meta("parts")
		t.check(parts.has("body") and parts.has("head"), "%s has body + head" % id)
		if id in ["silver_dolphin", "tempest_serpent"]: t.check(parts.has("wing_l") and parts.has("wing_r"), "%s has fins/wings that flap" % id)
		if id in ["ink_octopus", "kraken"]: t.check(parts.has("leg_l") and parts.has("leg_br"), "%s has tentacle legs" % id)
		m.free()
	for id in ["river_otter", "tide_turtle", "silver_dolphin", "ink_octopus", "tempest_serpent", "kraken"]:
		t.check(CreatureModels.has_model(id), "%s has a dedicated model" % id)
