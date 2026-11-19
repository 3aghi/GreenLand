extends RefCounted
## v061: flora library - catalogue integrity, tiers, files, resource-node links, mesh merging.

func run(t: TestCtx) -> void:
	var all := FloraKit.all()
	t.check(all.size() >= 25, "flora catalogue has at least 25 plants (%d)" % all.size())
	var seen := {}
	var nodes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/resource_nodes.json"))
	var node_ids: Dictionary = nodes.get("nodes", nodes)
	for p in all:
		var id := str(p["id"])
		t.check(not seen.has(id), "flora id %s is unique" % id)
		seen[id] = true
		t.check(str(p["tier"]) in FloraKit.TIERS, "%s has a valid tier" % id)
		t.check(ResourceLoader.exists(str(p["model"])), "%s model file exists" % id)
		t.check(float(p["height"]) > 0.05, "%s has a sensible height" % id)
		t.check(str(p["name"]) != "" and str(p["fa"]) != "", "%s has English and Persian names" % id)
		var link := str(p.get("plant_node", ""))
		if link != "":
			t.check(node_ids.has(link), "%s links to a real resource node (%s)" % [id, link])
			t.check(ModelOverride.find("node", link) != "" or FloraKit.node_model(link) != null, "resource node %s has a model (override file or flora cluster)" % link)
	t.check(FloraKit.ids("rare").size() == 3, "exactly three dragon-class rare plants")
	t.check(FloraKit.ids("gather").size() >= 10 and FloraKit.ids("decor").size() >= 8, "enough gatherable and decor plants")
	for rare in ["ember_bloom", "frost_bloom", "moon_lotus"]:
		t.check(FloraKit.ids("rare").has(rare), "%s is rare tier" % rare)
	t.check(FloraKit.build("no_such_plant") == null, "unknown plant returns null")
	# every plant builds at its catalogue height and stands on the ground
	for id in FloraKit.ids():
		var n := FloraKit.build(id)
		t.check(n != null, "%s builds" % id)
		if n == null: continue
		var box := LobbyHeroes.bounds(n)
		var want := float(FloraKit.entry(id)["height"])
		t.check(absf(box.size.y - want) <= maxf(0.06, want * 0.12), "%s is %.2f m tall (wanted %.2f)" % [id, box.size.y, want])
		t.check(absf(box.position.y) < 0.05, "%s stands on y=0" % id)
		n.free()
	# the ember bloom keeps its idle animation
	var ember := FloraKit.build("ember_bloom")
	t.check(ember != null and ember.find_children("*", "AnimationPlayer", true, false).size() >= 1, "ember bloom is animated")
	if ember != null: ember.free()
	# merged mesh for MultiMesh scattering keeps its materials
	for id in ChunkStreamer.FLOWER_MODELS:
		var mesh := FloraKit.merged_mesh(id, ChunkStreamer.FLOWER_HEIGHT)
		t.check(mesh != null and mesh.get_surface_count() >= 1, "%s merges into one scatter mesh" % id)
		if mesh != null:
			t.check(mesh.surface_get_material(0) != null, "%s scatter mesh keeps its material" % id)
			t.check(mesh.get_aabb().size.y > 0.1 and mesh.get_aabb().size.y < 0.6, "%s scatter mesh is flower-sized" % id)
	# scatter keeps one variant per flower and the old buffer contract
	var sc := ChunkStreamer.build_scatter(12345, Vector2i(3, 3))
	t.eq((sc["flower_variants"] as PackedInt32Array).size(), int(sc["flower_count"]), "one flower variant per flower")
