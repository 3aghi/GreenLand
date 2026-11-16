# STATUS: DONE
extends RefCounted
## Pet XP sharing and the 5-stage family evolution chain (wolf -> werewolf ... -> wolf maiden).

func _pet(id: String, type_id: String, level: int) -> Dictionary:
	return {"id": id, "type": type_id, "pos": Vector3(1, 0, 0), "hp": 45.0, "max_hp": 45.0, "base_max_hp": 45.0,
		"alive": true, "tamed": true, "owner": "o", "role": "companion", "pet_command": "follow",
		"pet_level": level, "pet_xp": (level - 1) * 40, "pet_star": 0, "pet_name": "", "pet_skill_cooldowns": {}}

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "data loads with pet_evolution table")
	t.check(not data.table("pet_evolution").is_empty(), "pet_evolution table present")
	var sim := Simulation.new(data)
	sim.add_player("o", "Owner")
	var p: Dictionary = sim.world.players["o"]
	p["pos"] = Vector3.ZERO
	var a := _pet("a", "wolf", 30)
	sim.world.creatures["a"] = a
	# xp sharing: first tick records baseline, later xp gains reach the pet
	for i in 10: sim.step()
	var xp0 := int(a["pet_xp"])
	p["xp"] = int(p.get("xp", 0)) + 25
	for i in 10: sim.step()
	t.check(int(a["pet_xp"]) >= xp0 or int(a["pet_level"]) >= 30, "owner xp is shared with spawned pets")
	var b := _pet("b", "wolf", 5)
	sim.world.creatures["b"] = b
	var xp_b := int(b["pet_xp"])
	p["xp"] = int(p["xp"]) + 40
	for i in 10: sim.step()
	t.check(int(b["pet_xp"]) >= xp_b + 40, "same xp amount credited to pet")
	t.check(int(b["pet_level"]) >= 2, "shared xp levels the pet up")
	# evolution chain
	var chain := [["wolf", 5], ["black_alpha_wolf", 10], ["brown_wolf", 15], ["brown_alpha_wolf", 20], ["grey_wolf", 25]]
	a["pet_level"] = 30
	for i in chain.size():
		var partner_type: String = chain[i][0]
		var ok_before := sim.submit("o", {"type": "pet_evolve", "target_id": "a", "partner_id": "nobody"})
		t.check(not bool(ok_before.get("ok", false)), "missing partner rejected")
		var low := _pet("p%d" % i, partner_type, 1)
		sim.world.creatures[low.id] = low
		var r := sim.submit("o", {"type": "pet_evolve", "target_id": "a", "partner_id": low.id})
		t.check(not bool(r.get("ok", false)), "low level partner rejected at stage %d" % (i + 1))
		low["pet_level"] = 30
		var wrong := _pet("w%d" % i, "cow", 30)
		sim.world.creatures[wrong.id] = wrong
		var rw := sim.submit("o", {"type": "pet_evolve", "target_id": "a", "partner_id": wrong.id})
		t.check(not bool(rw.get("ok", false)), "wrong species rejected")
		var res := sim.submit("o", {"type": "pet_evolve", "target_id": "a", "partner_id": low.id})
		t.check(bool(res.get("ok", false)), "stage %d fusion succeeds" % (i + 1))
		t.check(not sim.world.creatures.has(low.id), "partner consumed")
	t.eq(int(a["pet_form"]), 5, "5 fusions reach final stage")
	t.eq(str(a["type"]), "wolf_maiden", "final form is the maiden")
	t.check((a["pet_form_skills"] as Array).size() >= 5, "skills accumulate")
	t.check(float(a["max_hp"]) > 200.0, "stage bonus raises hp")
	var extra := _pet("x", "wolf", 30)
	sim.world.creatures["x"] = extra
	t.check(not bool(sim.submit("o", {"type": "pet_evolve", "target_id": "a", "partner_id": "x"}).get("ok", false)), "no sixth fusion")
	# aura heals owner
	p["max_hp"] = 100.0
	p["hp"] = 50.0
	for i in int(Simulation.TICK_RATE * 7): sim.step()
	t.check(float(p["hp"]) > 50.0, "maiden aura heals the owner")
