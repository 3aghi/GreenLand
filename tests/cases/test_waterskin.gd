# STATUS: DONE
# PHASE: 9
# DEPENDS: sim/systems/inventory_system.gd
# SPEC: A waterskin is crafted, filled at a lake/river/sea shore (drinking there tops it up too) and carried; away from water using it drinks one sip.
extends RefCounted

func _face_water(sim: Simulation, p: Dictionary) -> bool:
	# find a spot on the shore: stand on land, face water 1.5 m ahead
	for r in range(10, 400, 4):
		for k in 24:
			var a := TAU * k / 24.0
			var q := Vector3(cos(a) * r, 0, sin(a) * r)
			var f := q + Vector3(-sin(a + PI), 0, -cos(a + PI)) * 0.0
			for yaw in [0.0, PI * 0.5, PI, PI * 1.5]:
				var fw := Basis(Vector3.UP, yaw) * Vector3(0, 0, -1)
				var probe := q + fw * 1.5
				if not TerrainSampler.is_water(sim.world.world_seed, q.x, q.z) and TerrainSampler.is_water(sim.world.world_seed, probe.x, probe.z):
					p["pos"] = Vector3(q.x, TerrainSampler.height_at(sim.world.world_seed, q.x, q.z), q.z)
					p["yaw"] = yaw
					return true
	return false

func run(t: TestCtx) -> void:
	var data := GameData.new()
	t.check(data.load_all(), "data loads")
	var sim := Simulation.new(data)
	sim.add_player("w", "W")
	var p: Dictionary = sim.world.players["w"]
	t.check(data.table("recipes").has("waterskin"), "waterskin recipe exists")
	t.eq(int(p["canteen"]), 6, "new players start with a full waterskin")
	p["canteen"] = 0
	t.check(_face_water(sim, p), "found a shore")
	p["water"] = 30.0
	t.check(bool(sim.submit("w", {"type": Ids.CMD_USE_ITEM, "item_id": "waterskin"}).get("ok", false)), "fill at shore")
	t.eq(int(p["canteen"]), 6, "waterskin full after filling at water")
	t.eq(str(sim.submit("w", {"type": Ids.CMD_USE_ITEM, "item_id": "waterskin"}).get("error", "")), "canteen_full", "cannot overfill")
	p["pos"] = Vector3(0, 0, 0); p["yaw"] = 0.0
	# walk inland: pick a position with no water ahead
	var inland := Vector3(1e9, 0, 1e9)
	for r in range(5, 60, 5):
		var fw := Vector3(0, 0, -1.5)
		if not TerrainSampler.is_water(sim.world.world_seed, 0.0, 0.0) and not TerrainSampler.is_water(sim.world.world_seed, fw.x, fw.z): inland = Vector3.ZERO
	if inland.x < 1e8:
		p["water"] = 40.0
		var r2 := sim.submit("w", {"type": Ids.CMD_USE_ITEM, "item_id": "waterskin"})
		t.check(bool(r2.get("ok", false)), "sip away from water")
		t.eq(int(p["canteen"]), 5, "one sip used")
		t.check(float(p["water"]) > 60.0, "sip restores thirst")
	p["canteen"] = 0
	p["water"] = 10.0
	if inland.x < 1e8:
		t.eq(str(sim.submit("w", {"type": Ids.CMD_USE_ITEM, "item_id": "waterskin"}).get("error", "")), "canteen_empty", "empty skin refuses")
	# drinking at the shore refills it as well
	_face_water(sim, p)
	p["canteen"] = 2
	t.check(bool(sim.submit("w", {"type": Ids.CMD_DRINK_WATER}).get("ok", false)), "drink at shore")
	t.eq(int(p["canteen"]), 6, "drinking at water tops up the skin")
