extends RefCounted
## v060: lobby hero catalogue, palette contrast, theme variations, and every lobby asset exists.

func run(t: TestCtx) -> void:
	# hero catalogue
	t.check(LobbyHeroes.count() >= 1, "Lyra is selectable (the only lobby character for now)")
	var seen := {}
	for i in LobbyHeroes.count():
		var e := LobbyHeroes.entry(i)
		t.check(not seen.has(e["id"]), "hero id %s is unique" % e["id"])
		seen[e["id"]] = true
		t.check(str(e["name"]) != "" and str(e["fa"]) != "", "hero %s has English and Persian names" % e["id"])
		if true:
			if bool(e.get("owner", false)):
				t.check(OwnerHeroes.available(str(e["id"])), "owner hero %s exists" % e["id"])
			else:
				t.check(ResourceLoader.exists(str(e["path"])), "hero model %s exists" % e["path"])
			t.check(LobbyHeroes.index_of(str(e["id"])) == i, "index_of round-trips for %s" % e["id"])
	t.check(LobbyHeroes.wrap_index(-1) == LobbyHeroes.count() - 1, "carousel wraps backwards")
	t.check(LobbyHeroes.wrap_index(LobbyHeroes.count()) == 0, "carousel wraps forwards")
	t.check(LobbyHeroes.index_of("nobody") == 0, "unknown hero id falls back to the first hero")
	t.check(LobbyHeroes.dots(2).count("●") == 1 and LobbyHeroes.dots(2).count("○") == LobbyHeroes.count() - 1, "page dots mark exactly one hero")
	t.check(LobbyHeroes.build_model("res://does/not/exist.glb") == null, "missing model returns null, not a crash")
	# palette: key text/background pairs stay readable
	t.check(LobbyPalette.contrast(LobbyPalette.CREAM, Color(0.09, 0.27, 0.5)) >= 4.5, "cream text on lobby buttons is readable")
	t.check(LobbyPalette.contrast(Color("#3a2204"), Color("#e9ae4a")) >= 4.5, "dark text on the gold start button is readable")
	t.check(LobbyPalette.contrast(LobbyPalette.GOLD, LobbyPalette.DEEP) >= 4.5, "gold headings on the glass panel are readable")
	var theme := LobbyPalette.build_theme()
	t.check(theme.get_type_variation_base("PrimaryButton") == "Button", "PrimaryButton variation exists")
	t.check(theme.get_type_variation_base("OrbButton") == "Button", "OrbButton variation exists")
	t.check(theme.has_stylebox("normal", "PrimaryButton"), "PrimaryButton has a style")
	t.check(theme.has_stylebox("fill", "ProgressBar"), "progress bar fill is styled")
	# assets
	for path in ["res://assets/ui/lobby_bg.jpg", "res://assets/models/lobby/castle.glb", "res://assets/models/lobby/ship.glb", "res://assets/models/lobby/cottage.glb", "res://assets/models/lobby/tree.glb", "res://assets/models/lobby/crystal.glb", "res://assets/models/lobby/crystal_big.glb", "res://assets/models/lobby/fox.glb", "res://assets/models/lobby/deer.glb"]:
		t.check(ResourceLoader.exists(path), "lobby asset %s exists" % path)
	var bg := load("res://assets/ui/lobby_bg.jpg") as Texture2D
	t.check(bg != null and bg.get_width() >= 1280, "lobby backdrop is at least 1280 px wide")
